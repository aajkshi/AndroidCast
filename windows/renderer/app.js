let devices = [];
let selectedDeviceId = null;
let toolsReady = false;
let lastToolsInfo = { adbPath: null, scrcpyPath: null };
let appLogs = [];
let allowLogCollection = localStorage.getItem('androidcast.allowLogCollection') === 'true';
let savedDevices = JSON.parse(localStorage.getItem('androidcast.saved') || '[]');

const $ = (id) => document.getElementById(id);

function appendLog(msg, level = 'INFO') {
  if (!allowLogCollection) return;
  const ts = new Date().toTimeString().slice(0, 8);
  appLogs.unshift(`[${ts}] [${level}] ${msg}`);
  if (appLogs.length > 100) appLogs.length = 100;
}

function showToast(msg, isError = false) {
  appendLog(msg, isError ? 'ERROR' : 'INFO');
  const el = $('toastBanner');
  el.textContent = msg;
  el.classList.toggle('error', isError);
  el.classList.remove('hidden');
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => el.classList.add('hidden'), 4500);
}

function getSettings() {
  return {
    enableAudio: $('optAudio').checked,
    stayAwake: $('optAwake').checked,
    autoSyncClipboard: $('optClipboard').checked,
    turnScreenOff: $('optScreenOff').checked,
    recordVideo: $('optRecord').checked,
    alwaysOnTop: $('optTop').checked,
    maxResolution: parseInt($('optMaxRes').value, 10),
    videoCodec: $('optCodec').value,
    maxFPS: parseInt($('optFPS').value, 10),
    bitRateMbps: parseInt($('optBitrate').value, 10),
    showTouches: false
  };
}

function selectedDevice() {
  return devices.find((d) => d.id === selectedDeviceId) || devices[0] || null;
}

function renderDevices() {
  $('deviceCount').textContent = devices.length;
  const list = $('sidebarDevices');
  if (!devices.length) {
    list.innerHTML = '<div class="muted-small">尚未偵測到手機</div>';
  } else {
    list.innerHTML = devices.map((d) => `
      <div class="sidebar-device ${selectedDevice()?.id === d.id ? 'selected' : ''}" data-id="${d.id}">
        <div>
          <div class="dev-title">${d.connectionType === 'Wi-Fi' ? '📶' : '🔌'} ${d.displayName}</div>
          <div class="dev-sub ${d.isMirroring ? 'live' : ''}">
            ${d.isMirroring ? '● 投屏控制中' : (d.isReady ? '已連線' : '未授權（請在手機點允許）')}
          </div>
        </div>
      </div>
    `).join('');
    list.querySelectorAll('.sidebar-device').forEach((node) => {
      node.onclick = () => {
        selectedDeviceId = node.dataset.id;
        renderDevices();
      };
    });
  }

  const dev = selectedDevice();
  const btnMirror = $('btnStartMirror');
  const btnWifi = $('btnSwitchWifi');

  if (!dev) {
    $('heroDeviceName').textContent = '等待連接 Android 手機';
    $('heroDeviceSub').textContent = '請用 USB 線連接手機（開啟「USB 偵錯」並切為傳輸檔案），或至「無線連線」配對 Wi-Fi。';
    btnMirror.textContent = '▶ 開始控制手機';
    btnMirror.classList.remove('stop');
    btnMirror.disabled = true;
    btnWifi.classList.add('hidden');
  } else {
    $('heroDeviceName').textContent = dev.displayName;
    const parts = [
      dev.connectionType,
      dev.isMirroring ? '投屏控制中' : (dev.isReady ? '已連線' : '未授權（請在手機點允許 USB 偵錯）')
    ];
    if (dev.batteryLevel != null) parts.push(`電量 ${dev.batteryLevel}%`);
    if (dev.ipAddress) parts.push(`IP ${dev.ipAddress}`);
    $('heroDeviceSub').textContent = parts.join(' · ');

    btnMirror.disabled = !toolsReady || !dev.isReady;
    btnMirror.textContent = dev.isMirroring ? '⏹ 停止投屏' : '▶ 開始控制手機';
    btnMirror.classList.toggle('stop', dev.isMirroring);
    btnWifi.classList.toggle('hidden', !(dev.connectionType === 'USB' && dev.isReady));
  }
}

