const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900},deviceScaleFactor:2});
await p.goto('file://'+process.argv[2]+'/screens.html');
for(const id of ['m00','m01','m02','m03','m04','m05','m06','m07','m08']){await p.locator('#'+id).screenshot({path:process.argv[2]+'/'+id+'.png'});}
await b.close();})();
