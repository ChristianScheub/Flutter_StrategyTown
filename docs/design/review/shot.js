const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900},deviceScaleFactor:1});
await p.goto('file://'+process.argv[2]+'/screens.html');
for(const id of ['s01','s02','s03','s04','s05','s06','s07','s08','s09','s10a','s10b']){await p.locator('#'+id).screenshot({path:process.argv[2]+'/'+id+'.png'});}
await b.close();})();
