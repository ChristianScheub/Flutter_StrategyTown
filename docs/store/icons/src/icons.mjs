// Writes the three icon drafts as SVG sources and renders every PNG of docs/store/icons.
// Run: node docs/store/icons/src/icons.mjs   (needs the pre-installed Playwright + Chromium)
// Draft A uses src/tile-render.png (render_tile.py).
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const { chromium } = createRequire(import.meta.url)('playwright');
const src = dirname(fileURLToPath(import.meta.url));
const out = join(src, '..');
const tile = 'data:image/png;base64,' + readFileSync(join(src, 'tile-render.png')).toString('base64');

const rect = (x, y, w, h, fill, r = 0, extra = '') =>
  `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${fill}" ${extra}/>`;
const path = (d, fill, extra = '') => `<path d="${d}" fill="${fill}" ${extra}/>`;

// ---- A: one map tile with the game's own city, rendered from its 3D models.
const A = {
  id: 'a-tile',
  bg: rect(0, 0, 1024, 1024, '#3d6b7d'),
  fg: `<ellipse cx="512" cy="868" rx="330" ry="54" fill="#24485a" opacity="0.55" filter="url(#soft)"/>
       <image href="${tile}" x="22" y="20" width="980" height="980"/>`,
  defs: '<filter id="soft" x="-30%" y="-100%" width="160%" height="300%"><feGaussianBlur stdDeviation="22"/></filter>',
};

// ---- B: the map from above, one field is your town.
const cell = (cx, cy, fill, edge) =>
  rect(512 + cx * 286 - 133, 512 + cy * 286 - 133 + 16, 266, 266, edge, 34) +
  rect(512 + cx * 286 - 133, 512 + cy * 286 - 133, 266, 266, fill, 34);
const tree = (x, y, r) => `<circle cx="${x}" cy="${y + 10}" r="${r}" fill="#35603f"/><circle cx="${x}" cy="${y}" r="${r}" fill="#47784a"/>`;
const wheat = (x, y) => [0, 1, 2, 3].map(i => rect(x, y + i * 44, 170, 16, '#b98f3f', 8)).join('');
const waves = (x, y) => [[0, 0], [58, 74], [8, 148]].map(([dx, dy]) =>
  path(`M${x + dx} ${y + dy} q28 -22 56 0 t56 0`, 'none', 'stroke="#a9d0dd" stroke-width="15" stroke-linecap="round"')).join('');
const house = (x, y, s) => `<g transform="translate(${x} ${y}) scale(${s})">
  ${rect(-92, -6, 184, 108, '#f7ecd6')}
  ${path('M-122 8 L0 -104 L122 8 Z', '#b9503c')}
  ${path('M0 -104 L122 8 L92 8 L0 -76 Z', '#a2432f')}
  ${path('M-28 102 V52 a28 28 0 0 1 56 0 V102 Z', '#6d4330')}
</g>`;
const B = {
  id: 'b-map',
  bg: rect(0, 0, 1024, 1024, '#24413a'),
  fg: cell(-1, -1, '#79a35a', '#56783f') + tree(182, 205, 46) + tree(262, 250, 36) +
      cell(0, -1, '#8db466', '#668747') +
      path('M400 318 L478 186 L522 256 L552 214 L624 318 Z', '#8a8f8c') +
      path('M478 186 L450 234 L474 224 L490 240 L504 228 Z M552 214 L534 242 L552 236 L568 242 Z', '#f4f1e8') +
      cell(1, -1, '#4f86a3', '#38647c') + waves(741, 157) +
      cell(-1, 0, '#d5ad58', '#a78236') + wheat(141, 439) +
      cell(1, 0, '#4f86a3', '#38647c') + waves(741, 443) +
      cell(-1, 1, '#8db466', '#668747') + tree(252, 776, 42) +
      cell(0, 1, '#4f86a3', '#38647c') + waves(455, 729) +
      cell(1, 1, '#79a35a', '#56783f') + tree(790, 812, 40) + tree(836, 750, 32) +
      // your town: the field in the middle, lifted and framed in the player's gold
      rect(356, 372, 312, 312, '#173029', 46, 'opacity="0.45"') +
      rect(356, 356, 312, 312, '#f0b43a', 46) +
      rect(380, 380, 264, 264, '#8db466', 28) +
      house(512, 514, 1.0),
  defs: '',
};

// ---- C: three ages side by side, the research path in one picture.
const C = {
  id: 'c-ages',
  bg: rect(0, 0, 1024, 1024, '#27394d'),
  fg: `<circle cx="512" cy="470" r="280" fill="#d9925b"/>` +
      // the first house
      rect(208, 578, 184, 170, '#e9c47a') +
      path('M178 596 L300 460 L422 596 Z', '#a9493a') + path('M300 460 L422 596 H382 L300 505 Z', '#8f3b2e') +
      path('M266 748 v-66 a34 34 0 0 1 68 0 v66 Z', '#5d3a2b') +
      // a keep of stone
      path('M420 362 h50 v38 h34 v-38 h50 v38 h34 v-38 h50 V748 H420 Z', '#f4e9cf') +
      rect(590, 400, 48, 348, '#dccfb2') +
      path('M495 502 a34 34 0 0 1 68 0 v62 h-68 Z', '#27394d') +
      // today
      rect(741, 206, 10, 80, '#86b3ae', 5) +
      path('M666 310 L706 270 H790 L826 310 V748 H666 Z', '#86b3ae') + path('M768 270 H790 L826 310 V748 H768 Z', '#6a9a96') +
      [350, 422, 494, 566, 638].map(y => rect(694, y, 104, 26, '#27394d', 6)).join('') +
      // ground
      path('M0 742 Q256 710 512 742 T1024 742 V1024 H0 Z', '#5f8a55') +
      path('M0 818 Q300 778 640 824 T1024 810 V1024 H0 Z', '#47724a'),
  defs: '',
};

