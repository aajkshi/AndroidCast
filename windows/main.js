const { app, BrowserWindow, ipcMain, dialog, shell, clipboard, nativeImage } = require('electron');
const path = require('path');
const fs = require('fs');
const os = require('os');
const { execFile, spawn } = require('child_process');
const QRCode = require('qrcode');

let mainWindow = null;
const activeMirrorProcs = new Map();

function findTool(baseName) {
  const isWin = process.platform === 'win32';
  const exeName = isWin ? `${baseName}.exe` : baseName;

  const candidates = [
    path.join(process.resourcesPath || '', 'bin', exeName),
    path.join(__dirname, 'bin', exeName),
    path.join(os.homedir(), '.android-cast', 'bin', exeName),
    isWin ? path.join(os.homedir(), 'AppData', 'Local', 'Android', 'Sdk', 'platform-tools', exeName) : `/opt/homebrew/bin/${exeName}`
  ];

  for (const p of candidates) {
    if (p && fs.existsSync(p)) return p;
  }
  return exeName; // fallback to PATH
}

function checkTools() {
  const adb = findTool('adb');
  const scrcpy = findTool('scrcpy');
  const adbExists = path.isAbsolute(adb) ? fs.existsSync(adb) : false;
  const scrcpyExists = path.isAbsolute(scrcpy) ? fs.existsSync(scrcpy) : false;
  return {
    adbPath: adbExists ? adb : null,
    scrcpyPath: scrcpyExists ? scrcpy : null,
    isReady: adbExists && scrcpyExists
  };
}

function runCommand(exe, args) {
  return new Promise((resolve, reject) => {
    execFile(exe, args, { windowsHide: true, maxBuffer: 25 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) {
        reject(new Error((stderr || stdout || err.message).trim()));
      } else {
        resolve({ stdout: stdout.toString(), stderr: stderr.toString() });
      }
    });
  });
}

function runCommandBuffer(exe, args) {
  return new Promise((resolve, reject) => {
    execFile(exe, args, { encoding: 'buffer', windowsHide: true, maxBuffer: 40 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) {
        reject(new Error((stderr?.toString() || err.message).trim()));
      } else {
        resolve(stdout);
      }
    });
  });
}

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1040,
    height: 700,
    minWidth: 880,
    minHeight: 580,
    title: 'AndroidCast',
    icon: path.join(__dirname, 'renderer', 'AndroidCast.png'),
    backgroundColor: '#0f172a',
    autoHideMenuBar: true,
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      contextIsolation: true,
      nodeIntegration: false
    }
  });

  mainWindow.loadFile(path.join(__dirname, 'renderer', 'index.html'));
}

app.whenReady().then(() => {
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  for (const proc of activeMirrorProcs.values()) {
    try { proc.kill(); } catch (_) {}
  }
  activeMirrorProcs.clear();
  if (process.platform !== 'darwin') app.quit();
});

// IPC Handlers
ipcMain.handle('tools:check', () => checkTools());

ipcMain.handle('adb:restart', async () => {
  const adb = findTool('adb');
  try { await runCommand(adb, ['kill-server']); } catch (_) {}
  await runCommand(adb, ['start-server']);
  return { ok: true };
});

ipcMain.handle('adb:devices', async () => {
  const adb = findTool('adb');
  const { stdout } = await runCommand(adb, ['devices', '-l']);
  const lines = stdout.split(/\r?\n/);
  const devices = [];

  for (const raw of lines) {
    const line = raw.trim();
    if (!line || line.startsWith('List of devices') || line.startsWith('*')) continue;
    const parts = line.split(/\s+/);
    if (parts.length < 2) continue;

    const id = parts[0];
    const state = parts[1];
    let model = '';
    for (const token of parts.slice(2)) {
      if (token.startsWith('model:')) model = token.slice(6).replace(/_/g, ' ');
    }
    const isWifi = id.includes(':') || id.includes('_adb-tls-connect');
    const dev = {
      id,
      displayName: model || id,
      connectionType: isWifi ? 'Wi-Fi' : 'USB',
      state,
      isReady: state === 'device',
      isMirroring: activeMirrorProcs.has(id),
      batteryLevel: null,
      ipAddress: isWifi ? id.split(':')[0] : null
    };

    if (dev.isReady) {
      try {
        const bat = await runCommand(adb, ['-s', id, 'shell', 'dumpsys', 'battery']);
        const m = bat.stdout.match(/level:\s*(\d+)/);
        if (m) dev.batteryLevel = parseInt(m[1], 10);
      } catch (_) {}
      if (!dev.ipAddress) {
        try {
          const route = await runCommand(adb, ['-s', id, 'shell', 'ip', 'route']);
          const m = route.stdout.match(/wlan0[^\n]*src\s+(\d+\.\d+\.\d+\.\d+)/);
          if (m) dev.ipAddress = m[1];
        } catch (_) {}
      }
    }
    devices.push(dev);
  }
  return devices;
});

