const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:2000,height:1000},deviceScaleFactor:1});
await p.goto('file://'+process.argv[2]+'/flows.html');await p.waitForTimeout(800);
for(const id of ['fa1','fa2','fa3','fb1','fb2','fb3']){await p.locator('#'+id).screenshot({path:process.argv[2]+'/flow_'+id+'.png'});}
await b.close();})();
