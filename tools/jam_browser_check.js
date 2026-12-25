// One Night in Port Varga in a real browser, with real touches (a rule from Vig, Dec 23, 2026: a result he has seen has to survive
// the browser being killed the moment it shows). Starts one step from the end of job one, leaves, and kills the whole browser on the result.
//   godot --headless --path . --script tools/jam_browser_check.gd -- /tmp/night.save
//   CHROME=<chromium> node tools/jam_browser_check.js DIR /tmp/night.save [slow|stalled]     DIR = the export (tools/jam_web.sh)
// slow: the browser takes 3 s longer to put a file away. stalled: it never does, and he is told instead of being shown a result.
// Needs playwright-core. Prints JAM BROWSER PASS. Pictures in /tmp/jam_*.png
const pw = require('playwright-core'), http = require('http'), fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const [, , dir, save, how] = process.argv, profile = fs.mkdtempSync('/tmp/jam_profile_'), bad = [];
const FILE = '/userfs/godot/app_userdata/One Night in Port Varga/night.save';
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((q, r) => {
  const f = path.join(dir, path.basename(new URL(q.url, 'http://x').pathname) || 'index.html');
  if (!fs.existsSync(f)) return r.writeHead(404).end();
  r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r);
});
const nap = (ms) => new Promise((r) => setTimeout(r, ms));
let c, p, lines;
const open = async (url) => {
  c = await pw.chromium.launchPersistentContext(profile, { executablePath: process.env.CHROME, viewport: { width: 844, height: 390 }, isMobile: true, hasTouch: true, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox'] });
  p = c.pages()[0]; lines = [];
  p.on('console', (m) => { lines.push([Date.now(), m.text()]); if (/SCRIPT ERROR|Failed to save|USER ERROR/.test(m.text())) bad.push(m.text().slice(0, 200)); });
  await p.addInitScript(() => {   // Godot lists what the browser holds, then copies: a slow phone sits between the two
    const cursor = IDBIndex.prototype.openKeyCursor;
    IDBIndex.prototype.openKeyCursor = function (...a) {
      const q = cursor.apply(this, a), out = {};
      q.onsuccess = (e) => { if (e.target.result || !window.slow) out.onsuccess(e); else if (window.slow > 0) setTimeout(() => out.onsuccess({ target: { result: null } }), window.slow); };
      q.onerror = (e) => out.onerror && out.onerror(e);
      return out;
    };
  });
  await p.goto(url);
};
const said = async (re, ms) => { for (const t = Date.now(); Date.now() - t < ms; await nap(5)) { const l = lines.find((x) => re.test(x[1])); if (l) return l; } return null; };
const kill = async () => { try { execFileSync('pkill', ['-9', '-f', profile]); } catch (e) { /* gone already */ } await nap(1200); for (const f of ['SingletonLock', 'SingletonCookie', 'SingletonSocket']) fs.rmSync(`${profile}/${f}`, { force: true }); };
const stored = (put) => p.evaluate(([file, text]) => new Promise((done) => {
  const o = indexedDB.open('/userfs', 21);
  o.onupgradeneeded = () => { const s = o.result.createObjectStore('FILE_DATA'); s.createIndex('timestamp', 'timestamp', { unique: false }); };
  o.onsuccess = () => {
    const t = o.result.transaction('FILE_DATA', 'readwrite').objectStore('FILE_DATA');
    if (text === null) { t.get(file).onsuccess = (e) => { o.result.close(); done(e.target.result ? new TextDecoder().decode(e.target.result.contents) : null); }; return; }
    let at = ''; for (const d of file.split('/').slice(1, -1)) { at += '/' + d; if (at !== '/userfs') t.put({ timestamp: new Date(), mode: 16877 }, at); }
    t.put({ timestamp: new Date(), mode: 33206, contents: new TextEncoder().encode(text) }, file).onsuccess = () => { o.result.close(); done(true); };
  };
}), [FILE, put === undefined ? null : put]);
const shot = (n) => p.screenshot({ path: `/tmp/jam_${n}.png`, timeout: 60000 });

(async () => {
  await new Promise((r) => server.listen(0, r));
  const url = `http://localhost:${server.address().port}/`;
  await open(url + 'index.icon.png');
  await stored(fs.readFileSync(save, 'utf8'));
  await p.goto(url + 'index.html');
  if (!await said(/^night: title/, 120000)) bad.push('no title');
  await nap(1500); await shot('title');
  await p.touchscreen.tap(...(process.env.CARRY_ON || '110,302').split(',').map(Number));
  await nap(9000); await shot('fight');
  if (how) await p.evaluate((ms) => { window.slow = ms; }, how === 'slow' ? 3000 : -1);
  const from = Date.now();
  await p.touchscreen.tap(...(process.env.LEAVE || '640,355').split(',').map(Number));
  if (how) { await nap(1800); await shot('saving'); }
  const shown = await said(/^night: after_one/, how === 'stalled' ? 12000 : 30000);
  if (how === 'stalled') {
    if (shown) bad.push('a result was shown that the browser never kept');
    await shot('stalled');
  } else if (!shown) { bad.push('the result never came'); await shot('nothing'); }
  else {
    await kill();
    const over = await said(/^night: job over/, 1); console.log(`result ${shown[0] - over[0]} ms after the job was over (${over[0] - from} ms after the tap); the browser was killed on it`);
    await open(url + 'index.icon.png');
    const kept = JSON.parse(await stored() || '{}');
    console.log(`kept: ${kept.stage}, footage ${kept.one && kept.one.success}`);
    if (kept.stage !== 'after_one' || !kept.one.success) bad.push('the result was not in the browser');
    await p.goto(url + 'index.html'); await said(/^night: title/, 120000); await nap(1500);
    await p.touchscreen.tap(...(process.env.CARRY_ON || '110,302').split(',').map(Number));
    if (!await said(/^night: after_one/, 10000)) bad.push('and it did not open on it');
    await nap(1500); await shot('back');
  }
  await kill(); server.close(); fs.rmSync(profile, { recursive: true, force: true });
  console.log(bad.length ? 'JAM BROWSER FAIL: ' + bad.join(' | ') : 'JAM BROWSER PASS');
  process.exit(bad.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
