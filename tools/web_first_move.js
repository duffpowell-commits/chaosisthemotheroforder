// First-move timer (Dec 1, 2026; Blitzo build 76 asked for the fight stall to be a number, not a guess).
// Opens the web build in headless Chromium at 1280x720, FIGHT NOW -> Go, clicks a blue tile next to You, and
// measures how long the page's main thread stays blocked. On a GPU-less browser (SwiftShader / llvmpipe) the
// first move has stalled ~5 min since at least build 62 (main too); a real GPU is expected to take < 1 s.
//   node tools/web_first_move.js http://localhost:8060/   -> prints "FIRST MOVE <ms> ms" (and saves first_move.png)
// Measured Dec 1, 2026 on build 77 (4a32739), sandbox Chromium + SwiftShader: FIRST MOVE 351293 ms (You moved).
// Exit code is 0 either way: it's a measurement, not a pass/fail gate (CI runners have no GPU).
const pw = require('playwright');
const url = process.argv[2] || 'http://localhost:8060/';
(async () => {
  const b = await pw.chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await (await b.newContext({ viewport: { width: 1280, height: 720 } })).newPage();
  await p.goto(url);
  await p.waitForFunction(() => !document.getElementById('status') || getComputedStyle(document.getElementById('status')).visibility === 'hidden', null, { timeout: 300000 });
  await p.waitForTimeout(5000);
  await p.mouse.click(160, 584);          // FIGHT NOW (poster title, NOOT M3; was 158, 437)
  await p.waitForTimeout(40000);
  await p.mouse.click(889, 507);          // Go
  await p.waitForTimeout(4000);
  const ping = () => p.evaluate(() => new Promise(r => requestAnimationFrame(() => r(performance.now()))));
  await ping();
  const t0 = Date.now();
  await p.mouse.click(440, 400);          // the blue tile just above You (home framing)
  let blocked = -1;
  for (let i = 0; i < 80; i++) {          // up to ~20 min
    try {
      await Promise.race([ping(), new Promise((_, j) => setTimeout(() => j(new Error('t')), 15000))]);
      blocked = Date.now() - t0;
      break;
    } catch (e) { /* still blocked */ }
  }
  console.log(blocked >= 0 ? `FIRST MOVE ${blocked} ms` : 'FIRST MOVE > 20 min');
  await p.screenshot({ path: 'first_move.png', timeout: 120000 }).catch(() => {});
  await b.close();
})().catch(e => { console.error(e); process.exit(1); });
