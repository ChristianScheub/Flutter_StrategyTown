// Writes the icon drafts as SVG sources and renders every PNG of docs/store/icons.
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

// ---- A: one map tile with a keep, two houses and the player's pennant, from the game's model kit; two grounds.
const tileIcon = (id, ground, shadow) => ({
  id, ground,
  bg: rect(0, 0, 1024, 1024, ground),
  fg: `<ellipse cx="512" cy="884" rx="340" ry="44" fill="${shadow}" opacity="0.3" filter="url(#soft)"/>
       <image href="${tile}" x="102" y="100" width="820" height="820"/>`,
  defs: '<filter id="soft" x="-30%" y="-100%" width="160%" height="300%"><feGaussianBlur stdDeviation="22"/></filter>',
});
const A1 = tileIcon('a1-night', '#101826', '#000000');
const A2 = tileIcon('a2-water', '#2f6f9e', '#173f5c');

// ---- B: your town, one big house on the map seen from above (2 x 2 fields).
const field = (x, y, fill, edge) => rect(x, y + 18, 400, 400, edge, 56) + rect(x, y, 400, 400, fill, 56);
const B = {
  id: 'b-map',
  bg: rect(0, 0, 1024, 1024, '#101826'),
  fg: field(96, 88, '#6fa34c', '#527a37') + field(528, 88, '#2f6f9e', '#22536f') +
      field(96, 520, '#d5ad58', '#a78236') + field(528, 520, '#6fa34c', '#527a37') +
      `<g transform="translate(512 500)">
        ${rect(-190, -20, 380, 270, '#f7ecd6', 12)}
        ${path('M-250 6 L0 -238 L250 6 Z', '#c4503a', 'stroke="#101826" stroke-width="22" stroke-linejoin="round"')}
        ${path('M0 -225 L235 4 H170 L0 -162 Z', '#a2402f')}
        ${path('M-58 250 V120 a58 58 0 0 1 116 0 V250 Z', '#6d4330')}
      </g>`,
  defs: '',
};

const svg = (i, { bg = true, fg = true } = {}) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>${i.defs}</defs>${bg ? i.bg : ''}${fg ? i.fg : ''}</svg>`;

// Android adaptive icon: 108 dp canvas, 72 dp visible after the mask, 66 dp safe circle.
const scale = { 'a1-night': 0.70, 'a2-water': 0.70, 'b-map': 0.70 };
const layer = (i, l) => {
  const s = scale[i.id];
  const x = l === 'bg' ? i.bg : `<g transform="translate(512 512) scale(${s}) translate(-512 -512)">${i.fg}</g>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>${i.defs}</defs>${x}</svg>`;
};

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

const icons = [A1, A2, B];
// 96 and 48 px, square and round masked, on a light and a dark ground: what a launcher and a store list show.
const sizes = (i) => [['#f4f4f2', '#444'], ['#1c1f24', '#bbb']].map(([ground, ink]) =>
  `<div style="background:${ground};color:${ink};padding:24px 28px;display:flex;gap:26px;align-items:center;font:14px Roboto,sans-serif">` +
  [96, 48].map(n => img(svg(i), n, 'border-radius:22.4%') + launcher(i, n, '50%') + `<span>${n} px</span>`).join('') + '</div>').join('');
for (const i of icons) {
  writeFileSync(join(src, `icon-${i.id}.svg`), svg(i).replace(tile, 'tile-render.png'));
  await shot(img(svg(i), 1024), 1024, 1024, `${i.id}-1024.png`);            // App Store: square, no alpha
  await shot(img(svg(i), 512), 512, 512, `${i.id}-512.png`);                // Google Play
  await shot(img(layer(i, 'bg'), 1024), 1024, 1024, `${i.id}-android-background.png`);
  await shot(img(layer(i, 'fg'), 1024), 1024, 1024, `${i.id}-android-foreground.png`, true);
  await shot(sheet(col(img(svg(i), 420), '1024, full square') + col(img(svg(i), 240, 'border-radius:22.4%'), 'iOS rounded') +
    col(launcher(i, 240, '50%'), 'Android circle') + col(launcher(i, 240, '30%'), 'Android squircle')) +
    `<div style="width:1330px">${sizes(i)}</div>`, 1330, 784, `${i.id}-preview.png`);
}
const names = ['A1', 'A2', 'B'];
const row = (size, f) => icons.map((i, n) => col(f(i, size), names[n])).join('');
await shot(`<div style="background:#f2f2f0;width:1000px">` +
  sheet(row(280, (i, s) => img(svg(i), s, 'border-radius:22.4%'))) +
  sheet(row(280, (i, s) => launcher(i, s, '50%'))) +
  [['#f4f4f2'], ['#1c1f24']].map(([g]) => `<div style="background:${g};padding:24px 28px;display:flex;gap:40px">` +
    [96, 48].map(n => icons.map(i => img(svg(i), n, 'border-radius:22.4%')).join('')).join('<div style="width:40px"></div>') + '</div>').join('') +
  `</div>`, 1000, 1050, 'compare.png');
await browser.close();
