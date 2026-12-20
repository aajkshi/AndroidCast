let devices = [];
let selectedDeviceId = null;
let toolsReady = false;
let lastToolsInfo = { adbPath: null, scrcpyPath: null };
let appLogs = [];
function stored(key) {
  try { return localStorage.getItem(key); } catch { return null; }
}
function persist(key,value) {
  try { localStorage.setItem(key,value); } catch {}
}
let allowLogCollection = stored('androidcast.allowLogCollection') === 'true';
let savedDevices = [];
try {
  const data = JSON.parse(stored('androidcast.saved') || '[]');
  if (Array.isArray(data)) savedDevices = data.filter(d => typeof d?.address === 'string');
} catch {}

const $ = (id) => document.getElementById(id);
let language = 'en', consentEpoch = 0;
let activeToast = null, qrMessage = { key: 'qr.wait' };
const email = 'aajkshi@gmail.com';
const msg = (key, args = {}) => ({key, args});
function t(key, args = {}) {
  const tables = window.I18N_TABLES;
  const template = tables[language]?.[key] || tables.en[key] || tables.en['action.noDetail'];
  return template.replace(/\{(\w+)\}/g, (_, name) => args[name] ?? '');
}
const format = m => t(m.key, m.args);
function setQR(key, args) {
  qrMessage = msg(key, args);
  $('qrStatusText').textContent = format(qrMessage);
}
function element(tag, className, text) {
  const node = document.createElement(tag);
  node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}
function stateText(d) {
  if (d.isMirroring) return t('hero.mirroring');
  return t(({device:'state.ready', unauthorized:'state.auth', offline:'state.offline'})[d.state] || 'state.unknown');
}
function notifyError(e, key = 'action.fail') {
  const info = String(e?.message || '');
  if (info.endsWith('EMPTY_CLIPBOARD')) return showToast(msg('clip.empty'), true);
  if (info.endsWith('NO_WIFI_IP')) return showToast(msg('wifi.noIP'), true);
  // Errors may include the entire command and sensitive arguments.
  const detail = /\b(pair|input text)\b/i.test(info) ? '' : info;
  showToast(msg(detail ? key : 'action.noDetail', {detail}), true);
}

function appendLog(msg, level = 'INFO') {
  if (!allowLogCollection) return;
  const ts = new Date().toTimeString().slice(0, 8);
  appLogs.unshift({ts, level, msg});
  if (appLogs.length > 100) appLogs.length = 100;
}

function showToast(msg, isError = false) {
  appendLog(msg, isError ? 'ERROR' : 'INFO');
  const el = $('toastBanner');
  activeToast = msg;
  el.textContent = format(msg);
  el.classList.toggle('error', isError);
  el.classList.remove('hidden');
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => { activeToast = null; el.classList.add('hidden'); }, 4500);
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
  list.replaceChildren();
  if (!devices.length) list.append(element('div','muted-small',t('nav.noDevice')));
  for (const d of devices) {
    const node = element('button','sidebar-device' + (selectedDevice()?.id === d.id ? ' selected' : ''));
    node.dataset.id = d.id;
    node.append(element('div','dev-title',d.displayName),element('div',d.isMirroring?'dev-sub live':'dev-sub',stateText(d)));
    node.onclick = () => { selectedDeviceId = d.id; renderDevices(); };
    list.append(node);
  }

  const dev = selectedDevice();
  document.querySelectorAll('.remote-btn').forEach(b => b.disabled = !dev?.isReady);
  const btnMirror = $('btnStartMirror');
  const btnWifi = $('btnSwitchWifi');

  if (!dev) {
    $('heroDeviceName').textContent = t('hero.waitingTitle');
    $('heroDeviceSub').textContent = t('hero.waitingSub');
    btnMirror.textContent = t('hero.startControl');
    btnMirror.classList.remove('stop');
    btnMirror.disabled = true;
    btnWifi.classList.add('hidden');
  } else {
    $('heroDeviceName').textContent = dev.displayName;
    const parts = [
      dev.connectionType,
      stateText(dev)
    ];
    if (dev.batteryLevel != null) parts.push(t('state.battery',{level:dev.batteryLevel}));
    if (dev.ipAddress) parts.push(`IP ${dev.ipAddress}`);
    $('heroDeviceSub').textContent = parts.join(' · ');

    btnMirror.disabled = !toolsReady || !dev.isReady;
    btnMirror.textContent = t(dev.isMirroring?'hero.stopMirror':'hero.startControl');
    btnMirror.classList.toggle('stop', dev.isMirroring);
    btnWifi.classList.toggle('hidden', !(dev.connectionType === 'USB' && dev.isReady));
  }
}