function renderSavedDevices() {
  const box = $('savedDevicesList');
  if (!savedDevices.length) {
    box.innerHTML = '<div class="muted-small">尚無記錄，Wi-Fi 連線成功後會自動記住。</div>';
    return;
  }
  box.innerHTML = savedDevices.map((d) => `
    <div class="list-item">
      <span>📶 <strong>${d.name}</strong> <span class="muted-small">(${d.address})</span></span>
      <div class="btn-row">
        <button class="btn-sm" data-connect="${d.address}">一鍵連線</button>
        <button class="btn-sm" data-del="${d.address}">刪除</button>
      </div>
    </div>
  `).join('');
  box.querySelectorAll('[data-connect]').forEach((b) => {
    b.onclick = () => connectWiFi(b.dataset.connect);
  });
  box.querySelectorAll('[data-del]').forEach((b) => {
    b.onclick = () => {
      savedDevices = savedDevices.filter((x) => x.address !== b.dataset.del);
      localStorage.setItem('androidcast.saved', JSON.stringify(savedDevices));
      renderSavedDevices();
    };
  });
}

function rememberDevice(name, address) {
  savedDevices = [{ name: name || address, address }, ...savedDevices.filter((x) => x.address !== address)];
  localStorage.setItem('androidcast.saved', JSON.stringify(savedDevices));
  renderSavedDevices();
}

async function refreshAll(silent = false) {
  const tools = await window.androidCast.checkTools();
  lastToolsInfo = tools;
  toolsReady = tools.isReady;
  $('adbPathLabel').textContent = tools.adbPath || '未安裝';
  $('scrcpyPathLabel').textContent = tools.scrcpyPath || '未安裝';
  $('missingToolsAlert').classList.toggle('hidden', toolsReady);

  if (!toolsReady) {
    renderDevices();
    return;
  }
  try {
    devices = await window.androidCast.listDevices();
    if (!selectedDeviceId || !devices.some((d) => d.id === selectedDeviceId)) {
      selectedDeviceId = devices[0]?.id || null;
    }
    renderDevices();
  } catch (e) {
    if (!silent) showToast(`掃描失敗：${e.message}`, true);
  }
}

async function connectWiFi(addr) {
  const target = (addr || $('inputConnectAddr').value).trim();
  if (!target) return showToast('請輸入手機 IP 位址', true);
  try {
    const res = await window.androidCast.connectWiFi(target);
    rememberDevice(target, res.address);
    showToast(`已連線至 ${res.address}`);
    await refreshAll(true);
  } catch (e) {
    showToast(e.message, true);
  }
}

// Navigation
const tabTitles = { mirror: '投屏控制', wireless: '無線連線', files: '檔案互傳', guide: 'USB 偵錯教學', settings: '設定與回報' };
let qrSession = null;
let qrTimer = null;
let qrPairedIP = null;

async function scanMDNS() {
  if (!toolsReady) return [];
  const items = await window.androidCast.listMDNS();
  renderMDNS(items);
  return items;
}

function renderMDNS(items) {
  const box = $('mdnsList');
  if (!items.length) {
    box.innerHTML = '<div class="muted-small">目前尚未在同一個 Wi-Fi 下發現開啟「無線偵錯」的手機。請先開啟手機「無線偵錯」開關再點重新掃描。</div>';
    return;
  }
  box.innerHTML = items.map((item) => {
    if (item.kind === 'connect') {
      return `
        <div class="list-item">
          <span>📱 <strong>${item.serviceName}</strong> <span class="muted-small">可一鍵連線 · ${item.address}</span></span>
          <button class="btn-primary" data-mdns-connect="${item.address}" data-mdns-name="${item.serviceName}">一鍵連線</button>
        </div>
      `;
    }
    return `
      <div class="list-item">
        <span>🔑 <strong>待配對裝置</strong> <span class="muted-small">(${item.address})</span></span>
        <div class="btn-row">
          <input type="text" class="mdns-code" data-addr="${item.address}" placeholder="6 位配對碼" style="width:115px;padding:5px 8px;" />
          <button class="btn-primary" data-mdns-pair="${item.address}">配對</button>
        </div>
      </div>
    `;
  }).join('');

  box.querySelectorAll('[data-mdns-connect]').forEach((b) => {
    b.onclick = () => connectWiFi(b.dataset.mdnsConnect);
  });
  box.querySelectorAll('[data-mdns-pair]').forEach((b) => {
    b.onclick = async () => {
      const addr = b.dataset.mdnsPair;
      const input = box.querySelector(`.mdns-code[data-addr="${addr}"]`);
      const code = (input?.value || '').trim();
      if (!code) return showToast('請輸入 6 位數配對碼', true);
      try {
        await window.androidCast.pairWiFi(addr, code);
        showToast('配對成功！請點重新掃描並按「一鍵連線」');
        await scanMDNS();
      } catch (e) {
        showToast(e.message, true);
      }
    };
  });
}

