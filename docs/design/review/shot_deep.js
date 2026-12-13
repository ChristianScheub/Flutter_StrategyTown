const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900}});
await p.goto('file://'+process.argv[2]+'/deep.html');
for(const id of ['a1','a2','a3','a4','a5','b1','b2','b3','c1','c2','c3','d1','d2','d3']){await p.locator('#'+id).screenshot({path:process.argv[2]+'/'+id+'.png'});}
await b.close();})();