function renderSavedDevices() {
  const box = $('savedDevicesList');
  box.replaceChildren();
  if (!savedDevices.length) box.append(element('div','muted-small',t('wireless.none')));
  for (const d of savedDevices) {
    const row = element('div','list-item');
    const buttons = element('div','btn-row');
    const connect = element('button','btn-sm',t('wireless.oneClickConnect'));
    const remove = element('button','btn-sm',t('wireless.delete'));
    connect.dataset.connect = remove.dataset.del = d.address;
    buttons.append(connect,remove);
    row.append(element('span','',d.name + ' (' + d.address + ')'), buttons);
    box.append(row);
  }

  box.querySelectorAll('[data-connect]').forEach((b) => {
    b.onclick = () => connectWiFi(b.dataset.connect);
  });
  box.querySelectorAll('[data-del]').forEach((b) => {
    b.onclick = () => {
      savedDevices = savedDevices.filter((x) => x.address !== b.dataset.del);
      persist('androidcast.saved', JSON.stringify(savedDevices));
      renderSavedDevices();
    };
  });
}

function rememberDevice(name, address) {
  savedDevices = [{ name: name || address, address }, ...savedDevices.filter((x) => x.address !== address)];
  persist('androidcast.saved', JSON.stringify(savedDevices));
  renderSavedDevices();
}

async function refreshAll(silent = false) {
  const tools = await window.androidCast.checkTools();
  lastToolsInfo = tools;
  toolsReady = tools.isReady;
  $('adbPathLabel').textContent = tools.adbPath || t('tools.absent');
  $('scrcpyPathLabel').textContent = tools.scrcpyPath || t('tools.absent');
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
    if (!silent) notifyError(e,'adb.scanFail');
  }
}

async function connectWiFi(addr) {
  const target = (addr || $('inputConnectAddr').value).trim();
  if (!target) return showToast(msg('wifi.ip'), true);
  try {
    const res = await window.androidCast.connectWiFi(target);
    rememberDevice(target, res.address);
    showToast(msg('wifi.connected',{address:res.address}));
    await refreshAll(true);
  } catch (e) {
    notifyError(e,'wifi.fail');
  }
}

