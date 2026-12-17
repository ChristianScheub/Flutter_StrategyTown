const { chromium } = require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1400,height:900},deviceScaleFactor:2});
p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto('file://'+__dirname+'/screens.html');
const ids=['b01','b02','b03','b04','b05','b06','b07','b08','b09','b10','b11','b12','b13','b14','b15','b16','b17','b18','b19','b20','b21'];
for(const id of ids)await p.locator('#'+id).screenshot({path:__dirname+'/'+id+'.png'});
await b.close();})();