ipcMain.handle('scrcpy:toggle', async (_evt, { device, settings }) => {
  if (activeMirrorProcs.has(device.id)) {
    const p = activeMirrorProcs.get(device.id);
    try { p.kill(); } catch (_) {}
    activeMirrorProcs.delete(device.id);
    return { running: false };
  }

  const scrcpy = findTool('scrcpy');
  const adb = findTool('adb');
  const args = [
    '--serial', device.id,
    '--window-title', `AndroidCast - ${device.displayName}`,
    '--video-bit-rate', `${settings.bitRateMbps || 8}M`,
    '--max-fps', `${settings.maxFPS || 60}`,
    '--video-codec', settings.videoCodec || 'h264'
  ];

  if (settings.maxResolution && settings.maxResolution > 0) {
    args.push('--max-size', `${settings.maxResolution}`);
  }
  if (!settings.enableAudio) args.push('--no-audio');
  if (settings.stayAwake) args.push('--stay-awake');
  if (settings.turnScreenOff) args.push('--turn-screen-off');
  if (settings.alwaysOnTop) args.push('--always-on-top');
  if (settings.showTouches) args.push('--show-touches');
  if (!settings.autoSyncClipboard) args.push('--no-clipboard-autosync');

  let recordPath = null;
  if (settings.recordVideo) {
    const dir = path.join(os.homedir(), 'Videos', 'AndroidCast');
    fs.mkdirSync(dir, { recursive: true });
    const stamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
    recordPath = path.join(dir, `AndroidCast_${stamp}.mp4`);
    args.push('--record', recordPath);
  }

  const env = { ...process.env, ADB: adb };
  const serverCandidate = path.join(path.dirname(scrcpy), 'scrcpy-server');
  if (fs.existsSync(serverCandidate)) env.SCRCPY_SERVER_PATH = serverCandidate;

  const child = spawn(scrcpy, args, { env, windowsHide: true });
  activeMirrorProcs.set(device.id, child);

  child.on('exit', () => {
    activeMirrorProcs.delete(device.id);
    if (mainWindow && !mainWindow.isDestroyed()) {
      mainWindow.webContents.send('scrcpy:ended', device.id);
    }
  });

  return { running: true, recordPath };
});

ipcMain.handle('adb:keyevent', async (_evt, { serial, keyCode }) => {
  const adb = findTool('adb');
  await runCommand(adb, ['-s', serial, 'shell', 'input', 'keyevent', `${keyCode}`]);
  return { ok: true };
});

ipcMain.handle('adb:notifications', async (_evt, { serial }) => {
  const adb = findTool('adb');
  await runCommand(adb, ['-s', serial, 'shell', 'cmd', 'statusbar', 'expand-notifications']);
  return { ok: true };
});

