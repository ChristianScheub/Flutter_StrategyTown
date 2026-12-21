#!/usr/bin/env node
// Measures the realistic map in a real, headed Chrome (real GPU).
//
//   node measure.js --save late.json [--url http://localhost:8765/] [--query "fps=1&cascades=2"]
//        [--phases idle,pan,zoom,travel] [--secs 20] [--mode fps|trace|profile] [--out dir] [--label name]
//        [--width 1280] [--height 700] [--dpr 0] [--shot 0|1] [--zoomin N] [--probe 0|1] [--rafstack 0|1]   (dpr 0: the screen's own ratio; else emulated)
//
// One run = one fresh Chrome profile: the save is written into IndexedDB, the game is continued,
// the scene is loaded until it stands still, then every phase runs for --secs seconds.
//   fps      only the in-app readout (`?fps=1`), the cheapest and least disturbed numbers
//   trace    a Chrome trace per phase (<out>/<label>-<phase>.trace.json), see analyze_trace.js
//   profile  a V8 CPU profile per phase (<out>/<label>-<phase>.cpuprofile), see analyze_profile.js
// The numbers (fps, ms per frame, draw counts) are printed as one JSON line per phase.
const fs = require('fs');
const path = require('path');
const { launch, sleep } = require('./cdp');
const log = (...a) => console.error(new Date().toISOString().slice(11, 19), ...a);

const argv = process.argv.slice(2);
const opt = (name, fallback) => { const i = argv.indexOf('--' + name); return i >= 0 && i + 1 < argv.length ? argv[i + 1] : fallback; };

const width = +opt('width', 1280), height = +opt('height', 700), dpr = +opt('dpr', 0);
const base = opt('url', 'http://localhost:8765/');
const query = opt('query', '');
const phases = opt('phases', 'idle,pan,zoom').split(',');
const secs = +opt('secs', 20);
const mode = opt('mode', 'fps');
const out = opt('out', '.');
const label = opt('label', 'run');
const savePath = opt('save', '');
const shot = opt('shot', '1') === '1';
const probe = opt('probe', '0') === '1'; // per-pass GPU timing, see glprobe.js
const zoomIn = +opt('zoomin', 0); // wheel notches in before the picture (close-up shots)
const url = `${base}?fps=1${query ? '&' + query : ''}`;