function stopQRWatch() {
  if (qrTimer) clearInterval(qrTimer);
  qrTimer = null;
}

async function startQRSession() {
  stopQRWatch();
  qrPairedIP = null;
  qrSession = await window.androidCast.generateQR();
  $('qrImage').src = qrSession.dataUrl;
  $('qrStatusText').textContent = '請用手機「無線偵錯 → 使用 QR 圖碼配對裝置」掃描右側圖碼...';

  qrTimer = setInterval(async () => {
    if (!qrSession || !toolsReady) return;
    const list = await scanMDNS();

    if (!qrPairedIP) {
      const match = list.find((x) => x.kind === 'pairing' && x.serviceName === qrSession.serviceName);
      if (match) {
        $('qrStatusText').textContent = `偵測到掃碼 (${match.address})，正在自動配對...`;
        try {
          await window.androidCast.pairWiFi(match.address, qrSession.password);
          qrPairedIP = match.ipOnly;
          $('qrStatusText').textContent = `配對成功！正在自動連線至 ${qrPairedIP}...`;
        } catch (e) {
          $('qrStatusText').textContent = `配對重試中：${e.message}`;
        }
      }
    }

    if (qrPairedIP) {
      const conn = list.find((x) => x.kind === 'connect' && x.ipOnly === qrPairedIP);
      if (conn) {
        try {
          await window.androidCast.connectWiFi(conn.address);
          rememberDevice(conn.serviceName, conn.address);
          $('qrStatusText').textContent = `✅ 已自動連線至 ${conn.address}！`;
          stopQRWatch();
          showToast('QR Code 掃碼連線成功！點「開始控制手機」即可操作');
          await refreshAll(true);
          document.querySelector('.nav-item[data-tab="mirror"]')?.click();
        } catch (_) {}
      }
    }
  }, 1500);
}

$('btnRegenQR').onclick = () => startQRSession();
$('btnScanMDNS').onclick = () => scanMDNS();
$('btnScanMDNS2').onclick = () => scanMDNS();

document.querySelectorAll('.nav-item').forEach((btn) => {
  btn.onclick = () => {
    document.querySelectorAll('.nav-item').forEach((b) => b.classList.remove('active'));
    document.querySelectorAll('.tab-panel').forEach((p) => p.classList.remove('active'));
    btn.classList.add('active');
    $(`tab-${btn.dataset.tab}`).classList.add('active');
    $('topbarTitle').textContent = tabTitles[btn.dataset.tab];
    if (btn.dataset.tab === 'wireless') {
      startQRSession();
      scanMDNS();
    } else {
      stopQRWatch();
    }
  };
});

// Topbar & Hero actions
$('btnRefresh').onclick = () => refreshAll(false);
$('btnRestartADB').onclick = async () => {
  showToast('正在重啟 ADB 服務...');
  try {
    await window.androidCast.restartADB();
    await refreshAll(true);
    showToast('ADB 服務已重啟');
  } catch (e) {
    showToast(e.message, true);
  }
};

$('btnStartMirror').onclick = async () => {
  const dev = selectedDevice();
  if (!dev) return;
  try {
    const res = await window.androidCast.toggleMirror(dev, getSettings());
    showToast(res.running ? `已啟動 ${dev.displayName} 投屏控制！` : '已停止投屏');
    await refreshAll(true);
  } catch (e) {
    showToast(e.message, true);
  }
};

$('btnSwitchWifi').onclick = async () => {
  const dev = selectedDevice();
  if (!dev) return;
  showToast('正在切換為 Wi-Fi 無線模式...');
  try {
    const res = await window.androidCast.switchToWiFi(dev.id, dev.ipAddress);
    rememberDevice(dev.displayName, res.address);
    showToast(`已無線連線至 ${res.address}，現在可以拔掉 USB 線囉！`);
    await refreshAll(true);
  } catch (e) {
    showToast(e.message, true);
  }
};

