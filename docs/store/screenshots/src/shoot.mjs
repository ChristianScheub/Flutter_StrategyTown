// Takes the raw game pictures from the web build in every store size.
// Run through capture.sh (it builds, exports the save and serves the build); alone:
//   node shoot.mjs <url> <save.json> <out dir> [lang] [device ...]
import { createRequire } from 'node:module';
import { mkdirSync, readFileSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');

const [url, saveFile, out, lang = 'en', ...only] = process.argv.slice(2);
const save = JSON.parse(readFileSync(saveFile, 'utf8'));
// width, height in logical pixels and the pixel ratio: the product is the store's size.
const devices = {
  iphone69: [440, 956, 3],   // 1320 x 2868
  ipad13: [1032, 1376, 2],   // 2064 x 2752
  phone: [360, 640, 3],      // 1080 x 1920
  tablet: [800, 1280, 2],    // 1600 x 2560
};

const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
let page;
const wait = (s) => page.waitForTimeout(s * 1000);
const button = (name) => page.getByRole('button', { name }).first();
const press = async (name, s = 2) => { await button(name).tap({ force: true }); await wait(s); };
const maybe = async (name, s = 1) => { if (await button(name).count()) await press(name, s); };

// The tips of the first game would cover the map.
async function clearTips() {
  for (let i = 0; i < 4; i++) await maybe(/^Understood/);
  await maybe(/^(Close|Dismiss)/);
}

const scenes = {
  '1-empire': async () => { await press(/^Continue/, 25); await clearTips(); await maybe(/^Close/); await wait(3); },
  '2-europe': async () => {
    await press(/^Scenario Game/); await press(/Europe, Middle Ages/, 4); await press(/^Start game/, 30);
    await clearTips();
    for (let i = 0; i < 2; i++) await maybe(/^Zoom out/);
    await maybe(/^Close/); await wait(4);
  },
  '3-research': async () => { await scenes['1-empire'](); await press(/^Research/, 5); },
  '4-diplomacy': async () => { await scenes['1-empire'](); await press(/^Diplomacy/, 5); },
  '5-empire-window': async () => { await scenes['1-empire'](); await press(/Empire/, 5); },
  '6-campaign': async () => { await press(/^Campaign/, 3); },
};

for (const [device, [width, height, dpr]] of Object.entries(devices)) {
  if (only.length && !only.includes(device)) continue;
  mkdirSync(`${out}/${device}`, { recursive: true });
  for (const [name, run] of Object.entries(scenes)) {
    const context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: dpr, hasTouch: true, isMobile: true, locale: lang });
    await context.addInitScript((s) => { for (const [k, v] of Object.entries(s)) localStorage.setItem(k, v); }, save);
    page = await context.newPage();
    try {
      await page.goto(url);
      await wait(10);
      await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
      await wait(2);
      await run();
      await page.screenshot({ path: `${out}/${device}/${name}.png` });
      console.log('ok', device, name);
    } catch (e) {
      console.log('FAILED', device, name, e.message.split('\n')[0]);
      process.exitCode = 1;
    }
    await context.close();
  }
}
await browser.close();
