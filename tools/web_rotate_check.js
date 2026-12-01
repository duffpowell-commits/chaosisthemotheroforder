// Upright-phone tap check (Dec 1, 2026). The web build turns the game sideways in portrait (web/portrait_rotate.js)
// and must hand Godot the rotated touch point. WebKit ignored the old per-Touch remap, so upright taps landed in
// the wrong place there. Serve a web export, then:
//   PLAYWRIGHT_BROWSERS_PATH=<dir with webkit> node tools/web_rotate_check.js webkit|chromium http://localhost:8060/
// Taps FIGHT NOW on an iPhone 11 held upright and checks the canvas got (88, 250) for a screen tap at (164, 88).
// Emulation only, not a real iPhone. Prints ROTATE PASS / ROTATE FAIL.
const pw = require('playwright');
const [, , which, url] = process.argv;
(async () => {
  const b = await pw[which].launch(which === 'chromium' ? { args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] } : {});
  const d = pw.devices['iPhone 11'];
  const c = await b.newContext(which === 'chromium' ? { viewport: d.viewport, deviceScaleFactor: 2, isMobile: true, hasTouch: true } : d);
  const p = await c.newPage();
  await p.goto(url);
  await p.waitForFunction(() => !document.getElementById('status') || getComputedStyle(document.getElementById('status')).visibility === 'hidden', null, { timeout: 300000 });
  await p.waitForTimeout(6000);
  await p.evaluate(() => { window.__t = []; document.getElementById('canvas').addEventListener('touchstart', e => { const t = e.changedTouches[0]; window.__t.push([t.clientX, t.clientY]); }); });
  await p.touchscreen.tap(164, 88);
  await p.waitForTimeout(1000);
  const got = await p.evaluate(() => window.__t);
  const ok = got.length === 1 && Math.abs(got[0][0] - 88) < 2 && Math.abs(got[0][1] - 250) < 2;
  console.log(which, 'canvas got', JSON.stringify(got), ok ? 'ROTATE PASS' : 'ROTATE FAIL');
  await b.close();
  process.exit(ok ? 0 : 1);
})().catch(e => { console.error(e); process.exit(1); });
