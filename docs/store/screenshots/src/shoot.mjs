// Takes the raw game pictures from the web build in every store size.
// Run through capture.sh (it builds, exports the save and serves the build); alone:
//   [SCENES=1-realm,..] node shoot.mjs <url> <dir with realm_<lang>.json and front_<lang>.json> <out dir> [lang] [device ...]
import { createRequire } from 'node:module';
import { mkdirSync, readFileSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');

const [url, saveDir, out, lang = 'en', ...only] = process.argv.slice(2);
const saves = Object.fromEntries(['realm', 'front', 'europe', 'campaign', 'waterloo'].map((n) => [n, JSON.parse(readFileSync(`${saveDir}/${n}_${lang}.json`, 'utf8'))]));
// The buttons are found by their words, taken from the app's own translations.
const words = JSON.parse(readFileSync(new URL('../../../../flutter_app/assets/i18n/translations.json', import.meta.url), 'utf8'))[lang];
const t = (key) => key.split(/[:.]/).reduce((o, k) => o[k], words);
const starts = (key) => new RegExp('^' + t(key).replace(/[.*+?^${}()|[\]\\]/g, '\\$&'));
// width, height in logical pixels and the pixel ratio: the product is the store's size.
const devices = {
  iphone69: [440, 956, 3],   // 1320 x 2868
  ipad13: [645, 860, 3.2],   // 2064 x 2752
  phone: [432, 768, 2.5],    // 1080 x 1920
  tablet: [640, 1024, 2.5],  // 1600 x 2560
};

const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
let page;
const wait = (s) => page.waitForTimeout(s * 1000);
const button = (name) => page.getByRole('button', { name }).first();
const press = async (name, s = 2) => { await button(name).tap({ force: true }); await wait(s); };
const maybe = async (name, s = 1) => { if (await button(name).count()) await press(name, s); };

// The tips of the first game would cover the map.
async function clearTips() {
  for (let i = 0; i < 4; i++) await maybe(starts('eraHelp:understood'));
  await wait(2);
  await maybe(starts('common:close'));
}
const resume = async () => { await press(starts('start:continue'), 28); await clearTips(); await wait(3); };
const realistic = { 'flutter.setting_map_style': JSON.stringify('realistic'), 'flutter.setting_map_quality': JSON.stringify('high') };

// name: [the save it starts from, what it does, settings]. The first three carry the store page: two of them use the
// realistic map (in the game marked beta); the attack uses the classic one, where the figures read better. Menus follow.
const scenes = {
  '1-realm': ['realm', async () => { await resume(); await wait(60); }, realistic],
  '2-attack': ['front', async () => {
    await resume();
    const { width, height } = page.viewportSize();
    await page.touchscreen.tap(width / 2, height / 2 - 12); // the unit the camera looks at
    await wait(3);
    await press(lang === 'de' ? /Ziele?/ : /targets?/, 4);
    await maybe(starts('common:close'));
  }],
  '3-europe': ['europe', async () => { await resume(); await wait(60); }, realistic],
  '4-diplomacy': ['realm', async () => { await resume(); await press(starts('hudNav:diplomacy'), 5); }],
  '5-editor': ['realm', async () => { await press(starts('start:newFreeGame'), 3); await press(t('editor:worldMine'), 3); await press(t('editor:newMap'), 4); }],
  // The card of a chapter with its commander.
  '6-campaign': ['campaign', async () => { await press(starts('start:campaign'), 6); }],
  // The last battle of that chapter in its fourth round, the armies face to face, on the classic map where the figures read better.
  '7-battle': ['waterloo', async () => {
    await resume();
    // On a tablet the goals are open from the start: a tap on their head folds them away.
    await maybe(/^(Akt|Act) 1:/, 2);
    // The name signs would lie over the figures: switched off in the window of the flag button.
    await press(starts('territoryLayer:bordersAndLegend'), 3);
    await page.getByText(t('territoryLayer:showNames')).first().tap({ force: true });
    await wait(2);
    await press(starts('common:close'), 2);
    await wait(5);
  }],
};

for (const [device, size] of Object.entries(devices)) {
  if (only.length && !only.includes(device)) continue;
  mkdirSync(`${out}/${device}`, { recursive: true });
  for (const [name, [save, run, settings]] of Object.entries(scenes)) {
    if (process.env.SCENES && !process.env.SCENES.split(',').includes(name)) continue;
    // The attack window is tall: on the small phone size its buttons would be cut off.
    const [width, height, dpr] = device === 'phone' && name === '2-attack' ? [540, 960, 2] : size;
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
