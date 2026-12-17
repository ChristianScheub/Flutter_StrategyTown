const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900},deviceScaleFactor:2});
p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto('file://'+__dirname+'/screens.html');
const ids=await p.evaluate(()=>[...document.querySelectorAll('#root > div[id]')].map(e=>e.id));
for(const id of ids)await p.locator('#'+id).screenshot({path:__dirname+'/'+id+'.png'});
console.log(ids.join(' '));await b.close();})();
