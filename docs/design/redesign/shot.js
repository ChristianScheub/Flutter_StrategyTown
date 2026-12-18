const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1500,height:900},deviceScaleFactor:1.5});
await p.goto('file://'+process.argv[2]+'/screens.html');await p.waitForTimeout(800);
for(const id of ['a1','a2','a3','a4','a5','b1','b2','b3','b4','b5','c1','c2','c3','c4','c5']){await p.locator('#'+id+' .ph, #'+id+' .dk').screenshot({path:process.argv[2]+'/'+id+'.png'});}
await p.screenshot({path:process.argv[2]+'/overview.png',fullPage:true});
await b.close();})();