const svg = (i, { bg = true, fg = true } = {}) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>${i.defs}</defs>${bg ? i.bg : ''}${fg ? i.fg : ''}</svg>`;

// Android adaptive icon: 108 dp canvas, 72 dp visible after the mask, 66 dp safe circle.
// The foreground is the motif scaled into the safe circle; the background is the flat colour or the full art.
const scale = { 'a-tile': 0.66, 'b-map': 0.70, 'c-ages': 0.70 };
const adaptive = (i, layer) => {
  const s = scale[i.id];
  const g = (x) => `<g transform="translate(512 512) scale(${s}) translate(-512 -512)">${x}</g>`;
  if (i.id === 'c-ages') { // the ground runs to the edges, so it belongs to the background
    const cut = i.fg.indexOf('<path d="M0 742');
    return layer === 'bg' ? i.bg + g(i.fg.slice(cut)) + rect(0, 870, 1024, 154, '#47724a') : g(i.fg.slice(0, cut));
  }
  return layer === 'bg' ? i.bg : g(i.fg);
};
const layer = (i, l) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>${i.defs}</defs>${adaptive(i, l)}</svg>`;

const browser = await chromium.launch();
const page = await browser.newPage();
async function shot(html, w, h, file, transparent = false) {
  await page.setViewportSize({ width: w, height: h });
  await page.setContent(`<html><body style="margin:0;background:transparent">${html}</body></html>`);
  await page.screenshot({ path: join(out, file), omitBackground: transparent });
}
const uri = (s) => 'data:image/svg+xml;base64,' + Buffer.from(s).toString('base64');
const img = (s, size, style = '') => `<img src="${uri(s)}" width="${size}" height="${size}" style="display:block;${style}">`;
// What a launcher shows: the two adaptive layers, cropped to the inner 72 of 108 dp.
const launcher = (i, size, radius) => {
  const full = size * 108 / 72, off = -(full - size) / 2;
  const l = (w) => `<img src="${uri(layer(i, w))}" width="${full}" height="${full}" style="position:absolute;left:${off}px;top:${off}px">`;
  return `<div style="position:relative;width:${size}px;height:${size}px;overflow:hidden;border-radius:${radius}">${l('bg')}${l('fg')}</div>`;
};
const label = (t) => `<div style="font:15px Roboto,sans-serif;color:#555;margin-top:8px;text-align:center">${t}</div>`;
const col = (x, t) => `<div style="display:flex;flex-direction:column;align-items:center">${x}${label(t)}</div>`;
const sheet = (x) => `<div style="background:#f2f2f0;padding:28px;display:flex;gap:28px;align-items:flex-end;width:max-content">${x}</div>`;

const icons = [A, B, C];
for (const i of icons) {
  writeFileSync(join(src, `icon-${i.id}.svg`), svg(i));
  await shot(img(svg(i), 1024), 1024, 1024, `${i.id}-1024.png`);            // App Store: square, no alpha
  await shot(img(svg(i), 512), 512, 512, `${i.id}-512.png`);                // Google Play
  await shot(img(layer(i, 'bg'), 1024), 1024, 1024, `${i.id}-android-background.png`);
  await shot(img(layer(i, 'fg'), 1024), 1024, 1024, `${i.id}-android-foreground.png`, true);
  await shot(sheet(
    col(img(svg(i), 420), 'full square') +
    col(img(svg(i), 180, 'border-radius:22.4%'), 'iOS rounded') +
    col(launcher(i, 180, '50%'), 'Android circle') +
    col(launcher(i, 180, '30%'), 'Android squircle') +
    col(img(svg(i), 48, 'border-radius:22.4%'), '48 px') +
    col(launcher(i, 48, '50%'), '48 px circle')), 1350, 510, `${i.id}-preview.png`);
}
const row = (size, f) => icons.map((i, n) => col(f(i, size), 'ABC'[n])).join('');
await shot(`<div style="background:#f2f2f0;width:1000px">` +
  sheet(row(280, (i, s) => img(svg(i), s, 'border-radius:22.4%'))) +
  sheet(row(280, (i, s) => launcher(i, s, '50%'))) +
  sheet(row(48, (i, s) => img(svg(i), s, 'border-radius:22.4%'))) +
  `<div style="background:#1b1f24;padding:28px;display:flex;gap:40px">${icons.map(i => launcher(i, 48, '50%')).join('')}</div></div>`,
  1000, 880, 'compare.png');
await browser.close();
