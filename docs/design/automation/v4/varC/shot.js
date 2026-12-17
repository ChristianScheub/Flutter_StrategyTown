const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1500,height:900},deviceScaleFactor:2});
p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto('file://'+__dirname+'/screens.html');
const ids=await p.$$eval('.wrapcap',els=>els.map(e=>e.id));
for(const id of ids)await p.locator('#'+id).screenshot({path:__dirname+'/'+id+'.png'});
console.log(ids.join(' '));
await b.close();})();