// Enough for busy time per thread and the named slices of the page; the chattier categories
// (cc, viz, gpu, v8) made the stream too big to read back.
const TRACE_CATEGORIES = [
  'toplevel', 'devtools.timeline', 'disabled-by-default-devtools.timeline',
];

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const chrome = await launch({ width, height, dpr, port: 9300 + Math.floor(Math.random() * 500) });
  const { browser, page } = chrome;
  const stats = []; // { t, fps, ms, props, objects, parts }
  const ready = [];
  browser.on((msg) => {
    if (msg.method === 'Runtime.consoleAPICalled' && msg.sessionId === page.sessionId) {
      const text = msg.params.args.map((a) => a.value ?? a.description ?? '').join(' ');
      let m = /^scene-stats ([\d.]+) fps\s+(\d+) ms(?:\s+props (\d+) far (\d+))?(?:\s+objects (\d+) parts (\d+))?(?:\s+walls (\d+))?(?:\s+ground (\d+) tex (\d+) detail (\d+) cache (\d+))?(?:\s+ratio ([\d.]+))?(?:\s+pace (\S+) (\S+))?/.exec(text);
      if (m) stats.push({ t: Date.now(), fps: +m[1], ms: +m[2], props: +m[3] || 0, far: +m[4] || 0, objects: +m[5] || 0, parts: +m[6] || 0, walls: +m[7] || 0, chunks: +m[8] || 0, textured: +m[9] || 0, detail: +m[10] || 0, cached: +m[11] || 0, ratio: +m[12] || 0, pace: m[13] || '', anim: m[14] || '' });
      m = /^scene-stats ready (\S+) after (\d+) ms/.exec(text);
      if (m) ready.push(`${m[1]}:${m[2]}`);
    }
    if (msg.method === 'Runtime.exceptionThrown') console.error('page exception:', JSON.stringify(msg.params.exceptionDetails).slice(0, 300));
  });

  const mouse = (type, x, y, extra = {}) => page.send('Input.dispatchMouseEvent', { type, x, y, button: 'left', buttons: type === 'mouseReleased' ? 0 : 1, clickCount: 1, ...extra });
  const click = async (x, y) => { await mouse('mouseMoved', x, y, { buttons: 0 }); await mouse('mousePressed', x, y); await mouse('mouseReleased', x, y); };

  if (probe) await page.send('Page.addScriptToEvaluateOnNewDocument', { source: fs.readFileSync(path.join(__dirname, 'glprobe.js'), 'utf8') });
  if (opt('rafstack', '0') === '1') await page.send('Page.addScriptToEvaluateOnNewDocument', { source: fs.readFileSync(path.join(__dirname, 'rafstack.js'), 'utf8') });
  await page.send('Page.navigate', { url });
  await page.emulate();
  log('navigated');
  await sleep(6000);
  const view = await page.eval('innerWidth + "x" + innerHeight + "@" + devicePixelRatio');
  const vh0 = +view.split('@')[0].split('x')[1];
  log('viewport', view);
  const gl = await page.eval(`(() => { const g = document.createElement('canvas').getContext('webgl2'); const e = g && g.getExtension('WEBGL_debug_renderer_info'); return e ? g.getParameter(e.UNMASKED_RENDERER_WEBGL) : 'n/a'; })()`);
  if (savePath) {
    const text = fs.readFileSync(savePath, 'utf8');
    await page.eval(`(async () => {
      const db = await new Promise((res, rej) => { const r = indexedDB.open('strategy_town', 1);
        r.onupgradeneeded = () => { if (!r.result.objectStoreNames.contains('saves')) r.result.createObjectStore('saves'); };
        r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
      const put = (k, v) => new Promise((res, rej) => { const t = db.transaction('saves', 'readwrite'); t.objectStore('saves').put(v, k); t.oncomplete = res; t.onerror = () => rej(t.error); });
      const key = 'game_save_' + Date.now();
      await put(key, ${JSON.stringify(text)});
      await put('game_save_list', JSON.stringify([JSON.stringify({ key, name: 'Autosave', timestamp: new Date().toISOString(), round: ${JSON.parse(text).turn}, players: 3 })]));
      db.close();
      localStorage.setItem('flutter.setting_map_style', JSON.stringify('realistic'));
    })()`);
    await page.send('Page.reload');
    await page.emulate();
    log('save injected, reloaded');
    await sleep(7000);
    // The menu is centred vertically: Continue sits at y = 366 in a window 800 high.
    await click(238, Math.round(366 + (vh0 - 800) / 2)); // Continue
    log('continue clicked');
  }
  stats.length = 0;
  // Wait until the scene stands still: the counts stay the same for 8 readouts.
  const loadStart = Date.now();
  for (;;) {
    await sleep(1000);
    if (!stats.length && Date.now() - loadStart > 45000) throw new Error('the realistic map did not start (no scene-stats in 45 s): check the click on Continue and the map style');
    const last = stats.slice(-8);
    const still = last.length === 8 && last.every((s) => s.props === last[0].props && s.parts === last[0].parts && s.objects === last[0].objects);
    // Builds that report their frame limit (`pace`): also wait until nothing loads or bakes any more
    // (the map renders at the full rate while it does), so the phases measure the steady state.
    const tail = stats.slice(-5);
    const quiet = !tail.length || tail.every((s) => !s.pace) || (tail.length === 5 && tail.every((s) => s.pace !== 'full'));
    if ((still && quiet && Date.now() - loadStart > 20000) || Date.now() - loadStart > 200000) break;
  }
  const loadSecs = Math.round((Date.now() - loadStart) / 1000);
  log('scene settled after', loadSecs, 's;', stats.length, 'readouts');
  await click(779, 193); // Understood (tip card)
  await sleep(3000);
  if (zoomIn) { // positive: zoom in, negative: zoom out
    const [w0, h0] = view.split('@')[0].split('x').map(Number);
    for (let i = 0; i < Math.abs(zoomIn); i++) { await page.send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: Math.round(w0 / 2), y: Math.round(h0 / 2), deltaX: 0, deltaY: zoomIn > 0 ? -60 : 60 }); await sleep(60); }
    await sleep(8000); // the near models and the sharp ground load
  }
  // A picture of what was measured; it never blocks a run.
  if (shot) await Promise.race([
    page.send('Page.captureScreenshot', { format: 'jpeg', quality: 80 }).then((r) => fs.writeFileSync(path.join(out, `${label}.jpg`), Buffer.from(r.data, 'base64'))),
    sleep(20000).then(() => log('screenshot skipped (no answer in 20 s)')),
  ]).catch((e) => log('screenshot failed:', e.message));

  log('screenshot taken');
  const [vw, vh] = view.split('@')[0].split('x').map(Number);
  const cx = Math.round(vw / 2), cy = Math.round(vh / 2);
  async function drive(phase, ms) {
    const end = Date.now() + ms;
    if (phase === 'idle') { await sleep(ms); return; }
    if (phase === 'pan') { // a circle with the pointer held down: the camera follows a loop
      const r = 160, period = 5000, start = Date.now();
      await mouse('mouseMoved', cx + r, cy, { buttons: 0 });
      await mouse('mousePressed', cx + r, cy);
      while (Date.now() < end) {
        const a = ((Date.now() - start) / period) * 2 * Math.PI;
        await mouse('mouseMoved', Math.round(cx + r * Math.cos(a)), Math.round(cy + r * Math.sin(a)));
        await sleep(16);
      }
      await mouse('mouseReleased', cx + r, cy);
      return;
    }
    if (phase === 'travel') { // straight swipes: the camera keeps moving into new ground
      while (Date.now() < end) {
        await mouse('mouseMoved', cx + 300, cy, { buttons: 0 });
        await mouse('mousePressed', cx + 300, cy);
        for (let i = 1; i <= 40 && Date.now() < end; i++) { await mouse('mouseMoved', cx + 300 - i * 15, cy + i * 3); await sleep(16); }
        await mouse('mouseReleased', cx - 300, cy + 120);
        await sleep(700);
      }
      return;
    }
    if (phase === 'zoom') { // wheel in and out, a few seconds each way
      let dir = -1;
      while (Date.now() < end) {
        for (let i = 0; i < 30 && Date.now() < end; i++) { await page.send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: cx, y: cy, deltaX: 0, deltaY: dir * 60 }); await sleep(60); }
        dir = -dir;
      }
      return;
    }
    throw new Error('unknown phase ' + phase);
  }

  const results = [];
  for (const phase of phases) {
    const file = path.join(out, `${label}-${phase}`);
    const from = Date.now();
    const mark = stats.length;
    if (mode === 'trace') {
      await browser.send('Tracing.start', { traceConfig: { recordMode: 'recordContinuously', includedCategories: TRACE_CATEGORIES }, transferMode: 'ReturnAsStream' });
    } else if (mode === 'profile') {
      await page.send('Profiler.enable');
      await page.send('Profiler.setSamplingInterval', { interval: 500 });
      await page.send('Profiler.start');
    }
    if (probe) await page.eval('window.__glProbe.reset()');
    // --raf 1: the time between two animation frames of the page (what the player feels), per phase.
    if (opt('raf', '0') === '1') await page.eval('(() => { window.__raf = []; let last = performance.now(); const f = (t) => { window.__raf.push(t - last); last = t; if (window.__rafOn) requestAnimationFrame(f); }; window.__rafOn = true; requestAnimationFrame(f); })()');
    if (opt('rafstack', '0') === '1') await page.eval('(() => { window.__rafStacks.clear(); window.__rafStackOn = true; })()');
    await drive(phase, secs * 1000);
    if (opt('rafstack', '0') === '1') fs.writeFileSync(file + '.rafstack.json', await page.eval('(() => { window.__rafStackOn = false; return JSON.stringify([...window.__rafStacks].map(([stack, count]) => ({ stack, count }))); })()'));
    let raf = null;
    if (opt('raf', '0') === '1') {
      const a = JSON.parse(await page.eval('(() => { window.__rafOn = false; return JSON.stringify(window.__raf); })()')).slice(5).sort((x, y) => x - y);
      const q = (p) => (a.length ? +a[Math.min(a.length - 1, Math.floor(a.length * p))].toFixed(1) : 0);
      raf = { frames: a.length, p50: q(0.5), p90: q(0.9), p99: q(0.99), max: q(1), over100: a.filter((x) => x > 100).length };
    }
    if (probe) fs.writeFileSync(file + '.glprobe.json', await page.eval('JSON.stringify(window.__glProbe.dump())'));
    if (probe) { const mem = await page.eval('JSON.stringify(window.__glProbe.memory())'); fs.writeFileSync(file + '.memory.json', mem); log('graphics memory ' + mem);
      if (opt('gc', '0') === '1') {
        await page.send('HeapProfiler.enable'); await page.send('HeapProfiler.collectGarbage'); await new Promise((r) => setTimeout(r, 1500));
        await page.send('HeapProfiler.collectGarbage'); await new Promise((r) => setTimeout(r, 1500));
        const after = await page.eval('JSON.stringify(window.__glProbe.memory())'); fs.writeFileSync(file + '.memory-after-gc.json', after);
        fs.writeFileSync(file + '.textures-after-gc.json', await page.eval('JSON.stringify(window.__glProbe.textureGroups())')); log('after forced GC ' + after);
      } fs.writeFileSync(file + '.textures.json', await page.eval('JSON.stringify(window.__glProbe.textureGroups())')); }
    if (mode === 'trace') {
      const done = new Promise((res) => browser.on((m) => { if (m.method === 'Tracing.tracingComplete') res(m.params); }));
      await browser.send('Tracing.end');
      const { stream } = await done;
      log('trace complete, reading the stream');
      const fd = fs.openSync(file + '.trace.json', 'w');
      let bytes = 0;
      for (;;) {
        const r = await browser.send('IO.read', { handle: stream, size: 1 << 20 });
        const buf = r.base64Encoded ? Buffer.from(r.data, 'base64') : Buffer.from(r.data);
        fs.writeSync(fd, buf);
        bytes += buf.length;
        if (r.eof) break;
      }
      fs.closeSync(fd);
      log(`trace written: ${(bytes / 1e6).toFixed(1)} MB`);
      await browser.send('IO.close', { handle: stream });
    } else if (mode === 'profile') {
      const { profile } = await page.send('Profiler.stop');
      fs.writeFileSync(file + '.cpuprofile', JSON.stringify(profile));
    }
    const s = stats.slice(mark).filter((x) => x.t >= from);
    const fps = s.map((x) => x.fps).sort((a, b) => a - b);
    const med = (a) => (a.length ? a[Math.floor(a.length / 2)] : 0);
    const last = s[s.length - 1] || {};
    results.push({
      label, phase, mode, query, gl, view, loadSecs, secs,
      readouts: s.length, fpsMean: +(fps.reduce((a, b) => a + b, 0) / (fps.length || 1)).toFixed(1), fpsMedian: med(fps), fpsMin: fps[0] || 0,
      msMedian: med(s.map((x) => x.ms).sort((a, b) => a - b)),
      raf,
      props: last.props, far: last.far, objects: last.objects, parts: last.parts, walls: last.walls, chunks: last.chunks, textured: last.textured, detail: last.detail, cached: last.cached, ratio: last.ratio, pace: last.pace, anim: last.anim,
    });
    console.log(JSON.stringify(results[results.length - 1]));
    await sleep(1500);
  }
  fs.appendFileSync(path.join(out, 'results.jsonl'), results.map((r) => JSON.stringify(r)).join('\n') + '\n');
  await chrome.close();
  process.exit(0);
})().catch((e) => { console.error(e); process.exit(1); });
