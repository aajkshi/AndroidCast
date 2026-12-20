const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('androidCast', {
  checkTools: () => ipcRenderer.invoke('tools:check'),
  restartADB: () => ipcRenderer.invoke('adb:restart'),
  listDevices: () => ipcRenderer.invoke('adb:devices'),
  toggleMirror: (device, settings) => ipcRenderer.invoke('scrcpy:toggle', { device, settings }),
  sendKey: (serial, keyCode) => ipcRenderer.invoke('adb:keyevent', { serial, keyCode }),
  expandNotifications: (serial) => ipcRenderer.invoke('adb:notifications', { serial }),
  pasteClipboard: (serial) => ipcRenderer.invoke('adb:pasteClipboard', { serial }),
  takeScreenshot: (serial) => ipcRenderer.invoke('adb:screenshot', { serial }),
  switchToWiFi: (serial, ipAddress) => ipcRenderer.invoke('adb:tcpip', { serial, ipAddress }),
  connectWiFi: (address) => ipcRenderer.invoke('adb:connect', { address }),
  pairWiFi: (address, code) => ipcRenderer.invoke('adb:pair', { address, code }),
  disconnectWiFi: (address) => ipcRenderer.invoke('adb:disconnect', { address }),
  listMDNS: () => ipcRenderer.invoke('adb:mdns'),
  generateQR: () => ipcRenderer.invoke('qr:generate'),
  pushFiles: (serial, filePaths) => ipcRenderer.invoke('adb:pushFiles', { serial, filePaths }),
  pickFiles: () => ipcRenderer.invoke('dialog:pickFiles'),
  openFolder: (folderType) => ipcRenderer.invoke('shell:openFolder', folderType),
  getSystemInfo: () => ipcRenderer.invoke('system:info'),
  sendBugReportEmail: (report, language) => ipcRenderer.invoke('report:sendEmail', { report, language }),
  onMirrorEnded: (cb) => ipcRenderer.on('scrcpy:ended', (_e, serial) => cb(serial))
});