// Remote controls
document.querySelectorAll('.remote-btn[data-key]').forEach((btn) => {
  btn.onclick = async () => {
    const dev = selectedDevice();
    if (!dev || !dev.isReady) return showToast('請先連接已授權的 Android 手機', true);
    try {
      await window.androidCast.sendKey(dev.id, parseInt(btn.dataset.key, 10));
    } catch (e) {
      showToast(e.message, true);
    }
  };
});

$('btnNotify').onclick = async () => {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return;
  await window.androidCast.expandNotifications(dev.id);
};

$('btnScreenshot').onclick = async () => {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return showToast('請先連接手機', true);
  try {
    const res = await window.androidCast.takeScreenshot(dev.id);
    showToast(`截圖已儲存並複製到剪貼簿：${res.fileName}`);
  } catch (e) {
    showToast(e.message, true);
  }
};

$('btnPasteClip').onclick = async () => {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return showToast('請先連接手機', true);
  try {
    await window.androidCast.pasteClipboard(dev.id);
    showToast('已送出剪貼簿文字至手機');
  } catch (e) {
    showToast(e.message, true);
  }
};

$('btnOpenShots').onclick = () => window.androidCast.openFolder('pictures');
$('btnOpenVideos').onclick = () => window.androidCast.openFolder('videos');
$('btnOpenDownloads').onclick = () => window.androidCast.openFolder('downloads');

// Wireless
$('btnWifiConnect').onclick = () => connectWiFi();
$('btnWifiPair').onclick = async () => {
  const addr = $('inputPairAddr').value.trim();
  const code = $('inputPairCode').value.trim();
  if (!addr || !code) return showToast('請輸入配對 IP:Port 與 6 位數配對碼', true);
  try {
    await window.androidCast.pairWiFi(addr, code);
    showToast('配對成功！請接著使用手機顯示的 IP:Port 連線');
    $('inputPairCode').value = '';
  } catch (e) {
    showToast(e.message, true);
  }
};

// File transfer
async function pushFilePaths(paths) {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return showToast('請先連接 Android 手機再傳送檔案', true);
  if (!paths.length) return;
  showToast(`正在傳送 ${paths.length} 個檔案...`);
  const results = await window.androidCast.pushFiles(dev.id, paths);
  const box = $('transferList');
  if (box.querySelector('.muted-small')) box.innerHTML = '';
  for (const r of results) {
    const row = document.createElement('div');
    row.className = 'list-item';
    row.innerHTML = `<span>📄 ${r.name}</span><span style="color:${r.ok ? '#34d399' : '#f87171'}">${r.msg}</span>`;
    box.prepend(row);
  }
  showToast('檔案處理完成');
}

$('btnPickFiles').onclick = async () => {
  const files = await window.androidCast.pickFiles();
  await pushFilePaths(files);
};

const dropZone = $('dropZone');
dropZone.addEventListener('dragover', (e) => { e.preventDefault(); dropZone.classList.add('dragover'); });
dropZone.addEventListener('dragleave', () => dropZone.classList.remove('dragover'));
dropZone.addEventListener('drop', async (e) => {
  e.preventDefault();
  dropZone.classList.remove('dragover');
  const paths = Array.from(e.dataTransfer.files).map((f) => f.path).filter(Boolean);
  await pushFilePaths(paths);
});

window.androidCast.onMirrorEnded(() => refreshAll(true));

$('btnAuthorFooter').onclick = () => {
  const settingsBtn = document.querySelector('.nav-item[data-tab="settings"]');
  if (settingsBtn) settingsBtn.click();
};

$('btnCopyEmail').onclick = async () => {
  try {
    await navigator.clipboard.writeText('aajkshi@gmail.com');
    showToast('已複製作者信箱：aajkshi@gmail.com');
  } catch (_) {
    showToast('作者信箱：aajkshi@gmail.com');
  }
};

