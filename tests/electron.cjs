const { _electron } = require("playwright");
const path = require("node:path");
const assert = require("node:assert/strict");
(async()=>{
  const app = await _electron.launch({
    executablePath:path.resolve("windows/dist-win/win-unpacked/AndroidCast.exe"),
    timeout:45000
  });
  try {
    const page=await app.firstWindow();
    await page.waitForSelector("#langSelect");
    assert.equal(await page.evaluate(()=>typeof window.androidCast?.checkTools),"function");
    for(const lang of ["zh-TW","en","ja","zh-CN"]) {
      await page.selectOption("#langSelect",lang);
      assert.equal(await page.getAttribute("html","lang"),lang);
      assert.equal(await page.locator(".remote-btn svg").count(),10);
      await page.click('[data-tab="settings"]');
      assert.equal(await page.isChecked('#optLogConsent'),false);
      await page.click('[data-tab="mirror"]');
    }
    console.log("PASS packaged Electron startup and locale switching");
  } finally {await app.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
