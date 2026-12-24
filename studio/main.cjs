const {app,BrowserWindow}=require('electron');
const {autoUpdater}=require('electron-updater');
const path=require('node:path');
app.whenReady().then(()=>{const win=new BrowserWindow({width:1280,height:850,webPreferences:{contextIsolation:true,nodeIntegration:false,sandbox:true}});win.loadFile(path.join(__dirname,'dist/index.html'));if(app.isPackaged)autoUpdater.checkForUpdatesAndNotify().catch(console.error)});
app.on('window-all-closed',()=>app.quit());