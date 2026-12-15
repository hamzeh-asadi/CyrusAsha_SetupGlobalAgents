// Verify the local standalone skill preview; uses installed Playwright, never downloads.
import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {fileURLToPath,pathToFileURL} from 'node:url';
import path from 'node:path';
const require=createRequire(import.meta.url);
const {chromium}=require(process.env.CYRUSASHA_PLAYWRIGHT_MODULE||'playwright');
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const url=process.env.CYRUSASHA_PREVIEW_URL||pathToFileURL(path.join(root,'examples','preview.html')).href;
assert.ok(url.startsWith('file:')||/^https?:\/\/(127\.0\.0\.1|localhost)(:\d+)?\//.test(url),'Use a local fixture only');
const palettes=['indigo','teal','amber','rose','emerald','slate','cyrus-gold','sapphire','amethyst','copper','forest','aurora'];
const viewports=[[320,640],[360,800],[390,844],[430,932],[768,1024],[844,390],[1024,768],[1440,900]];
const browser=await chromium.launch({channel:process.env.CYRUSASHA_BROWSER_CHANNEL||'msedge',headless:true});
let checks=0, themeChecks=0;
try {
 for(const [width,height] of viewports){
  const touch=width<=844;
  const context=await browser.newContext({viewport:{width,height},hasTouch:touch,isMobile:touch,reducedMotion:'no-preference'});
  const page=await context.newPage();
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(url,{waitUntil:'load'});
  const control=page.locator('[data-ca-mode]'); const picker=page.locator('.ca-theme-picker summary'); assert.equal(await picker.count(),1); await picker.click(); await page.locator('select[data-ca-palette]').selectOption('forest'); assert.equal(await page.locator('html').getAttribute('data-theme'),'forest'); await control.press('Escape'); assert.equal(await page.locator('.ca-theme-picker').getAttribute('open'),null);
  for(const dir of ['rtl','ltr']){
   if(dir==='ltr')await page.locator('#direction').click();
   for(const mode of ['light','dark']){
    await picker.click(); await control.selectOption(mode); await control.press('Escape');
    // Exercise all themes at smallest phone and desktop; a representative theme at other sizes.
    for(const palette of width===320||width===1440?palettes:['cyrus-gold']){
     await page.locator(`button[data-ca-palette="${palette}"]`).click();
     const actual=await page.evaluate(()=>({width:document.documentElement.clientWidth,scroll:document.documentElement.scrollWidth,
       mode:document.documentElement.dataset.mode,theme:document.documentElement.dataset.theme,dir:document.documentElement.dir,
       pressed:document.querySelectorAll('[data-ca-palette][aria-pressed=true]').length,
       targetSizes:[...document.querySelectorAll('.ca-theme-picker summary,.controls button,.hero-actions a,.palette')].map(x=>({w:x.getBoundingClientRect().width,h:x.getBoundingClientRect().height})),
       motion:getComputedStyle(document.querySelector('.ca-monolith')).animationName}));
     assert.equal(actual.mode,mode);assert.equal(actual.theme,palette);assert.equal(actual.dir,dir);assert.equal(actual.pressed,1);
     assert.ok(actual.scroll<=actual.width+1,`overflow at ${width} ${dir} ${mode} ${palette} (${actual.scroll}/${actual.width})`);
     assert.ok(actual.targetSizes.every(x=>x.w>=43.9&&x.h>=43.9),`small primary control at ${width}`);
     if(touch)assert.equal(actual.motion,'none',`touch animation still running at ${width}`);
     themeChecks++;checks++;
    }
   }
  }
  await picker.click(); await page.locator('[data-ca-motion-control]').uncheck(); await control.press('Escape');
  assert.equal(await page.locator('.ca-monolith').evaluate(x=>getComputedStyle(x).animationName),'none');
  await page.locator('#sample-button').click();
  assert.ok((await page.locator('#sample-output').textContent()).trim());
  await page.reload({waitUntil:'load'});
  assert.equal(await page.locator('html').getAttribute('data-ca-motion'),'off');
  assert.equal(await page.locator('html').getAttribute('data-mode'),'dark');
  if(width===320){ // Keyboard access and one local overflow region, not the whole page.
   const table=await page.locator('.ca-table-region').evaluate(x=>({client:x.clientWidth,scroll:x.scrollWidth}));
   assert.ok(table.scroll>table.client,'wide table should scroll locally at phone width');
   await page.locator('.ca-table-region').focus(); assert.ok(await page.locator('.ca-table-region').evaluate(x=>x===document.activeElement));
  }
  await picker.click(); await page.locator('[data-ca-motion-control]').check(); await control.press('Escape');
  await page.emulateMedia({reducedMotion:'reduce'});
  assert.equal(await page.locator('.ca-monolith').evaluate(x=>getComputedStyle(x).animationName),'none');
  assert.equal(await page.locator('.ca-beacon').evaluate(x=>getComputedStyle(x).animationName),'none');
  assert.deepEqual(errors,[]);
  console.log(`PASS ${width}x${height} RTL/LTR light/dark, targets, persistence, motion`);
  await context.close();
 }
 console.log(`PASS ${viewports.length} viewports; ${themeChecks} visual-state checks. This is browser emulation, not real-device or full WCAG certification.`);
}finally{await browser.close()}