// Navigation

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
  const existing = new Map([...box.children].map(n => [n.dataset.service, n]));
  for (const item of items) {
    const id = JSON.stringify([item.kind, item.address]);
    if (existing.has(id)) {
      existing.get(id).querySelector('strong').textContent = item.serviceName;
      existing.delete(id);
      continue;
    }
    const row = element('div','list-item');
    row.dataset.service = id;
    const title = element('div','');
    const detail = element('div','muted-small');
    const actions = element('div','btn-row');
    const button = element('button','btn-primary');
    title.append(element('strong','',item.serviceName), detail);
    detail.dataset.address = item.address;
    if (item.kind === 'connect') {
      detail.dataset.i18n = 'wireless.ready';
      button.dataset.i18n = 'wireless.oneClickConnect';
      button.onclick = () => connectWiFi(item.address);
    } else {
      detail.dataset.i18n = 'wireless.pending';
      const input = element('input','mdns-code');
      input.type = 'text';
      input.inputMode = 'numeric';
      input.dataset.placeholder = 'wireless.code';
      actions.append(input);
      button.dataset.i18n = 'wireless.pair';
      button.onclick = async () => {
        const code = input.value.trim();
        if (!/^\d{6}$/.test(code)) return showToast(msg('wifi.code'),true);
        try {
          await window.androidCast.pairWiFi(item.address,code);
          input.value = '';
          showToast(msg('wifi.rescan'));
          await scanMDNS();
        } catch { showToast(msg('wifi.pairFail',{detail:item.address}),true); }
      };
    }
    actions.append(button);
    row.append(title,actions);
    box.append(row);
    translate(row);
  }
  for (const row of existing.values()) row.remove();
  if (!items.length) {
    const empty = element('div','muted-small',t('wireless.empty'));
    empty.dataset.i18n = 'wireless.empty';
    box.append(empty);
  }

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
  setQR('qr.scan');

  qrTimer = setInterval(async () => {
    if (!qrSession || !toolsReady) return;
    const list = await scanMDNS();

    if (!qrPairedIP) {
      const match = list.find((x) => x.kind === 'pairing' && x.serviceName === qrSession.serviceName);
      if (match) {
        setQR('qr.pairing',{address:match.address});
        try {
          await window.androidCast.pairWiFi(match.address, qrSession.password);
          qrPairedIP = match.ipOnly;
          setQR('qr.connecting',{address:qrPairedIP});
        } catch (e) {
          setQR('qr.retry',{detail:match.address});
        }
      }
    }

    if (qrPairedIP) {
      const conn = list.find((x) => x.kind === 'connect' && x.ipOnly === qrPairedIP);
      if (conn) {
        try {
          await window.androidCast.connectWiFi(conn.address);
          rememberDevice(conn.serviceName, conn.address);
          setQR('qr.done',{address:conn.address});
          stopQRWatch();
          showToast(msg('qr.success'));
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
    $('topbarTitle').textContent = t('nav.' + btn.dataset.tab);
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
  showToast(msg('adb.restart'));
  try {
    await window.androidCast.restartADB();
    await refreshAll(true);
    showToast(msg('adb.done'));
  } catch (e) {
    notifyError(e,'adb.fail');
  }
};

$('btnStartMirror').onclick = async () => {
  const dev = selectedDevice();
  if (!dev) return;
  try {
    const res = await window.androidCast.toggleMirror(dev, getSettings());
    showToast(!res.running ? msg('mirror.stop') : res.recordPath ? msg('mirror.record',{file:res.recordPath.split(/[\\/]/).pop()}) : msg('mirror.started',{device:dev.displayName}));
    await refreshAll(true);
  } catch (e) {
    notifyError(e,dev.isMirroring?'mirror.stopFail':'mirror.fail');
  }
};

$('btnSwitchWifi').onclick = async () => {
  const dev = selectedDevice();
  if (!dev) return;
  showToast(msg('wifi.switch'));
  try {
    const res = await window.androidCast.switchToWiFi(dev.id, dev.ipAddress);
    rememberDevice(dev.displayName, res.address);
    showToast(msg('wifi.unplug',{address:res.address}));
    await refreshAll(true);
  } catch (e) {
    notifyError(e,'wifi.switchFail');
  }
};

// Remote controls
document.querySelectorAll('.remote-btn[data-key]').forEach((btn) => {
  btn.onclick = async () => {
    const dev = selectedDevice();
    if (!dev || !dev.isReady) return showToast(msg('action.need'), true);
    try {
      await window.androidCast.sendKey(dev.id, parseInt(btn.dataset.key, 10));
    } catch (e) {
    notifyError(e,'action.keyFail');
    }
  };
});

$('btnNotify').onclick = async () => {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return;
  try { await window.androidCast.expandNotifications(dev.id); } catch (e) { notifyError(e); }
};

$('btnScreenshot').onclick = async () => {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return showToast(msg('action.select'), true);
  try {
    const res = await window.androidCast.takeScreenshot(dev.id);
    showToast(msg(res.copied?'shot.copied':'shot.saved',{file:res.fileName}));
  } catch (e) {
    notifyError(e,'shot.fail');
  }
};

$('btnPasteClip').onclick = async () => {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return showToast(msg('action.select'), true);
  try {
    await window.androidCast.pasteClipboard(dev.id);
    showToast(msg('clip.sent'));
  } catch (e) {
    notifyError(e);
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
  if (!addr || !/^\d{6}$/.test(code)) return showToast(msg('wifi.pairInput'), true);
  try {
    await window.androidCast.pairWiFi(addr, code);
    showToast(msg('wifi.next'));
    $('inputPairCode').value = '';
  } catch (e) {
    showToast(msg('wifi.pairFail',{detail:addr}),true);
  }
};

// File transfer
async function pushFilePaths(paths) {
  const dev = selectedDevice();
  if (!dev || !dev.isReady) return showToast(msg('files.need'), true);
  if (!paths.length) return;
  showToast(msg('files.sending',{count:paths.length}));
  const results = await window.androidCast.pushFiles(dev.id, paths);
  const box = $('transferList');
  if (box.querySelector('.muted-small')) box.innerHTML = '';
  for (const r of results) {
    const row = document.createElement('div');
    row.className = 'list-item';
    const result = element('span',r.ok?'success':'failure');
    result.dataset.i18n = r.ok ? r.key : 'files.failed';
    result.dataset.detail = r.ok ? '' : r.msg;
    row.append(element('span','',r.name), result);
    translate(row);
    box.prepend(row);
  }
  showToast(msg('files.processed'));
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
    showToast(msg('author.copied',{email}));
  } catch (_) {
    showToast(msg('author.email',{email}));
  }
};

async function buildDiagnosticReport() {
  const sys = await window.androidCast.getSystemInfo();
  const note = ($('inputBugNote')?.value || '').trim() || t('report.blank');
  const s = getSettings();
  const devLines = devices.length
    ? devices.map((d) => `- ${d.displayName} | serial=${d.id} | type=${d.connectionType} | state=${d.state} | ip=${d.ipAddress || 'N/A'} | mirroring=${d.isMirroring}`).join('\n')
    : '- ' + t('nav.noDevice');
  const logText = appLogs.length ? appLogs.slice(0,40).map(l => `[${l.ts}] [${l.level}] ${format(l.msg)}`).join('\n') : t('logs.empty');

  return `# AndroidCast ${t('report.heading')}

## 1. ${t('report.description')}
${note}

## 2. ${t('report.environment')}
- **${t('report.version')}**: AndroidCast for Windows v${sys.appVersion}
- **${t('report.time')}**: ${new Date().toLocaleString(language)}
- **${t('report.os')}**: ${sys.platform} (${sys.arch}) ${sys.osRelease}
- **${t('report.path',{tool:'ADB'})}**: ${lastToolsInfo.adbPath || t('tools.absent')}
- **${t('report.path',{tool:'scrcpy'})}**: ${lastToolsInfo.scrcpyPath || t('tools.absent')}

## 3. ${t('report.devices')}
${devLines}

## 4. ${t('report.settings')}
- ${t('video.res')}: ${s.maxResolution} | ${t('video.codec')}: ${s.videoCodec} | FPS: ${s.maxFPS} | ${t('video.rate')}: ${s.bitRateMbps}
- ${t('report.audio')}: ${s.enableAudio} | ${t('report.clip')}: ${s.autoSyncClipboard} | ${t('report.off')}: ${s.turnScreenOff}

## 5. ${t('report.logs')}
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
  consentEpoch++;
  persist('androidcast.allowLogCollection', String(allowLogCollection));
  if (!allowLogCollection) {
    appLogs = [];
    showToast(msg('logs.cleared'));
  } else {
    appendLog(msg('logs.consent'), 'INFO');
    showToast(msg('logs.enabled'));
  }
  syncLogConsentUI();
};

async function triggerBugReportEmail() {
  if (!allowLogCollection) {
    document.querySelector('.nav-item[data-tab="settings"]')?.click();
    showToast(msg('logs.required'), true);
    return;
  }
  const token = consentEpoch;
  const report = await buildDiagnosticReport();
  if (token !== consentEpoch || !allowLogCollection) return;
  try { await window.androidCast.sendBugReportEmail(report,language); } catch { return showToast(msg('mail.failed'),true); }
  showToast(msg('report.open'));
}

$('btnTopBugReport').onclick = triggerBugReportEmail;
$('btnSendBugEmail').onclick = triggerBugReportEmail;
$('btnCopyBugReport').onclick = async () => {
  if (!allowLogCollection) {
    showToast(msg('logs.required'), true);
    return;
  }
  const token = consentEpoch;
  const report = await buildDiagnosticReport();
  if (token !== consentEpoch || !allowLogCollection) return;
  try { await navigator.clipboard.writeText(report); } catch { return showToast(msg('clip.failed'),true); }
  showToast(msg('report.copy'));
};
$('btnGuideRestartADB').onclick = () => $('btnRestartADB').click();

syncLogConsentUI();

function detectDefaultLang() {
  let saved;
  try { saved = localStorage.getItem('androidcast.lang'); } catch {}
  if (saved && Object.hasOwn(window.I18N_TABLES,saved)) return saved;
  const nav = (navigator.language || 'en').toLowerCase();
  if (nav.startsWith('zh-tw') || nav.startsWith('zh-hk') || nav.startsWith('zh-hant')) return 'zh-TW';
  if (nav.startsWith('zh')) return 'zh-CN';
  if (nav.startsWith('ja')) return 'ja';
  return 'en';
}

function translate(root) {
  root.querySelectorAll('[data-i18n]').forEach(el => {
    el.textContent = t(el.dataset.i18n,el.dataset);
  });
  root.querySelectorAll('[data-title]').forEach(el => {
    el.title = t(el.dataset.title);
    el.setAttribute('aria-label',el.title);
  });
  root.querySelectorAll('[data-placeholder]').forEach(el => {
    el.placeholder = t(el.dataset.placeholder);
    el.setAttribute('aria-label',el.placeholder);
  });
}
function applyLanguage(lang, save = false) {
  language = Object.hasOwn(window.I18N_TABLES,lang) ? lang : 'en';
  document.documentElement.lang = language;
  document.title = t('window.title');
  $('langSelect').value = language;
  if (save) {
    try { localStorage.setItem('androidcast.lang',language); } catch {}
  }
  translate(document);
  $('topbarTitle').textContent = t('nav.' + document.querySelector('.nav-item.active').dataset.tab);
  $('qrStatusText').textContent = format(qrMessage);
  $('adbPathLabel').textContent = lastToolsInfo.adbPath || t('tools.absent');
  $('scrcpyPathLabel').textContent = lastToolsInfo.scrcpyPath || t('tools.absent');
  if (activeToast) $('toastBanner').textContent = format(activeToast);
  renderDevices();
  renderSavedDevices();
}
$('langSelect').onchange = e => applyLanguage(e.target.value,true);
applyLanguage(detectDefaultLang());
refreshAll(true);
setInterval(() => refreshAll(true),3500);