async function buildDiagnosticReport() {
  const sys = await window.androidCast.getSystemInfo();
  const note = ($('inputBugNote')?.value || '').trim() || '（請在此簡述遇到的狀況）';
  const s = getSettings();
  const devLines = devices.length
    ? devices.map((d) => `- ${d.displayName} | serial=${d.id} | type=${d.connectionType} | state=${d.state} | ip=${d.ipAddress || 'N/A'} | mirroring=${d.isMirroring}`).join('\n')
    : '- 目前未偵測到任何裝置';
  const logText = appLogs.length ? appLogs.slice(0, 40).join('\n') : '(尚無系統日誌)';

  return `# AndroidCast 問題回報與診斷日誌

## 1. 問題描述
${note}

## 2. 環境資訊
- **App 版本**：AndroidCast for Windows v${sys.appVersion}
- **回報時間**：${new Date().toLocaleString()}
- **作業系統**：${sys.platform} (${sys.arch}) ${sys.osRelease}
- **ADB 路徑**：${lastToolsInfo.adbPath || '未偵測到'}
- **scrcpy 路徑**：${lastToolsInfo.scrcpyPath || '未偵測到'}

## 3. 裝置狀態
${devLines}

## 4. 目前投屏設定
- 解析度上限：${s.maxResolution} | 編碼：${s.videoCodec} | FPS：${s.maxFPS} | 位元率：${s.bitRateMbps}M
- 音訊同步：${s.enableAudio} | 剪貼簿同步：${s.autoSyncClipboard} | 關閉手機螢幕：${s.turnScreenOff}

## 5. 最近系統與錯誤日誌 (Logs)
\`\`\`text
${logText}
\`\`\`
`;
}

function syncLogConsentUI() {
  const box = $('optLogConsent');
  if (box) box.checked = allowLogCollection;
  $('inputBugNote').disabled = !allowLogCollection;
  $('btnSendBugEmail').disabled = !allowLogCollection;
  $('btnCopyBugReport').disabled = !allowLogCollection;
}

$('optLogConsent').onchange = (e) => {
  allowLogCollection = Boolean(e.target.checked);
  localStorage.setItem('androidcast.allowLogCollection', String(allowLogCollection));
  if (!allowLogCollection) {
    appLogs = [];
    showToast('已關閉日誌收集並清空本機暫存日誌');
  } else {
    appendLog('使用者已同意開啟本機錯誤診斷日誌收集', 'INFO');
    showToast('已開啟本機錯誤診斷日誌收集（僅本機暫存，不會自動上傳）');
  }
  syncLogConsentUI();
};

async function triggerBugReportEmail() {
  if (!allowLogCollection) {
    document.querySelector('.nav-item[data-tab="settings"]')?.click();
    showToast('目前未同意收集診斷日誌（預設關閉），請先開啟同意開關', true);
    return;
  }
  const report = await buildDiagnosticReport();
  await window.androidCast.sendBugReportEmail(report);
  showToast('已開啟寄信視窗並將完整診斷日誌複製到剪貼簿！');
}

$('btnTopBugReport').onclick = triggerBugReportEmail;
$('btnSendBugEmail').onclick = triggerBugReportEmail;
$('btnCopyBugReport').onclick = async () => {
  if (!allowLogCollection) {
    showToast('目前未同意收集診斷日誌（預設關閉），請先開啟同意開關', true);
    return;
  }
  const report = await buildDiagnosticReport();
  await navigator.clipboard.writeText(report);
  showToast('已複製完整錯誤診斷日誌到剪貼簿！');
};
$('btnGuideRestartADB').onclick = () => $('btnRestartADB').click();

syncLogConsentUI();

function detectDefaultLang() {
  const saved = localStorage.getItem('androidcast.lang');
  if (saved && window.I18N_TABLES?.[saved]) return saved;
  const nav = (navigator.language || 'en').toLowerCase();
  if (nav.startsWith('zh-tw') || nav.startsWith('zh-hk') || nav.startsWith('zh-hant')) return 'zh-TW';
  if (nav.startsWith('zh')) return 'zh-CN';
  if (nav.startsWith('ja')) return 'ja';
  return 'en';
}

function applyLanguage(lang) {
  const table = window.I18N_TABLES?.[lang] || window.I18N_TABLES?.['en'] || {};
  document.querySelectorAll('[data-i18n]').forEach((el) => {
    const key = el.getAttribute('data-i18n');
    if (table[key]) el.textContent = table[key];
  });
  const sel = $('langSelect');
  if (sel) sel.value = lang;
  localStorage.setItem('androidcast.lang', lang);
}

$('langSelect').onchange = (e) => applyLanguage(e.target.value);
applyLanguage(detectDefaultLang());

renderSavedDevices();
refreshAll(true);
setInterval(() => refreshAll(true), 3500);
