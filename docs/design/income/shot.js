const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1500,height:900},deviceScaleFactor:2});
await p.goto('file://'+process.argv[2]+'/screens.html');
for(const id of ['a1','a2','a3','b1','b2','b3','c1','c2','c3']){await p.locator('#'+id+' .phone, #'+id+' .frame').screenshot({path:process.argv[2]+'/'+id+'.png'});}
await p.screenshot({path:process.argv[2]+'/overview.png',fullPage:true});
await b.close();})();
