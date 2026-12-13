// Aufruf: node shot_scenarios.js <ordner> [id ...]
const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900},deviceScaleFactor:1});
const dir=process.argv[2];await p.goto('file://'+dir+'/scenarios.html');
let ids=process.argv.slice(3);
if(!ids.length)ids=await p.$$eval('.frame,.phone',els=>els.map(e=>e.id));
for(const id of ids){await p.locator('#'+id).screenshot({path:dir+'/'+id+'.png'});}
await b.close();})();
