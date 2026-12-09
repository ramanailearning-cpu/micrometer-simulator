const { app, BrowserWindow, Menu } = require('electron');
const path = require('path');
const fs = require('fs');

function resolveIndexHtml() {
  // Packaged inside Electron app vs running directly from repo checkout
  const bundled = path.join(__dirname, 'app', 'index.html');
  if (fs.existsSync(bundled)) return bundled;
  return path.join(__dirname, '..', 'docs', 'index.html');
}

function createWindow() {
  const win = new BrowserWindow({
    width: 1280,
    height: 800,
    minWidth: 960,
    minHeight: 660,
    title: 'Micrometer Simulator',
    icon: path.join(__dirname, 'icon.ico'),
    backgroundColor: '#11141a',
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false,
    },
  });

  win.loadFile(resolveIndexHtml());

  const run = (code) => {
    if (!win.isDestroyed()) win.webContents.executeJavaScript(code).catch(() => {});
  };

  const menuTemplate = [
    {
      label: 'File',
      submenu: [{ role: 'quit' }],
    },
    {
      label: 'Instrument',
      submenu: [
        { label: 'Outside Micrometer', accelerator: 'CmdOrCtrl+O', click: () => run("window.MicrometerAppAPI.setKind('outside')") },
        { label: 'Inside Micrometer', accelerator: 'CmdOrCtrl+I', click: () => run("window.MicrometerAppAPI.setKind('inside')") },
        { label: 'Depth Micrometer', accelerator: 'CmdOrCtrl+D', click: () => run("window.MicrometerAppAPI.setKind('depth')") },
        { label: 'Vernier Caliper', accelerator: 'CmdOrCtrl+5', click: () => run("window.MicrometerAppAPI.setKind('vernierCaliper')") },
        { label: 'Dial Caliper', accelerator: 'CmdOrCtrl+6', click: () => run("window.MicrometerAppAPI.setKind('dialCaliper')") },
        { label: 'Dial Indicator', accelerator: 'CmdOrCtrl+7', click: () => run("window.MicrometerAppAPI.setKind('dialIndicator')") },
        { type: 'separator' },
        { label: 'Metric Standard (0.01 mm)', accelerator: 'CmdOrCtrl+1', click: () => run("window.MicrometerAppAPI.setSystem('metric'); window.MicrometerAppAPI.setScaleType('standard')") },
        { label: 'Metric Vernier (0.001 mm)', accelerator: 'CmdOrCtrl+2', click: () => run("window.MicrometerAppAPI.setSystem('metric'); window.MicrometerAppAPI.setScaleType('vernier')") },
        { label: 'Imperial Standard (0.001")', accelerator: 'CmdOrCtrl+3', click: () => run("window.MicrometerAppAPI.setSystem('imperial'); window.MicrometerAppAPI.setScaleType('standard')") },
        { label: 'Imperial Vernier (0.0001")', accelerator: 'CmdOrCtrl+4', click: () => run("window.MicrometerAppAPI.setSystem('imperial'); window.MicrometerAppAPI.setScaleType('vernier')") },
        { type: 'separator' },
        { label: 'Lock / Unlock Spindle', accelerator: 'CmdOrCtrl+L', click: () => run('window.MicrometerAppAPI.toggleLock()') },
        { label: 'Hide / Show Digital Readout', accelerator: 'CmdOrCtrl+E', click: () => run('window.MicrometerAppAPI.toggleHideReadout()') },
        { label: 'Zero / Retract to Minimum', accelerator: 'CmdOrCtrl+0', click: () => run('window.MicrometerAppAPI.zeroMicrometer()') },
      ],
    },
    {
      label: 'View',
      submenu: [
        { role: 'reload' },
        { role: 'resetZoom' },
        { role: 'zoomIn' },
        { role: 'zoomOut' },
        { type: 'separator' },
        { role: 'togglefullscreen' },
      ],
    },
  ];

  Menu.setApplicationMenu(Menu.buildFromTemplate(menuTemplate));
}

app.whenReady().then(() => {
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
