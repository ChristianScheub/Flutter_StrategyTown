const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:2000,height:1000},deviceScaleFactor:1});
await p.goto('file://'+process.argv[2]+'/flows2.html');await p.waitForTimeout(800);
for(const id of ['ga1','ga2','ga3','gb1','gb2','gb3']){await p.locator('#'+id).screenshot({path:process.argv[2]+'/rev_'+id+'.png'});}
await p.locator('table.fm').screenshot({path:process.argv[2]+'/rev_changes.png'});
await b.close();})();
