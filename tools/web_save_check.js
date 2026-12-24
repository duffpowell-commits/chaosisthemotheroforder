// Taking a job back while the browser is still copying your saves must not trip that copy (scripts/saved_file.gd; Vig's find in
// Wildmade, Dec 23, 2026). Only a real browser shows it, so this isn't in CI.
//   Serve a web export, then: CHROME=<path to a Chromium> node tools/web_save_check.js http://localhost:8041/   -> WEB SAVE PASS
// Needs playwright-core. Fresh profile, 663x390, new game, week 1. The browser is held in the middle of a copy.
const pw = require('playwright-core'), fs = require('fs'), os = require('os'), path = require('path');
const { execSync } = require('child_process');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'web_save_'));
const nap = (ms) => new Promise((r) => setTimeout(r, ms));
let p, trips = [];
const open = async () => {
  const c = await pw.chromium.launchPersistentContext(dir, { executablePath: process.env.CHROME, viewport: { width: 663, height: 390 }, isMobile: true, hasTouch: true,
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox'] });
  p = c.pages()[0];
  p.on('console', (m) => { if (/Failed to save|SCRIPT ERROR/.test(m.text())) trips.push(m.text().slice(0, 120)); });
  await p.addInitScript(() => {   // the copy lists the stored files with a cursor, then reads the game's: window.hold stops it between the two
    const real = IDBIndex.prototype.openKeyCursor;
    window.copying = 0;
    IDBIndex.prototype.openKeyCursor = function (...a) {
      const q = real.apply(this, a), out = {};
      q.onsuccess = (e) => {
        if (e.target.result) return out.onsuccess(e);
        window.copying++;
        const go = () => { if (window.hold) return setTimeout(go, 50); window.copying--; out.onsuccess({ target: { result: null } }); };
        go();
      };
      q.onerror = (e) => out.onerror && out.onerror(e);
      return out;
    };
  });
  await p.goto(process.argv[2]);
  await p.waitForFunction(() => { const e = document.getElementById('status'); return !e || getComputedStyle(e).visibility === 'hidden'; }, null, { timeout: 120000 });
  await nap(5000);
};
const kill = async () => {
  try { execSync('pkill -9 -f ' + dir); } catch (e) { /* it reports the browser it killed */ }
  await nap(1200);
  for (const f of ['SingletonLock', 'SingletonCookie', 'SingletonSocket']) fs.rmSync(path.join(dir, f), { force: true });
};
// What the browser itself holds, not what the game thinks.
const plan = () => p.evaluate(() => new Promise((r) => {
  const o = indexedDB.open('/userfs');
  o.onsuccess = () => {
    const s = o.result.transaction('FILE_DATA').objectStore('FILE_DATA'), k = s.getAllKeys(), v = s.getAll();
    v.onsuccess = () => { const i = k.result.findIndex((n) => n.endsWith('/plan.save')); o.result.close(); r(i < 0 ? '' : new TextDecoder().decode(v.result[i].contents)); };
  };
}));
const tap = async (x, y, ms) => { await p.touchscreen.tap(x, y); await nap(ms); };
const until = async (test, ms) => { for (const t = Date.now(); Date.now() - t < ms; await nap(100)) if (await test()) return true; return false; };
(async () => {
  let ok = true;
  const say = (good, what) => { ok = ok && good; console.log((good ? 'ok   ' : 'FAIL ') + what); };
  await open();
  await tap(202, 311, 2500); await tap(580, 354, 5000); await tap(600, 25, 6000);   // NEW GAME, BEGIN, SKIP
  await tap(450, 55, 2000); await tap(296, 150, 500);                              // FEED PEOPLE, You
  say(await until(async () => /"op":0/.test(await plan()), 20000), 'the browser keeps the job you gave');
  await p.evaluate(() => { window.hold = true; });
  await tap(450, 55, 2500); await tap(430, 150, 2500);                             // Mara goes too: a new copy starts, and is held
  say(await until(() => p.evaluate(() => window.copying > 0), 10000), 'and is in the middle of copying');
  await tap(450, 55, 2500); await tap(296, 150, 2500);                             // take You back,
  await tap(450, 55, 2500); await tap(430, 150, 4000);                             // then Mara
  say(/"op"/.test(await plan()), 'while you take it back');
  await p.evaluate(() => { window.hold = false; });
  await nap(6000);
  say(trips.length === 0, 'the copy goes through' + (trips.length ? ': ' + trips[0] : ''));
  await kill();
  await open();
  say(!/"op"/.test(await plan()), 'after a kill the job is still taken back');
  // The other way round: killed before the browser has copied it, you get the job back as it was, never half a save.
  await tap(300, 311, 6000);                                                       // CONTINUE
  await tap(450, 55, 2500); await tap(296, 150, 500);
  say(await until(async () => /"op":0/.test(await plan()), 20000), 'given again, and kept');
  const whole = await plan();
  await until(() => p.evaluate(() => window.copying === 0), 10000);
  await p.evaluate(() => { window.hold = true; });
  await tap(450, 55, 2500); await tap(296, 150, 4000);                             // taken back, but the copy is held
  say(await until(() => p.evaluate(() => window.copying > 0), 10000), 'taken back, and the browser is killed before it copies that');
  await kill();
  await open();
  say(await plan() === whole, 'the job is back, whole');
  console.log(ok ? 'WEB SAVE PASS' : 'WEB SAVE FAIL');
  await kill();
  fs.rmSync(dir, { recursive: true, force: true });
  process.exit(ok ? 0 : 1);
})().catch((e) => { console.error(e); process.exit(1); });
