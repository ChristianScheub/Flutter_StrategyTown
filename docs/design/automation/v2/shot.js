const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900},deviceScaleFactor:2});
await p.goto('file://'+__dirname+'/screens.html');
for(const id of ['w01','w02','w03','w04','w05','w06','w07','w08'])await p.locator('#'+id).screenshot({path:__dirname+'/'+id+'.png'});
await b.close();})();
