// Screenshot of the realistic map in the built web app (phone size).
// Usage: NODE_PATH=$(npm root -g) node shot.js <port-of-web-build> <out.png> [waitMs]
// Serve the build first: (cd <build dir> && python3 -m http.server <port>)
// Flow: main menu > New game > Start game > dismiss tip > More > Settings > Map > close.
const { chromium } = require('playwright');
const [, , port, out, waitArg] = process.argv;
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox'] });
  const p = await b.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 });
  p.on('pageerror', e => console.log('page error:', String(e).slice(0, 300)));
  p.on('console', m => { if (/error|exception/i.test(m.text())) console.log('console:', m.text().slice(0, 300)); });
  await p.goto(`http://localhost:${port}/`); await p.waitForTimeout(9000);
  await p.mouse.click(195, 660); await p.waitForTimeout(3000);   // New game
  await p.mouse.click(190, 805); await p.waitForTimeout(8000);   // Start game
  await p.mouse.click(190, 193); await p.waitForTimeout(1500);   // Understood (tip card)
  await p.mouse.click(352, 820); await p.waitForTimeout(2500);   // More
  await p.mouse.click(295, 600); await p.waitForTimeout(1500);   // Settings
  await p.mouse.click(190, 260); await p.waitForTimeout(1500);   // Map: switch to realistic
  await p.mouse.click(352, 820); await p.waitForTimeout(1500);   // close More
  await p.mouse.click(350, 40);  await p.waitForTimeout(+waitArg || 25000);
  await p.screenshot({ path: out });
  await b.close();
})();
