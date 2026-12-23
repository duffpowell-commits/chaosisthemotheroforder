// A touch the phone takes back must press nothing (Vig, Dec 22, 2026, on PR #52). Godot's browser build turns touchcancel into
// an ordinary lift; scripts/swipe.gd puts that right. Only a real browser shows it, so this isn't in CI.
//   Serve a web export, then: CHROME=<path to a Chromium> node tools/web_cancel_check.js http://localhost:8041/   -> WEB CANCEL PASS
// Chromium only: its DevTools can send a trusted touchcancel. Needs playwright-core. Fresh profile, 663x390, new game, week 1.
const pw = require('playwright-core');
(async () => {
  const b = await pw.chromium.launch({ executablePath: process.env.CHROME, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox'] });
  const c = await b.newContext({ viewport: { width: 663, height: 390 }, isMobile: true, hasTouch: true });
  const p = await c.newPage();
  await p.goto(process.argv[2]);
  await p.waitForFunction(() => !document.getElementById('status') || getComputedStyle(document.getElementById('status')).visibility === 'hidden', null, { timeout: 120000 });
  await p.waitForTimeout(6000);
  const cdp = await c.newCDPSession(p);
  const tap = async (x, y, ms) => { await p.touchscreen.tap(x, y); await p.waitForTimeout(ms); };
  const touch = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts });
  // Only the two cards under the tabs: a button stays lit after a finger leaves it, so the buttons are out of the picture.
  const look = async () => (await p.screenshot({ timeout: 60000, clip: { x: 14, y: 136, width: 268, height: 190 } })).toString('base64');
  await tap(202, 311, 2500); await tap(580, 354, 5000); await tap(600, 25, 4000);   // NEW GAME, BEGIN, SKIP
  let ok = true;
  const say = (good, what) => { ok = ok && good; console.log((good ? 'ok   ' : 'FAIL ') + what); };
  const calm = await look();
  await p.waitForTimeout(800);
  say(await look() === calm, 'the week page stands still, so a changed picture means something was pressed');
  const feed = { x: 450, y: 60 }, depot = { x: 229, y: 115 }, end = { x: 575, y: 360 }, beside = { x: 8, y: 200 };
  const takenBack = async (name, pts, was) => {
    await touch('touchStart', pts.map((q, id) => ({ ...q, id })));
    await p.waitForTimeout(250);
    await touch('touchCancel', []);
    await p.waitForTimeout(1200);
    say(await look() === was, 'a touch taken back on ' + name + ' presses nothing');
  };
  await takenBack('FEED PEOPLE', [feed], calm);
  await takenBack('FREIGHT DEPOT', [depot], calm);
  await takenBack('END THE WEEK', [end], calm);
  await takenBack('two of them at once', [feed, depot], calm);
  await tap(depot.x, depot.y, 1200);
  const other = await look();
  say(other !== calm, 'an ordinary tap on FREIGHT DEPOT still turns the page to it');
  await tap(feed.x, feed.y, 1500);
  const sheet = await look();
  say(sheet !== other, 'and one on the first job opens its sheet');
  await takenBack('the dark beside the sheet', [beside], sheet);
  await tap(beside.x, beside.y, 1500);
  say(await look() === other, 'and a tap there still closes it');
  console.log(ok ? 'WEB CANCEL PASS' : 'WEB CANCEL FAIL');
  await b.close();
  process.exit(ok ? 0 : 1);
})().catch((e) => { console.error(e); process.exit(1); });
