// Browser benchmark of the web build with a large game loaded.
// usage: node bench.js [--profile] [--only name,name] [--out file.json] [--url http://localhost:8765/] [--w 1280 --h 800]
const { launch, injectSave } = require('./harness');
const { SourceMap } = require('./sourcemap');
const fs = require('fs');
const args = process.argv.slice(2);
const opt = (n, d) => { const i = args.indexOf('--' + n); return i >= 0 ? args[i + 1] : d; };
const URL = opt('url', 'http://localhost:8765/');
const PROFILE = true; const VERBOSE = args.includes('--verbose');
const ONLY = opt('only', '').split(',').filter(Boolean);
const OUT = opt('out', '');
const W = +opt('w', 1280), H = +opt('h', 800);
const MAP = opt('map', '/home/user/Flutter_StrategyTown/flutter_app/build/web/main.dart.js.map');

const PROBE = `
window.__p = { frames: [], long: [] };
(function loop() { __p.frames.push(performance.now()); requestAnimationFrame(loop); })();
try { new PerformanceObserver(l => { for (const e of l.getEntries()) __p.long.push([e.startTime, e.duration]); }).observe({ entryTypes: ['longtask'] }); } catch (e) {}
`;

const q = (a, p) => { const s = [...a].sort((x, y) => x - y); return s.length ? s[Math.min(s.length - 1, Math.floor(p * s.length))] : 0; };

