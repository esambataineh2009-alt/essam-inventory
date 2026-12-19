const { app, BrowserWindow, shell, session, dialog } = require("electron");
const fs = require("fs");
const path = require("path");

// The portable launcher sets PORTABLE_EXECUTABLE_DIR to the folder containing
// the USB EXE. Keep Chromium's Local Storage, cache and settings beside it.
const portableRoot = process.env.PORTABLE_EXECUTABLE_DIR ||
  (app.isPackaged ? path.dirname(app.getPath("exe")) : __dirname);
const portableDataDir = path.join(portableRoot, "TajerPRO-Data");

try {
  fs.mkdirSync(portableDataDir, { recursive: true });
  app.setPath("userData", portableDataDir);
} catch (error) {
  dialog.showErrorBox(
    "Tajer PRO - تعذر الوصول إلى الفلاشة",
    "لم أستطع إنشاء مجلد البيانات على الفلاشة. تأكد أن الفلاشة موصولة وبها مساحة وأنها تسمح بالكتابة.\n\n" + error.message
  );
  app.quit();
}

const gotLock = app.requestSingleInstanceLock();
if (!gotLock) {
  app.quit();
} else {
  app.on("second-instance", () => {
    const win = BrowserWindow.getAllWindows()[0];
    if (win) {
      if (win.isMinimized()) win.restore();
      win.focus();
    }
  });

  function createWindow() {
    const win = new BrowserWindow({
      width: 1440,
      height: 920,
      minWidth: 980,
      minHeight: 680,
      show: false,
      autoHideMenuBar: true,
      backgroundColor: "#061a35",
      webPreferences: {
        nodeIntegration: false,
        contextIsolation: true,
        sandbox: true,
        webSecurity: true
      }
    });

    win.once("ready-to-show", () => win.show());

    win.webContents.setWindowOpenHandler(({ url }) => {
      if (url === "about:blank") {
        return {
          action: "allow",
          overrideBrowserWindowOptions: {
            autoHideMenuBar: true,
            webPreferences: {
              nodeIntegration: false,
              contextIsolation: true,
              sandbox: true,
              webSecurity: true
            }
          }
        };
      }
      if (/^https:\/\/(wa\.me|api\.whatsapp\.com|web\.whatsapp\.com)\//i.test(url)) {
        shell.openExternal(url);
      }
      return { action: "deny" };
    });

    win.webContents.on("will-navigate", (event, url) => {
      if (!url.startsWith("file://")) event.preventDefault();
    });

    win.loadFile(path.join(__dirname, "index.html"));
  }

  app.setAppUserModelId("com.tajerpro.desktop");
  app.whenReady().then(() => {
    // Keep exported JSON/CSV backups on the same USB drive by default.
    session.defaultSession.on("will-download", (event, item) => {
      const target = path.join(portableDataDir, path.basename(item.getFilename()));
      item.setSavePath(target);
    });
    createWindow();
    app.on("activate", () => {
      if (BrowserWindow.getAllWindows().length === 0) createWindow();
    });
  });

  app.on("window-all-closed", () => {
    if (process.platform !== "darwin") app.quit();
  });
}
