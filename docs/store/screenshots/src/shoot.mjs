// Takes the raw game pictures from the web build in every store size.
// Run through capture.sh (it builds, exports the save and serves the build); alone:
//   [SCENES=1-realm,..] node shoot.mjs <url> <dir with realm.json and front.json> <out dir> [lang] [device ...]
import { createRequire } from 'node:module';
import { mkdirSync, readFileSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');

const [url, saveDir, out, lang = 'en', ...only] = process.argv.slice(2);
const saves = Object.fromEntries(['realm', 'front'].map((n) => [n, JSON.parse(readFileSync(`${saveDir}/${n}.json`, 'utf8'))]));
// width, height in logical pixels and the pixel ratio: the product is the store's size.
const devices = {
  iphone69: [440, 956, 3],   // 1320 x 2868
  ipad13: [1032, 1376, 2],   // 2064 x 2752
  phone: [432, 768, 2.5],    // 1080 x 1920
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
  await wait(2);
  await maybe(/^(Close|Dismiss)/);
}
const resume = async () => { await press(/^Continue/, 28); await clearTips(); await wait(3); };
const realistic = { 'flutter.setting_map_style': JSON.stringify('realistic'), 'flutter.setting_map_quality': JSON.stringify('high') };

// name: [the save it starts from, what it does, settings]. The first three carry the store page; three use the
// realistic map (in the game marked beta), the others the classic one, where details read better.
const scenes = {
  '1-realm': ['realm', async () => { await resume(); await wait(60); }, realistic],
  '2-attack': ['front', async () => {
    await resume();
    const { width, height } = page.viewportSize();
    await page.touchscreen.tap(width / 2, height / 2 - 12); // the unit the camera looks at
    await wait(3);
    await press(/targets?/, 4);
    await maybe(/^(Close|Dismiss)$/);
  }],
  '3-front': ['front', async () => { await resume(); await wait(60); }, realistic],
  '4-research': ['realm', async () => { await resume(); await press(/^Research/, 5); }],
  '5-diplomacy': ['realm', async () => { await resume(); await press(/^Diplomacy/, 5); }],
  '6-europe': ['realm', async () => {
    await press(/^Scenario Game/); await press(/Europe, Middle Ages/, 4); await press(/^Start game/, 30);
    await clearTips();
    for (let i = 0; i < 2; i++) await maybe(/^Zoom out/);
    await maybe(/^Close/); await wait(60);
  }, realistic],
  '7-editor': ['realm', async () => { await press(/^New free game/, 3); await press('My map', 3); await press('New map', 4); }],
  '8-campaign': ['realm', async () => { await press(/^Campaign/, 3); }],
};

for (const [device, [width, height, dpr]] of Object.entries(devices)) {
  if (only.length && !only.includes(device)) continue;
  mkdirSync(`${out}/${device}`, { recursive: true });
  for (const [name, [save, run, settings]] of Object.entries(scenes)) {
    if (process.env.SCENES && !process.env.SCENES.split(',').includes(name)) continue;
    const context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: dpr, hasTouch: true, isMobile: true, locale: lang });
    await context.addInitScript((s) => { for (const [k, v] of Object.entries(s)) localStorage.setItem(k, v); }, { ...saves[save], ...settings });
    page = await context.newPage();
    // Under software rendering a frame of the realistic map takes seconds: give taps and pictures time.
    page.setDefaultTimeout(400000);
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
