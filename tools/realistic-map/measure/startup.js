#!/usr/bin/env node
// Measures how long the realistic map takes to appear after "Continue" (real, headed Chrome).
//
//   node startup.js --save late.json [--url http://localhost:8765/] [--query "x=1"] [--secs 20]
//        [--out dir] [--label name] [--at 0.5,1,2,3,5,8,12]
//
// A fresh profile (cold caches) loads the page, the save is written into IndexedDB, the page is reloaded and
// Continue is clicked. From the click on, the time of every console line `scene-stats ready <layer> after N ms`
// and of every readout line is written down, and a picture is taken at each time in --at (seconds after the click).
// The pictures show what a player sees at that moment: out/<label>-start-<seconds>.jpg.
// --menu N: seconds the menu is shown before Continue is clicked (default 7; 1 is the cold case with no time for a warm-up).
// With --warm 1 the page is reloaded once more before the click, so the browser's HTTP and shader caches are warm
// (what a returning player has).
const fs = require('fs');
const path = require('path');
const { launch, sleep } = require('./cdp');
const log = (...a) => console.error(new Date().toISOString().slice(11, 19), ...a);

const argv = process.argv.slice(2);
const opt = (name, fallback) => { const i = argv.indexOf('--' + name); return i >= 0 && i + 1 < argv.length ? argv[i + 1] : fallback; };
const width = +opt('width', 1280), height = +opt('height', 700), dpr = +opt('dpr', 0);
const base = opt('url', 'http://localhost:8765/');
const query = opt('query', '');
const secs = +opt('secs', 20);
const out = opt('out', '.');
const label = opt('label', 'start');
const savePath = opt('save', '');
const at = opt('at', '0.5,1,2,3,5,8,12').split(',').map(Number);
const warm = opt('warm', '0') === '1';
const menuSecs = +opt('menu', 7); // seconds on the start menu before Continue (the game may warm up meanwhile)
const profile = opt('profile', '0') === '1'; // a V8 CPU profile of the first --secs seconds: <label>-start.cpuprofile
const url = `${base}?fps=1${query ? '&' + query : ''}`;

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const chrome = await launch({ width, height, dpr, port: 9300 + Math.floor(Math.random() * 500) });
  const { browser, page } = chrome;
  let clickAt = 0;
  const events = [];
  const rel = () => (clickAt ? (Date.now() - clickAt) / 1000 : -1);
  browser.on((msg) => {
    if (msg.method === 'Runtime.consoleAPICalled' && msg.sessionId === page.sessionId) {
      const text = msg.params.args.map((a) => a.value ?? a.description ?? '').join(' ');
      if (/^scene-stats/.test(text)) events.push({ t: +rel().toFixed(2), text: text.replace(/\n/g, ' | ').slice(0, 220) });
      else if (/^startup /.test(text)) events.push({ t: +rel().toFixed(2), text });
    }
  });
  const mouse = (type, x, y, extra = {}) => page.send('Input.dispatchMouseEvent', { type, x, y, button: 'left', buttons: type === 'mouseReleased' ? 0 : 1, clickCount: 1, ...extra });
  const click = async (x, y) => { await mouse('mouseMoved', x, y, { buttons: 0 }); await mouse('mousePressed', x, y); await mouse('mouseReleased', x, y); };

  await page.send('Page.navigate', { url });
  await page.emulate();
  await sleep(6000);
  const view = await page.eval('innerWidth + "x" + innerHeight + "@" + devicePixelRatio');
  const vh0 = +view.split('@')[0].split('x')[1];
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
  await sleep(menuSecs * 1000);
  if (warm) { // a second visit: caches are filled, as for a returning player
    await page.send('Page.reload'); await page.emulate(); await sleep(7000);
  }
  log('menu is up, clicking Continue');
  if (profile) { await page.send('Profiler.enable'); await page.send('Profiler.setSamplingInterval', { interval: 2000 }); await page.send("Profiler.start"); }
  clickAt = Date.now();
  await click(238, Math.round(366 + (vh0 - 800) / 2)); // Continue
  const shots = [];
  for (const t of at) {
    const wait = clickAt + t * 1000 - Date.now();
    if (wait > 0) await sleep(wait);
    const r = await Promise.race([
      page.send('Page.captureScreenshot', { format: 'jpeg', quality: 70 }),
      sleep(15000).then(() => null),
    ]);
    const real = rel();
    if (r) { fs.writeFileSync(path.join(out, `${label}-start-${t}.jpg`), Buffer.from(r.data, 'base64')); shots.push({ asked: t, took: +real.toFixed(2) }); }
  }
  const rest = clickAt + secs * 1000 - Date.now();
  if (rest > 0) await sleep(rest);
  if (profile) { const r = await page.send('Profiler.stop'); fs.writeFileSync(path.join(out, `${label}-start.cpuprofile`), JSON.stringify(r.profile)); }
  const result = { label, query, warm, view, events, shots };
  fs.writeFileSync(path.join(out, `${label}-start.json`), JSON.stringify(result, null, 1));
  for (const e of events) console.log(e.t.toFixed(2).padStart(6), e.text);
  chrome.close && (await chrome.close());
  process.exit(0);
})().catch((e) => { console.error(e); process.exit(1); });