ipcMain.handle('adb:pasteClipboard', async (_evt, { serial }) => {
  const text = clipboard.readText();
  if (!text) throw new Error('EMPTY_CLIPBOARD');
  const escaped = text
    .replace(/\\/g, '\\\\')
    .replace(/ /g, '%s')
    .replace(/"/g, '\\"')
    .replace(/'/g, "\\'");
  const adb = findTool('adb');
  await runCommand(adb, ['-s', serial, 'shell', 'input', 'text', escaped]);
  return { length: text.length };
});

ipcMain.handle('adb:screenshot', async (_evt, { serial }) => {
  const adb = findTool('adb');
  const buf = await runCommandBuffer(adb, ['-s', serial, 'exec-out', 'screencap', '-p']);
  const dir = path.join(os.homedir(), 'Pictures', 'AndroidCast');
  fs.mkdirSync(dir, { recursive: true });
  const stamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
  const filePath = path.join(dir, `Screenshot_${stamp}.png`);
  fs.writeFileSync(filePath, buf);
  let copied = false;
  try {
    const img = nativeImage.createFromBuffer(buf);
    if (!img.isEmpty()) { clipboard.writeImage(img); copied = true; }
  } catch (_) {}
  return { copied, filePath, fileName: path.basename(filePath) };
});

ipcMain.handle('adb:tcpip', async (_evt, { serial, ipAddress }) => {
  const adb = findTool('adb');
  await runCommand(adb, ['-s', serial, 'tcpip', '5555']);
  let ip = ipAddress;
  if (!ip) {
    const route = await runCommand(adb, ['-s', serial, 'shell', 'ip', 'route']);
    const m = route.stdout.match(/wlan0[^\n]*src\s+(\d+\.\d+\.\d+\.\d+)/);
    if (m) ip = m[1];
  }
  if (!ip) throw new Error('NO_WIFI_IP');
  await new Promise((r) => setTimeout(r, 1200));
  const addr = `${ip}:5555`;
  const res = await runCommand(adb, ['connect', addr]);
  return { address: addr, output: res.stdout.trim() };
});

ipcMain.handle('adb:connect', async (_evt, { address }) => {
  const adb = findTool('adb');
  const normalized = address.includes(':') ? address : `${address}:5555`;
  const res = await runCommand(adb, ['connect', normalized]);
  const out = `${res.stdout} ${res.stderr}`.trim();
  if (/failed|cannot/i.test(out)) throw new Error(out);
  return { address: normalized, output: out };
});

ipcMain.handle('adb:pair', async (_evt, { address, code }) => {
  const adb = findTool('adb');
  const res = await runCommand(adb, ['pair', address, code]);
  const out = `${res.stdout} ${res.stderr}`.trim();
  if (/failed/i.test(out)) throw new Error(out);
  return { output: out };
});

ipcMain.handle('adb:disconnect', async (_evt, { address }) => {
  const adb = findTool('adb');
  await runCommand(adb, ['disconnect', address]);
  return { ok: true };
});

ipcMain.handle('adb:mdns', async () => {
  const adb = findTool('adb');
  try {
    const { stdout } = await runCommand(adb, ['mdns', 'services']);
    const items = [];
    for (const raw of stdout.split(/\r?\n/)) {
      const line = raw.trim();
      if (!line || line.startsWith('List of discovered')) continue;
      const parts = line.split(/\s+/);
      if (parts.length < 3) continue;
      const serviceName = parts[0];
      const typeStr = parts[1];
      const address = parts[2];
      const ipOnly = address.split(':')[0];
      if (typeStr.includes('_adb-tls-connect')) {
        items.push({ serviceName, kind: 'connect', address, ipOnly });
      } else if (typeStr.includes('_adb-tls-pairing')) {
        items.push({ serviceName, kind: 'pairing', address, ipOnly });
      }
    }
    return items;
  } catch (_) {
    return [];
  }
});

ipcMain.handle('qr:generate', async () => {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const rand = (n) => Array.from({ length: n }, () => chars[Math.floor(Math.random() * chars.length)]).join('');
  const serviceName = `ADB_WIFI_AndroidCast_${rand(6)}`;
  const password = rand(8);
  const payload = `WIFI:T:ADB;S:${serviceName};P:${password};;`;
  const dataUrl = await QRCode.toDataURL(payload, { width: 220, margin: 1 });
  return { serviceName, password, payload, dataUrl };
});

ipcMain.handle('adb:pushFiles', async (_evt, { serial, filePaths }) => {
  const adb = findTool('adb');
  const results = [];
  for (const fp of filePaths) {
    const name = path.basename(fp);
    try {
      if (fp.toLowerCase().endsWith('.apk')) {
        await runCommand(adb, ['-s', serial, 'install', '-r', fp]);
        results.push({ name, ok: true, key: 'files.apk' });
      } else {
        await runCommand(adb, ['-s', serial, 'push', fp, '/sdcard/Download/']);
        results.push({ name, ok: true, key: 'files.sent' });
      }
    } catch (e) {
      results.push({ name, ok: false, msg: e.message });
    }
  }
  return results;
});

ipcMain.handle('dialog:pickFiles', async () => {
  const res = await dialog.showOpenDialog(mainWindow, {
    properties: ['openFile', 'multiSelections']
  });
  return res.canceled ? [] : res.filePaths;
});

ipcMain.handle('shell:openFolder', async (_evt, folderType) => {
  const map = {
    pictures: path.join(os.homedir(), 'Pictures', 'AndroidCast'),
    videos: path.join(os.homedir(), 'Videos', 'AndroidCast'),
    downloads: path.join(os.homedir(), 'Downloads', 'AndroidCast')
  };
  const target = map[folderType] || map.downloads;
  fs.mkdirSync(target, { recursive: true });
  await shell.openPath(target);
  return { ok: true };
});

ipcMain.handle('system:info', () => ({
  platform: process.platform,
  arch: process.arch,
  osRelease: os.release(),
  appVersion: app.getVersion()
}));

ipcMain.handle('report:sendEmail', async (_evt, { report, language }) => {
  clipboard.writeText(report);
  const labels = {"zh-TW": ["[AndroidCast v{version} {platform}] 問題回報", "完整報告已複製到剪貼簿，請按 {paste} 貼上。"], "en": ["[AndroidCast v{version} {platform}] Bug report", "Full report copied to clipboard. Press {paste} to paste it."], "zh-CN": ["[AndroidCast v{version} {platform}] 问题反馈", "完整报告已复制到剪贴板，请按 {paste} 粘贴。"], "ja": ["[AndroidCast v{version} {platform}] 不具合報告", "完全なレポートをコピーしました。{paste} で貼り付けてください。"]};
  const [title, footer] = Object.hasOwn(labels, language) ? labels[language] : labels.en;
  const subject = encodeURIComponent(title.replace('{version}',app.getVersion()).replace('{platform}','Windows'));
  const truncated = report.length > 1600
    ? report.slice(0,1600).replace(/[\uD800-\uDBFF]$/,'') + '\n\n' + footer.replace('{paste}','Ctrl+V')

    : report;
  const body = encodeURIComponent(truncated);
  await shell.openExternal(`mailto:aajkshi@gmail.com?subject=${subject}&body=${body}`);
  return { ok: true };
});
