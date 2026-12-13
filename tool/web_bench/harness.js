// Shared helpers for the browser benchmarks.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const SAVE = process.env.PERF_SAVE || '/tmp/claude-0/s/125029885145/scratchpad/perf/big_human.json';

async function launch({ width = 1280, height = 800, dpr = 1 } = {}) {
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--js-flags=--max-old-space-size=4096'] });
  const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: dpr });
  const page = await ctx.newPage();
  page.on('pageerror', e => console.log('pageerror', e.message.slice(0, 200)));
  return { browser, ctx, page };
}

async function injectSave(page, url) {
  await page.goto(url);
  await page.waitForTimeout(2500);
  const json = fs.readFileSync(SAVE, 'utf8');
  await page.evaluate(async (text) => {
    await new Promise((resolve, reject) => {
      const req = indexedDB.open('strategy_town', 1);
      req.onupgradeneeded = () => { if (!req.result.objectStoreNames.contains('saves')) req.result.createObjectStore('saves'); };
      req.onsuccess = () => {
        const db = req.result;
        const tx = db.transaction('saves', 'readwrite');
        const st = tx.objectStore('saves');
        st.put(text, 'game_save_1');
        st.put(JSON.stringify([JSON.stringify({ key: 'game_save_1', name: 'Autosave', timestamp: new Date().toISOString(), round: 125, players: 4 })]), 'game_save_list');
        tx.oncomplete = () => { db.close(); resolve(); };
        tx.onerror = () => reject(tx.error);
      };
      req.onerror = () => reject(req.error);
    });
  }, json);
}

module.exports = { launch, injectSave, SAVE };
