const { chromium } = require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1700,height:1000},deviceScaleFactor:1.5});
await p.goto('file://'+process.argv[2]+'/screens2.html');await p.waitForTimeout(800);
for(const id of fs.readFileSync(process.argv[2]+'/ids2.txt','utf8').split(' ')){await p.locator('#'+id+' .ph, #'+id+' .dk').screenshot({path:process.argv[2]+'/'+id+'.png'});}
await b.close();})();
