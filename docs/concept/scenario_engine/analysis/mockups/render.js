// Renders the three mockups to ../../images/*.png (2x). Run: NODE_PATH=$(npm root -g) node render.js
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ viewport: { width: 390, height: 800 }, deviceScaleFactor: 2 });
  const page = await ctx.newPage();
  for (const name of ['01-scenario-menu', '02-setup-free-game', '03-setup-scenario']) {
    await page.goto('file://' + path.join(__dirname, name + '.html'));
    await page.screenshot({ path: path.join(__dirname, '..', '..', 'images', name + '.png'), fullPage: true });
    console.log('rendered', name);
  }
  await browser.close();
})();
