const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900},deviceScaleFactor:2});
p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto('file://'+__dirname+'/screens.html');
const ids=['h01','h02','h03','h04','r01','r02','r03','a01','a02','a03','a04','t01','t02','t03'];
for(const id of ids)await p.locator('#'+id).screenshot({path:__dirname+'/'+id+'.png'});
await b.close();})();
