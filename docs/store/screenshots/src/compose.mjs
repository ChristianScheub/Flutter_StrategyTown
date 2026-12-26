// Puts the caption over the raw pictures and draws the feature graphic. A picture of something only the full version
// has ("full": true in captions.json) says so in a second line.
// The name and the lines are in captions.json: after a new name only this script runs again.
//   node compose.mjs [raw dir]      (default: ../raw)
import { createRequire } from 'node:module';
import { mkdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');

const src = dirname(fileURLToPath(import.meta.url));
const out = join(src, '..');
const raw = process.argv[2] ?? join(out, 'raw');
const text = JSON.parse(readFileSync(join(src, 'captions.json'), 'utf8'));
const data = (f) => 'data:image/png;base64,' + readFileSync(f).toString('base64');
// SHOTS=6-campaign,7-battle: only these are drawn again, the others stay as they are.
const wanted = (name) => !process.env.SHOTS || process.env.SHOTS.split(',').includes(name);
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');

// raw folder, store folder, width, height
const sizes = [
  ['iphone69', 'apple/iphone-6.9', 1320, 2868],
  ['ipad13', 'apple/ipad-13', 2064, 2752],
  ['phone', 'play/phone', 1080, 1920],
  ['tablet', 'play/tablet', 1600, 2560],
];

const browser = await chromium.launch();
const page = await browser.newPage();
async function shot(width, height, body, file) {
  await page.setViewportSize({ width, height });
  await page.setContent(`<html><body style="margin:0;width:${width}px;height:${height}px;overflow:hidden;font-family:Roboto,sans-serif">${body}</body></html>`);
  await page.screenshot({ path: file, type: 'jpeg', quality: 90 });
}

for (const lang of ['de', 'en']) {
  for (const [device, dir, w, h] of sizes) {
    mkdirSync(join(out, dir, lang), { recursive: true });
    const band = Math.round(h * 0.13);
    const margin = Math.round(w * 0.045);
    // The game picture keeps its shape and fills what is below the caption.
    const ih = h - band - margin;
    const iw = Math.round(ih * w / h);
    for (const s of text.shots.filter((s) => wanted(s.file))) {
      await shot(w, h, `<div style="width:${w}px;height:${h}px;background:#131a27;position:relative">
        <div style="height:${band}px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:0 ${margin}px;
          line-height:1.2">
          <div style="color:#e6c47f;font-weight:700;font-size:${Math.round(Math.min(w * 0.062, band * 0.28))}px;text-wrap:balance">${esc(s[lang])}</div>
          ${s.full ? `<div style="color:#e8ecf3;font-size:${Math.round(Math.min(w * 0.038, band * 0.18))}px;margin-top:${Math.round(band * 0.03)}px">${esc(text.full[lang])}</div>` : ''}
        </div>
        <img src="${data(join(raw, lang, device, s.file + '.png'))}" style="position:absolute;left:${(w - iw) / 2}px;top:${band}px;width:${iw}px;height:${ih}px;border-radius:${Math.round(w * 0.028)}px;box-shadow:0 0 0 2px #3a4356">
      </div>`, join(out, dir, lang, s.file + '.jpg'));
      console.log(dir, lang, s.file);
    }
  }
  // Feature graphic 1024 x 500: a piece of the real map, the name and one line.
  if (wanted('feature')) await shot(1024, 500, `<div style="width:1024px;height:500px;position:relative;overflow:hidden;background:#131a27">
      <img src="${data(join(raw, lang, 'ipad13', '1-realm.png'))}" style="position:absolute;width:1360px;left:230px;top:-660px">
      <div style="position:absolute;inset:0;background:linear-gradient(90deg,#131a27 0%,#131a27 40%,rgba(19,26,39,0) 62%)"></div>
      <div style="position:absolute;left:56px;top:0;height:500px;width:420px;display:flex;flex-direction:column;justify-content:center">
        <div style="color:#e6c47f;font-weight:700;font-size:${text.name.length > 12 ? 50 : 60}px;letter-spacing:1px;white-space:nowrap">${esc(text.name)}</div>
        <div style="color:#e8ecf3;font-size:30px;line-height:1.3;margin-top:14px;text-wrap:balance">${esc(text.feature[lang])}</div>
      </div></div>`, join(out, 'play', `feature-graphic-${lang}.jpg`));
}
await browser.close();
