const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const { pathToFileURL } = require('node:url');
const path = require('node:path');
(async()=>{
 const browser = await chromium.launch({executablePath:process.env.CHROME_PATH || undefined, args:process.env.CI?[]:['--no-sandbox']});
 try {
 const page=await browser.newPage();
 const errors=[];
 page.on('pageerror',e=>{errors.push(e.message);console.error(e)});
 await page.addInitScript(()=>{
   window.events=[];
   window.device={id:'test',displayName:'Pixel 9',state:'device',connectionType:'USB',batteryLevel:84,isReady:true};
   window.androidCast={
     checkTools:async()=>({isReady:true,adbPath:'adb.exe',scrcpyPath:'scrcpy.exe'}),
     listDevices:async()=>window.device?[window.device]:[],onMirrorEnded(){},
     generateQR:async()=>{events.push('qr');return {dataUrl:'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==',serviceName:'demo'}},
     listMDNS:async()=>[{kind:'pairing',address:'192.0.2.1:5555',serviceName:'<test>'}],
     sendKey:async(id,key)=>events.push(key),expandNotifications:async()=>events.push('notify'),
     takeScreenshot:async()=>({fileName:'demo.png',copied:true}),pasteClipboard:async()=>events.push('paste'),
     pushFiles:async()=>[{ok:true,name:'<b>test</b>.apk',key:'files.apk'}],
     toggleMirror:async(d,s)=>{events.push(s);d.isMirroring=!d.isMirroring;return {running:d.isMirroring,recordPath:s.recordVideo?'demo.mp4':null}},
     getSystemInfo:async()=>({appVersion:'1.4.1',platform:'win32',arch:'x64',osRelease:'demo'}),
     sendBugReportEmail:async(report,lang)=>events.push({report,lang})
   };
 });
 await page.goto(pathToFileURL(path.join(__dirname,'../windows/renderer/index.html')).href);
 page.setDefaultTimeout(3000);
 const set=lang=>page.selectOption('#langSelect',lang);
 const tab=name=>page.click('[data-tab="'+name+'"]');
 for(const [width,height] of [[1160,800],[880,580],[1040,700]]){
  await page.setViewportSize({width,height});
  for(const lang of ['zh-TW','en','ja','zh-CN']){
   await set(lang);
   for(const name of ['mirror','wireless','files','guide','settings']){
    await tab(name);
    const bad=await page.evaluate(()=>{
     const active=document.querySelector('.tab-panel.active');
     const bad=[...document.querySelectorAll('[data-i18n]')].filter(e=>!window.I18N_TABLES[language][e.dataset.i18n]||!e.textContent||/\{\w+\}/.test(e.textContent)).map(e=>e.dataset.i18n);
     for(const el of [active,document.querySelector('.topbar'),document.querySelector('.sidebar')])if(el.scrollWidth>el.clientWidth+1)bad.push(el.className+' overflow '+(el.scrollWidth-el.clientWidth));
     if(document.querySelectorAll('.remote-btn svg').length!==10||document.querySelectorAll('input[type=checkbox]').length!==7)bad.push('lost controls');
     if(document.documentElement.lang!==language || $('topbarTitle').textContent!==t('nav.'+active.id.slice(4)))bad.push('language');
     return bad;
    });
    if(bad.length)console.log({lang,name,width,bad});
    errors.push(...bad);
    if(process.env.CAPTURE && width===1160 && name==='mirror')await page.screenshot({path:lang+'.png'});
   }
  }
 }
 console.log('60 layouts checked',errors.length);
 await tab('wireless');
 await page.fill('.mdns-code','123');
 const sessions=await page.evaluate(()=>events.length);
 await set('ja');
 await page.waitForTimeout(3300);
 assert.equal(await page.inputValue('.mdns-code'),'123');
 assert.equal(await page.evaluate(()=>events.length),sessions);
 await tab('mirror');
 await page.evaluate(()=>{window.device.state='offline';window.device.isReady=false;return refreshAll()});
 assert.match(await page.innerText('#heroDeviceSub'),/オフライン/);
 await page.evaluate(()=>{window.device=null;return refreshAll()});
 await set('en');
 assert.equal(await page.innerText('#btnStartMirror'),'Start Control');
 await page.reload();
 assert.equal(await page.inputValue('#langSelect'),'en');
 await page.check('#optRecord');
 await page.click('#btnStartMirror');
 await set('zh-TW');
 assert.match(await page.innerText('#toastBanner'),/demo.mp4/);
 assert.equal(await page.isChecked('#optRecord'),true);
 for(let i=0;i<10;i++)await page.locator('.remote-btn').nth(i).click();
 assert.deepEqual(await page.evaluate(()=>events.slice(-9)),[4,3,187,24,25,164,26,'notify','paste']);
 await page.evaluate(()=>pushFilePaths(['test.apk']));
 await tab('files');
 await set('ja');
 assert.match(await page.innerText('#transferList'),/<b>test<\/b>.*APK/s);
 assert.equal(await page.locator('#transferList b').count(),0);
 await page.click('#btnTopBugReport');
 assert.equal(await page.isDisabled('#btnSendBugEmail'),true);
 assert.equal(await page.evaluate(()=>appLogs.length),0);
 await page.check('#optLogConsent');
 await page.fill('#inputBugNote','A+B & # 測試');
 await page.evaluate(()=>{for(let i=0;i<105;i++)appendLog(msg('state.battery',{level:i}))});
 await set('en');
 assert.equal(await page.evaluate(()=>appLogs.length),100);
 const report=await page.evaluate(()=>buildDiagnosticReport());
 assert.ok(report.includes('A+B & # 測試')&&report.includes('1.4.1')&&!report.includes('undefined'));
 assert.equal((report.match(/Battery /g)||[]).length,40);
 await page.click('#btnSendBugEmail');
 assert.equal(await page.evaluate(()=>events.at(-1).lang),'en');
 await page.evaluate(async()=>{
   window.androidCast.getSystemInfo=()=>new Promise(r=>window.resume=r);
   const p=triggerBugReportEmail();
   $('optLogConsent').click();
   resume({appVersion:'1.4.1'});
   await p;
 });
 assert.equal(await page.evaluate(()=>events.filter(e=>e.report).length),1);
 assert.equal(await page.evaluate(()=>appLogs.length),0);
 assert.deepEqual(errors,[]);
 console.log('PASS language, reconnect state, controls, files, reports, revocation');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