(async () => {
  const { browser, ctx, page } = await launch({ width: W, height: H });
  await ctx.route(/gstatic\.com\/flutter-canvaskit\//, r => {
    const f = r.request().url().split('/flutter-canvaskit/')[1].split('/').slice(1).join('/');
    const p = require('path').join(MAP.replace(/main\.dart\.js\.map$/, ''), 'canvaskit', f);
    r.fulfill({ path: p, headers: { 'access-control-allow-origin': '*' } });
  });
  await page.addInitScript(PROBE);
  await injectSave(page, URL);
  await page.reload();
  await page.waitForTimeout(4000);
  const cdp = await ctx.newCDPSession(page);
  await cdp.send('Performance.enable');
  const metrics = async () => Object.fromEntries((await cdp.send('Performance.getMetrics')).metrics.map(m => [m.name, m.value]));
  const results = {};
  const sm = new SourceMap(MAP);
  await cdp.send('Profiler.enable');

  const READBACK = new Set(['createImageBitmap', 'transferFromImageBitmap', 'readPixels', 'getImageData', 'toBlob', 'convertToBlob']);
  async function profileStop() {
    const { profile } = await cdp.send('Profiler.stop');
    const byId = new Map(profile.nodes.map(n => [n.id, n]));
    const dt = profile.timeDeltas; const total = dt.reduce((a, b) => a + b, 0) || 1;
    const self = new Map();
    profile.samples.forEach((id, i) => { self.set(id, (self.get(id) || 0) + dt[i]); });
    const cat = { idle: 0, readback: 0, program: 0, gc: 0, wasm: 0, dart: 0, native: 0 };
    const agg = new Map();
    for (const [id, us] of self) {
      const cf = byId.get(id).callFrame; const fn = cf.functionName || '';
      let c;
      if (fn === '(idle)') c = 'idle'; else if (fn === '(program)') c = 'program'; else if (fn === '(garbage collector)') c = 'gc';
      else if (READBACK.has(fn)) c = 'readback'; else if (fn.startsWith('wasm-function') || fn === 'wasm-to-js' || fn === 'js-to-wasm') c = 'wasm';
      else if (cf.url.includes('main.dart.js')) c = 'dart'; else c = 'native';
      cat[c] += us;
      if (c === 'idle' || c === 'readback' || c === 'program') continue;
      let key = fn || '(anon)';
      if (c === 'dart') { const o = sm.lookup(cf.lineNumber, cf.columnNumber); if (o) key = `${o.file}:${o.line} ${o.name}`; }
      else if (c === 'wasm') key = '[wasm]';
      else key = '[' + key + ']';
      agg.set(key, (agg.get(key) || 0) + us);
    }
    // inclusive time per function (each function counted once per sample)
    const parent = new Map(); for (const n of profile.nodes) for (const c of n.children || []) parent.set(c, n.id);
    const keyOf = id => { const cf = byId.get(id).callFrame; const fn = cf.functionName || '';
      if (cf.url.includes('main.dart.js')) { const o = sm.lookup(cf.lineNumber, cf.columnNumber); return o ? `${o.file}:${o.line} ${o.name}` : fn; } return '[' + fn + ']'; };
    const keyCache = new Map(); const kc = id => { let k = keyCache.get(id); if (k === undefined) { k = keyOf(id); keyCache.set(id, k); } return k; };
    const incl = new Map();
    profile.samples.forEach((id, i) => { const seen = new Set(); for (let n = id; n !== undefined; n = parent.get(n)) { const k = kc(n); if (!seen.has(k)) { seen.add(k); incl.set(k, (incl.get(k) || 0) + dt[i]); } } });
    const inclTop = [...incl.entries()].filter(([k]) => !k.startsWith('[') ).sort((a, b) => b[1] - a[1]).slice(0, 400).map(([k, v]) => [k, +(v / 1000).toFixed(1)]);
    const ms = v => +(v / 1000).toFixed(0);
    const app = total - cat.idle - cat.readback - cat.program;
    return { app_ms: ms(app), cat: Object.fromEntries(Object.entries(cat).map(([k, v]) => [k, ms(v)])), incl: inclTop, top: [...agg.entries()].sort((a, b) => b[1] - a[1]).slice(0, 25).map(([k, v]) => [k, +(v / 1000).toFixed(1)]) };
  }

  async function measure(name, fn, { settle = 0 } = {}) {
    if (ONLY.length && !ONLY.includes(name)) { if (name === 'load') await fn(); return; }
    const t0 = await page.evaluate(() => performance.now());
    const m0 = await metrics();
    await cdp.send('Profiler.start');
    await fn();
    if (settle) await page.waitForTimeout(settle);
    const prof = await profileStop();
    const m1 = await metrics();
    const { frames, long, t1 } = await page.evaluate((t0) => ({ frames: __p.frames.filter(t => t >= t0), long: __p.long.filter(l => l[0] >= t0 - 1), t1: performance.now() }), t0);
    const gaps = frames.slice(1).map((t, i) => t - frames[i]);
    const wall = t1 - t0;
    const r = {
      wall_ms: +wall.toFixed(0), frames: frames.length,
      gap_p50: +q(gaps, 0.5).toFixed(1), gap_p95: +q(gaps, 0.95).toFixed(1), gap_max: +Math.max(0, ...gaps).toFixed(0),
      longtask_sum_ms: +long.reduce((a, l) => a + l[1], 0).toFixed(0), longtask_max_ms: +Math.max(0, ...long.map(l => l[1])).toFixed(0),
      app_ms: prof.app_ms, app_per_frame_ms: frames.length ? +(prof.app_ms / frames.length).toFixed(2) : 0,
      readback_ms: prof.cat.readback, wasm_ms: prof.cat.wasm, dart_ms: prof.cat.dart, gc_ms: prof.cat.gc,
    };
    results[name] = r;
    console.log(name.padEnd(14), JSON.stringify(r));
    results[name].top = prof.top; results[name].incl = prof.incl;
    if (args.includes('--incl')) for (const [k, ms] of prof.incl.filter(([k]) => /(screens\/|ui3d\/|services\/|widgets\/|src\/(rules|agents|models|commands|services)|packages\/game_core)/.test(k) && !/_engine|async|rti\.dart/.test(k))) console.log('  incl', String(ms).padStart(8), 'ms', k);
    if (VERBOSE) for (const [k, ms] of prof.top.slice(0, 14)) console.log('   ', String(ms).padStart(8), 'ms', k);
  }

  const click = (x, y, wait = 400) => async () => { await page.mouse.click(x, y); await page.waitForTimeout(wait); };

  // ---- scenarios
  await measure('load', async () => { await page.mouse.click(240, 395); await page.waitForTimeout(9000); });
  await page.mouse.click(1244, 662); await page.waitForTimeout(2500); // jump to my first city
  await measure('idle', async () => { await page.waitForTimeout(4000); });
  await measure('pan', async () => {
    for (let i = 0; i < 4; i++) {
      await page.mouse.move(700, 400); await page.mouse.down();
      await page.mouse.move(400, 250, { steps: 24 }); await page.mouse.move(700, 400, { steps: 24 }); await page.mouse.up();
    }
  });
  await measure('zoom', async () => {
    for (let i = 0; i < 4; i++) { await page.mouse.click(32, 400); await page.waitForTimeout(350); }
    for (let i = 0; i < 4; i++) { await page.mouse.click(32, 452); await page.waitForTimeout(350); }
    await page.mouse.move(640, 400);
    for (let i = 0; i < 10; i++) { await page.mouse.wheel(0, -120); await page.waitForTimeout(120); }
    for (let i = 0; i < 10; i++) { await page.mouse.wheel(0, 120); await page.waitForTimeout(120); }
  });
  await measure('select', async () => {
    for (const [x, y] of [[640, 380], [600, 330], [700, 420], [560, 450], [660, 300], [760, 380], [500, 380], [640, 480]]) { await page.mouse.click(x, y); await page.waitForTimeout(450); }
    await page.keyboard.press('Escape'); await page.waitForTimeout(300);
  });
  await measure('hud', async () => { // open and close the HUD panels
    await page.keyboard.press('s'); await page.waitForTimeout(1500); await page.keyboard.press('Escape'); await page.waitForTimeout(500);
    await page.keyboard.press('r'); await page.waitForTimeout(1500); await page.keyboard.press('Escape'); await page.waitForTimeout(500);
    await page.keyboard.press('d'); await page.waitForTimeout(1500); await page.keyboard.press('Escape'); await page.waitForTimeout(500);
  });
  for (let i = 1; i <= 3; i++) {
    await measure('endturn' + i, async () => { await page.keyboard.press('Enter'); await page.waitForTimeout(9000); });
  }
  if (OUT) fs.writeFileSync(OUT, JSON.stringify(results, null, 1));
  await browser.close();
})();
