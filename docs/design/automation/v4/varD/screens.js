P.crown='<path d="M4 18h16l1-10-5 4-4-7-4 7-5-4z"/>';
P.explore='<circle cx="12" cy="12" r="9"/><path d="M15.500 8.500l-2 5-5 2 2-5z"/>';
P.clock='<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>';
P.home='<path d="M4 11l8-7 8 7M6 10v10h12V10M12 13v4M10 15h4"/>';
const sw=on=>`<div class="sw ${on?'on':''}"><i></i><span>${on?'ON':'OFF'}</span></div>`;
const MP='r8-map-idle-phone.png',MD='r8-map-idle-desktop.png';
const bgi=(f,dim)=>`<div class="bgi" style="background-image:url(ref/${f})"></div>${f==MP?endx('m',291,699):f==MD?endx('m',1184,624,86):''}<div class="shd" style="background:rgba(6,9,14,${dim})"></div>`;
const R=(c,id,inner,cap)=>`<div class="cap">${cap||id}</div><div class="${c}" id="${id}">${inner}</div>`;
const X='<div class="x">✕</div>';
const cl=(c,s,t)=>`<div class="cl ${c}" style="${s}">${t}</div>`;
const winh=(ic,t,sub,right='')=>`<div class="winh"><span class="gold">${I(ic,24)}</span><div class="t"><h2>${t}</h2><p>${sub}</p></div>${right}${X}</div>`;
const lab=t=>`<div class="slab">${t}</div>`;
const note=(t,k='info')=>`<div class="note ${k}">${I('info',16)}<span>${t}</span></div>`;
const PW='left:12px;right:12px;top:12px;bottom:12px';
const pwin=(inner,s=PW)=>`<div class="win abs" style="${s}">${inner}</div>`;
const fadeb='<div class="fadeb"></div>';
const MD_={f:{c:'cs',ic:'crown'},s:{c:'cd',ic:'sliders'},m:{c:'cm',ic:'hand'}};

/* ---- the chip: compact pill, collapses to a dot ---- */
const pill=(k,txt,small,fill,dot)=>`<span class="mpill ${MD_[k].c} ${fill?'fill':''}">${dot?'<span class="dt"></span>':''}${I(MD_[k].ic,15)}${txt}${small?` <small>${small}</small>`:''}</span>`;
const PF=()=>pill('f','Full','· Hard',1,1),PS=()=>pill('s','Selective','· 3 on'),PM=()=>pill('m','Manual','');
const dotc=(k,run)=>`<span class="pdot ${MD_[k].c} ${k=='f'?'fill':''}">${I(MD_[k].ic,17)}${run?'<span class="dt"></span>':''}</span>`;
const PCH=c=>`<div class="abs" style="left:134px;top:74px;z-index:4">${c}</div>`;
const DCH=c=>`<div class="abs" style="left:838px;top:12px;z-index:4">${c}</div>`;

/* ---- end turn button states (cover the real one) ---- */
const endx=(k,x,y,s=90)=>{const t={m:['END TURN','Round 17',''],s:['END TURN','Round 17','<span class="bd2">3 AUTO</span>'],f:['PLAYING','Round 17','']}[k];
 return `<div class="endx ${k=='f'?'run':''}" style="left:${x}px;top:${y}px;width:${s}px;height:${s}px;${k=='f'?'background:#2a2616;':''}">${t[2]}<b>${t[0]}</b><span>${t[1]}</span></div>`};
const banner=(txt2,w=282)=>`<div class="banner cs" style="left:8px;bottom:14px;width:${w}px"><span class="gold">${I('crown',26)}</span><div class="bt"><div class="bn">Computer player<div><small>${txt2}</small></div></div></div><div class="pbtn">Take over</div></div>`;
const hudP=(k,extra='',opt={})=>bgi(MP,0)+PCH(opt.dot?dotc(k,k=='f'):({f:PF,s:PS,m:PM}[k])())+endx(k,291,699)+(k=='f'&&!opt.nobanner?banner('Hard · round 17'):'')+extra;

/* ===== 1 HUD ===== */
let h='';
h+=R('ph','d01a',hudP('m',cl('l','left:146px;top:112px;width:205px','Manual: grey pill beside the minimap. END TURN works as before, no extras')),'1a · HUD, Manual (phone)');
h+=R('ph','d01b',hudP('s',cl('l','left:146px;top:112px;width:205px','Selective: blue pill, number of areas on. END TURN carries “3 AUTO”')),'1b · HUD, Selective (phone)');
h+=R('ph','d01c',hudP('f',cl('l','left:146px;top:112px;width:205px','Full: gold pill with green running dot, banner “Take over”, END TURN shows PLAYING')),'1c · HUD, Full running (phone)');
h+=R('ph','d01d',hudP('f',cl('l','left:150px;top:116px;width:210px','Map panned: pill collapses to an icon-only dot (green dot = Full running). 44 px hit area. Expands again when the map is still for 2 s')).replace(/<div class="abs" style="left:134px[^>]*>/,'<div class="abs" style="left:134px;top:76px;z-index:4">'),'1d · HUD while panning: chip collapsed (phone)');
/* fix: d01d uses collapsed dot */
h=h.replace(/(<div class="ph" id="d01d">[\s\S]*?)<div class="abs" style="left:134px;top:76px;z-index:4">[\s\S]*?<\/span><\/div>/,(m,a)=>a+`<div class="abs" style="left:134px;top:75px;z-index:4">${dotc('f',1)}</div>`);
const barrow=(c,t)=>`<div style="margin-bottom:14px"><div style="height:46px;position:relative;background:linear-gradient(180deg,#0e141d,#1b2a3a);border:1px solid var(--rim);border-radius:8px"><div class="abs row" style="left:10px;top:7px;gap:10px">${c}</div></div><div class="xs muted" style="margin-top:5px">${t}</div></div>`;
h+=R('ph','d01e',`<div class="abs" style="inset:0;background:#0c1119"></div><div class="abs" style="left:16px;right:16px;top:20px"><div class="slab" style="margin:0 0 10px">The chip: three states, two sizes</div>
 ${barrow(PF()+dotc('f',1),'Full: gold fill, green dot while it runs. Shows the level. Tap opens the chip menu (8) with “Take over”.')}
 ${barrow(PS()+dotc('s'),'Selective: blue outline, areas switched on.')}
 ${barrow(PM()+dotc('m'),'Manual: grey outline. Quiet on purpose.')}
 ${note('Small pill, 30 px tall, beside the minimap on phones (never covering it) and left of the research chip on desktop. While the map is panned it shrinks to the dot on the right, so it never competes with the map. Tapping either opens the chip menu.')}
 <div style="height:10px"></div>${note('Tapping the menu entry “Autopilot” or choosing “Open Autopilot settings” in the chip menu opens the Autopilot hub on the mode switch.','info')}</div>`,'1e · Chip states (phone)');
/* menu with label */
h+=R('ph','d01f',`<div class="bgi" style="background-image:url(ref/01-worker-autopilot-menu-3d-phone.png)"></div>
 <div class="abs" style="left:0;top:556px;width:244px;height:244px;background:url(ref/r8-map-idle-phone.png) 0 -556px/390px 800px no-repeat"></div>
 <div class="abs" style="left:5px;top:556px;width:230px;height:191px;background:#192226;border:3px solid #000;border-top:0;border-radius:0 0 16px 16px;box-shadow:inset 0 0 0 1px #5b5442"></div>
 <div class="mrow hl2 abs" style="left:8px;width:224px;top:558px;height:48px;padding-right:8px">${I('loop',24)}<span>Autopilot</span><span class="mlabel b" style="margin-left:auto">Selective</span></div>
 <div class="mrow abs" style="left:8px;top:608px;width:224px">${I('target',24)}<span>AI Difficulty</span></div>
 <div class="mrow abs" style="left:8px;top:656px;width:224px">${I('person',24)}<span>Switch Player</span></div>
 <div class="mrow abs" style="left:8px;top:704px;width:224px;gap:14px">${I('check',24,2.2).replace('<circle cx="12" cy="12" r="9"/>','')}<span>3D Map</span></div>
 ${cl('l','left:246px;top:546px;width:136px','Same mode label as the chip: Manual, Selective or Full · Hard')}`,'1f · Menu entry with mode label (phone)');

/* ===== 2 first run ===== */
h+=R('ph','d02a',bgi(MP,.25)+PCH(PM())+`<div class="pulse" style="left:130px;top:70px;width:92px;height:38px;z-index:3"></div>
 <div class="abs" style="left:12px;right:12px;top:122px;z-index:20"><div class="hint" style="background:#1b2230"><div style="position:absolute;left:30px;top:-9px;width:16px;height:16px;background:#1b2230;border-left:1px solid var(--gold);border-top:1px solid var(--gold);transform:rotate(45deg)"></div>
 <h4>New: three ways to play</h4><div class="sm" style="line-height:1.4;color:#d7dce3">This chip shows who plays your side: <b>Manual</b>, <b>Selective</b> or <b>Full</b>. Tap it any time to switch. You start in Manual.</div>
 <div class="row" style="margin-top:10px"><div class="btnp" style="flex:1;height:48px">Show me</div><div class="btng" style="flex:0 0 100px">Later</div></div></div></div>`+endx('m',291,699),'2a · First game start: one-time hint on the chip (phone)');
const hint=`<div class="hint"><h4>Three ways to play</h4>
 <div class="hrw"><div class="wi">${I('hand')}</div><div><b>Manual</b><span class="d">You do everything. All autopilot areas are off.</span></div></div>
 <div class="hrw"><div class="wi">${I('sliders')}</div><div><b>Selective</b><span class="d">You switch single areas on, such as workers or research.</span></div></div>
 <div class="hrw"><div class="wi">${I('crown')}</div><div><b>Full</b><span class="d">The computer player plays your side completely until you take over.</span></div></div>
 <div class="lockline" style="margin:4px 0 10px">${I('info',16)}<span>Your own commands always win. Orders from the autopilot are marked AUTO, yours YOU.</span></div>
 <div class="btno" style="height:44px">Got it</div></div>`;

/* ---- hub pieces ---- */
const mseg=i=>{const d=[['Manual','By hand','sg'],['Selective','You pick areas','sb'],['Full','Computer plays','s']];return `<div class="mseg">${d.map((x,j)=>`<span class="${j===i?x[2]:''}">${x[0]}<small>${x[1]}</small></span>`).join('')}</div>`};
const AREAS=[['Workers','workers','Farmers: harvest · Lumberjacks: build'],['Research','flask','Recommended path'],['Architects','hammer','Plan buildings per city'],['Training','swords','Queue units per city'],['Upgrades','up','Raise farms, mines and camps'],['Repairs','repair','Buildings repair themselves'],['Rotation','rot','Wounded fighters heal in the city']];
P.repair=P.wrench;P.rot=P.heal;
const arow=(a,on)=>`<div class="arow ${on?'on':'off'}"><div class="wi">${I(a[1])}</div><div class="tx"><div class="nm">${a[0]}</div><div class="st">${a[2]}</div></div><div class="swh">${sw(on)}</div><div class="chev">${I('chev',22,2)}</div></div>`;
const minis=AREAS.map(a=>`<span>${I(a[1],14)}${a[0]} · off</span>`).join('');
const HUB_MAN=(withHint)=>pwin(winh('loop','Autopilot','Round 17 · Manual')+`<div class="winb"><div class="sbody">${mseg(0)}${withHint?hint:''}
 <div class="acard m"><div class="ct">Everything is by hand</div><div class="cdsc">All 7 areas are off. Nothing acts on your turn.</div>
 <div class="row" style="margin-top:10px;gap:8px"><div class="btng grow">Pick areas</div><div class="btno grow">Full autopilot</div></div></div>
 ${withHint?'':`<div class="minis" style="opacity:.8">${minis}</div>`}
 ${withHint?'':`<div class="lockline" style="margin-top:2px">${I('info',16)}<span>The chip next to the minimap always shows the mode. Tap it for a quick switch.</span></div>`}</div></div>`);
const STRIP=`<div class="strip" style="min-height:52px;border-color:rgba(255,255,255,.14);background:rgba(255,255,255,.04)"><span style="flex:1;font-weight:600">The autopilot acts for you on your turn.</span><div class="btng" style="flex:none;height:44px">Stop all</div></div>`;
const HUB_SEL=()=>pwin(winh('loop','Autopilot','Round 17 · Selective · 3 of 7 areas on')+`<div class="winb"><div class="sbody">${mseg(1)}${STRIP}<div class="sec">Areas</div>${AREAS.map((a,i)=>arow(a,i<3)).join('')}<div class="sec">Who gets the money first</div></div>${fadeb}</div>`);
/* real texts */
const LV=[['Very easy','Slow to act, small ambitions and loose groups; no research. Plays one style all game.',1],
 ['Easy','Researches and attacks in small waves, but takes its time and fights plainly. Plays one style all game.',2],
 ['Hard','Acts at once, plays to win, coordinates every front, fights with full tactics and adapts its style to the game. No head start.',4],
 ['Adaptive AI','A trained network adapts its playstyle as the game goes, on top of the Hard logic. Plays differently from Hard; no bonus start.',6]];
const g8=n=>`<span class="g8">${[0,1,2,3,4,5,6,7].map(i=>`<i class="${i<n?'f':''}" style="height:${8+18*i/7}px"></i>`).join('')}</span>`;
const lvl=(l,sel,open)=>`<div class="lvl ${sel?'lit':''}">${g8(l[2])}<div class="t"><div class="nm">${l[0]}${sel?I('check',18,2).replace('<circle cx="12" cy="12" r="9"/>','<circle cx="12" cy="12" r="9" fill="rgba(227,194,126,.2)"/>'):''}</div><div class="ds ${open?'':'cl1'}">${l[1]}</div></div><div class="mx">${I('down',20,2)}</div></div>`;
const CH=[['Strategist','Reads the game and changes its style.','explore',null],['Warlord','Hits the nearest rival early and hard.','swords',[5,2,2]],['Bastion','Towers, walls and pacts. Hard to dislodge.','fort',[1,5,2]],['Pioneer','Many cities first, the army later. Weak against early attacks.','home',[1,3,5]],['Admiral','Researches ships and aircraft, then uses them.','anchor',[2,3,3]],['Raider','Raids the weakest rival, however far away.','plane',[5,1,2]]];
const chr=(c,sel,dis)=>`<div class="lvl ${sel&&!dis?'lit':''} ${dis?'dis':''}"><span class="wi" style="width:40px;height:40px">${I(c[2],24)}</span><div class="t"><div class="nm">${c[0]}${sel&&!dis?I('check',18,2):''}</div><div class="ds">${c[1]}</div>${c[3]?`<div class="tr3"><span>Attack <b>${'●'.repeat(c[3][0])}</b></span><span>Defence <b>${'●'.repeat(c[3][1])}</b></span><span>Growth <b>${'●'.repeat(c[3][2])}</b></span></div>`:'<div class="tr3"><span>Adapts during the game</span></div>'}</div></div>`;
const coll=(ic,t,d,cls='')=>`<div class="coll ${cls}"><div class="ci">${I(ic,22)}</div><div class="t"><div class="nm">${t}</div><div class="ds">${d}</div></div><span class="ch">${I('chev',22,2)}</span></div>`;
const handback=`<div class="acard b" style="padding:8px 12px 10px 16px;border-color:var(--rim);background:rgba(255,255,255,.04)"><div class="row sp"><div><div class="ct" style="font-size:14.5px">Hand back at round</div></div></div>
 <div class="row" style="margin-top:6px;gap:10px"><div class="seg grow"><span class="s">Never</span><span>At round</span></div><div class="stepper" style="opacity:.45"><b>−</b><span style="min-width:34px">30</span><b>+</b></div></div></div>`;
const pausedCollapsed=`<div class="coll paused"><div class="ci">${I('sliders',20)}</div><div class="t"><div class="nm" style="font-size:14px">Areas by hand · 3 paused</div><div class="ds">The computer player plays everything.</div></div><span class="ch">${I('down',22,2)}</span></div>`;
const pausedOpen=`<div class="coll paused" style="flex-direction:column;align-items:stretch;padding:8px 12px"><div class="row"><div class="ci">${I('sliders',20)}</div><div class="t"><div class="nm" style="font-size:14px">Areas by hand · 3 paused</div></div><span class="ch">${I('down',22,2).replace('<path','<path transform="rotate(180 12 12)"')}</span></div>
 <div style="margin:6px 0 2px;font-size:12.5px;color:#d7dce3;line-height:1.4">In Full the computer player plays all areas, so your hand-picked areas rest. Nothing is lost: they come back as they were when you switch to Selective.</div>
 ${[['workers','Workers'],['flask','Research'],['swords','Training']].map(a=>`<div class="pz"><span class="gold">${I(a[0],18)}</span>${a[1]}<span class="ptag">PAUSED</span></div>`).join('')}</div>`;
const digestRow=(run)=>coll('hist','Round digest','Every round · can be skipped');
const fullBody=(st)=>`<div class="sbody">${mseg(2)}
 ${st=='draft'?`<div class="acard"><div class="ct">Let the computer player play</div><div class="cdsc">Same logic as the computer opponents, until you take over. Your commands always win.</div></div>`
 :`<div class="acard g"><div class="row"><div class="grow"><div class="ct">The computer player is playing</div><div class="cdsc">Round 17 · your commands always win</div></div><span class="mlabel g">ON</span></div></div>`}
 <div class="sec">Computer player settings</div>
 ${coll('target','Level',st=='ad'?'Adaptive AI · adapts by itself':'Hard · acts at once, plays to win')}
 ${coll('explore','Character',st=='ad'?'None: the Adaptive AI adapts its style':'Strategist · adapts its style',st=='ad'?'':'')}
 ${handback}${digestRow()}
 ${st=='open'?pausedOpen:pausedCollapsed}
 ${st=='draft'?`<div class="btnp">${I('crown',20)}Hand over</div>`:`<div class="btno" style="height:48px">${I('hand',20)}Take over now</div>`}</div>`;
const hubFull=(st,sub)=>pwin(winh('loop','Autopilot',sub||'Round 17 · Full · Hard')+`<div class="winb">${fullBody(st)}</div>`);

h+=R('ph','d02b',bgi(MP,.6)+HUB_MAN(1)+cl('b','left:150px;top:60px;width:0;display:none',''),'2b · First visit of the hub: hint card (phone, Manual)');
h+=R('ph','d03',bgi(MP,.6)+HUB_MAN(0)+PCH(PM()).replace('z-index:4','z-index:0;opacity:.0'),'3 · Hub, Manual segment (phone)');
h+=R('ph','d04',bgi(MP,.6)+HUB_SEL(),'4 · Hub, Selective segment: today’s area list (phone)');
h+=R('ph','d05a',bgi(MP,.6)+hubFull('draft','Round 17 · Full · not started yet'),'5a · Hub, Full segment before hand-over (phone)');
h+=R('ph','d05b',bgi(MP,.6)+hubFull('run'),'5b · Hub, Full running: chip menu has the same Take over (phone)');
h+=R('ph','d05c',bgi(MP,.6)+pwin(winh('loop','Autopilot','Round 17 · Full · Hard')+`<div class="winb"><div style="margin-top:-262px">${fullBody('open').replace(/<div class="sbody">/,'<div class="sbody" style="padding-top:0">')}</div>${fadeb}</div>`),'5c · Hub, Full: “Areas still on by hand” opened (phone, scrolled)');

/* ===== 6 level + character ===== */
const dimhub=hubFull('draft')+'<div class="shd" style="background:rgba(6,9,14,.62)"></div>';
const lvFoot=`<div class="foot" style="border-top:1px solid rgba(227,194,126,.28)"><div class="bigbtn" style="flex:0 0 100px">Cancel</div><div class="bigbtn pri">Choose</div></div>`;
h+=R('ph','d06a',bgi(MP,.6)+dimhub+`<div class="win abs" style="left:12px;right:12px;top:110px">${winh('target','Level','For your side while the computer plays')}<div class="winb"><div class="sbody" style="padding:10px;gap:8px">${LV.map((l,i)=>lvl(l,i===2,i===2)).join('')}${note('“Medium” and “Very hard” are not offered for your own side: they start with a head start.')}</div></div>${lvFoot}</div>`,'6a · Level window (phone)');
h+=R('ph','d06b',bgi(MP,.6)+dimhub+`<div class="win abs" style="left:12px;right:12px;top:12px;bottom:12px">${winh('explore','Character','How the computer plays your side')}<div class="winb"><div class="sbody" style="padding:10px;gap:7px">${CH.map((c,i)=>chr(c,i===0)).join('')}</div>${fadeb}</div>${lvFoot}</div>`,'6b · Character window (phone)');
h+=R('ph','d06c',bgi(MP,.6)+dimhub+`<div class="win abs" style="left:12px;right:12px;top:12px;bottom:12px">${winh('explore','Character','Level: Adaptive AI')}<div class="winb"><div class="sbody" style="padding:10px;gap:7px">${note('The Adaptive AI adapts its style by itself. No character to choose.')}${CH.map((c,i)=>chr(c,i===0,true)).join('')}</div>${fadeb}</div>${lvFoot.replace('Choose','Done')}</div>`,'6c · Character greyed out with Adaptive AI (phone)');

/* ===== 7 dialogs ===== */
const ik=(c,t,d)=>`<div class="ik"><div class="m ${c}">${c==='k'?'✓':c==='x'?'✕':'→'}</div><div><b>${t}</b><span class="d">${d}</span></div></div>`;
const dlg=(top,ic,t,sub,body,btns,cls='')=>`<div class="shd" style="background:rgba(6,9,14,.68);z-index:10"></div><div class="dialog ${cls}" style="top:${top}px"><div class="dh"><span class="gold">${I(ic,26)}</span><div class="grow"><h2>${t}</h2><p>${sub}</p></div></div><div style="padding:0 14px 6px">${body}</div><div style="padding:8px 14px 14px;display:flex;flex-direction:column;gap:8px">${btns}</div></div>`;
const setcard=`<div class="acard b" style="margin-top:6px;border-color:var(--rim);background:rgba(255,255,255,.04)"><div class="row"><div class="grow"><div class="ct" style="font-size:14px">Hard · Strategist</div><div class="cdsc">Hand back: never · digest every round</div></div><span class="link">Change</span></div></div>`;
h+=R('ph','d07a',bgi(MP,.6)+hubFull('draft','Round 17 · Full · not started yet')+dlg(96,'crown','Let the computer player play?','Manual → Full',
 ik('n','Starts','The computer player plays your side completely, with the same logic as the computer opponents.')+ik('n','Your round','END TURN shows PLAYING. At the end of each round you confirm a short digest of what it did.')+ik('k','Your commands win','Anything you order yourself is kept. “Take over” stays one tap away on the chip.')+setcard+`<div class="note" style="margin-top:6px">${I('info',16)}<span>Areas you switched on in Selective rest meanwhile and come back when you return to Selective.</span></div>`,
 `<div class="btnp">Hand over</div><div class="btng">Cancel</div>`),'7a · Confirm Manual or Selective → Full (phone)');
h+=R('ph','d07b',bgi(MP,.6)+hubFull('run')+dlg(120,'sliders','Back to Selective?','Full → Selective',
 ik('x','Stops','The computer player stops playing your side.')+ik('k','Stays as it is','Everything built, trained and researched. Orders it already gave keep running, still marked AUTO.')+ik('n','Comes back','Your areas: Workers, Research and Training switch on again as you had them.')+ik('k','Remembered','Level and character are kept for the next hand-over.'),
 `<div class="btnp">Switch to Selective</div><div class="btng">Cancel</div>`),'7b · Confirm Full → Selective (phone)');
h+=R('ph','d07c',bgi(MP,.6)+hubFull('run')+dlg(110,'hand','Take over completely?','Full → Manual',
 ik('x','Stops','The computer player stops. All 7 areas stay off; END TURN is a normal end turn again.')+ik('k','Stays as it is','Everything built, trained and researched. Orders already given keep running, still marked AUTO.')+ik('k','Remembered','Level, character and your area settings are kept.'),
 `<div class="btnp">Go Manual</div><div class="btno">Switch to Selective instead</div><div class="btng">Cancel</div>`),'7c · Confirm Full → Manual (phone)');

/* ===== 8 chip menu ===== */
const popM=(cur,full)=>{const rows=[['m','hand','Manual','All areas off'],['s','sliders','Selective','3 areas on'],['f','crown','Full','Hard · Strategist']];
 return `<div class="shd" style="background:rgba(6,9,14,.35);z-index:10"></div><div class="pop" style="left:134px;top:114px;width:246px;z-index:12"><div style="position:absolute;left:24px;top:-8px;width:14px;height:14px;background:#131A24;border-left:1px solid var(--gold);border-top:1px solid var(--gold);transform:rotate(45deg)"></div>
 ${full?`<div class="btnp" style="height:50px;margin:2px 0 8px;font-size:15.5px">${I('hand',20)}Take over</div>`:''}
 <div class="sec" style="margin:2px 6px 4px">Switch mode</div>
 ${rows.map(r=>`<div class="prow ${r[0]==cur?'cur':''}"><span style="color:${r[0]=='f'?'var(--gold)':r[0]=='s'?'var(--dl)':'var(--mn)'}">${I(r[1],20)}</span><div>${r[2]}<small>${r[3]}</small></div><i class="rd"></i></div>`).join('')}
 <div style="height:1px;background:#3a4250;margin:6px 4px"></div><div class="prow" style="color:var(--gold)">${I('loop',20)}Autopilot settings<span style="margin-left:auto">${I('chev',18,2)}</span></div></div>`};
h+=R('ph','d08a',hudP('f','',{nobanner:0})+popM('f',1)+cl('l','left:8px;top:476px;width:215px;z-index:41','Full running: “Take over” is one tap here, no second screen'),'8a · Chip menu in Full (phone)');
h+=R('ph','d08b',hudP('s','')+popM('s',0)+cl('l','left:8px;top:476px;width:215px;z-index:41','Quick switch. “Full” asks once (7a), because it hands over your side'),'8b · Chip menu in Selective (phone)');

/* ===== 9 digest ===== */
const dl=(ic,t,w,o)=>`<div class="dl"><div class="wi2">${I(ic,18)}</div><div class="dt2">${t}<small>${w}</small></div><span class="org ${o?'ap':'you'}">${o?'AUTO':'YOU'}</span></div>`;
const gh=(t,n)=>`<div class="gh">${t}<span class="cn">${n}</span></div>`;
const G={tr:gh('Units trained',3)+dl('swords','2 Soldier Troops','Oakford',1)+dl('plus','1 Settler','Rivermere',1),
 bu:gh('Buildings built',2)+dl('tower','Tower','Oakford',1)+dl('lumber','2 lumber camps','North Woods',1),
 re:gh('Research started',1)+dl('flask','Archery','University, Oakford',1),
 mv:gh('Units moved and fights',3)+dl('flag','Army of 6 moved to North Keep','',1)+dl('shield','Archers placed on the east wall','',1)+dl('swords','Rival 2 outpost attacked: taken, no losses','',1),
 di:gh('Diplomacy',1)+dl('peace','Peace offer sent to Rival 2','',1)};
const res=`<div class="rs"><div><b class="good">+436</b><span>Wood</span></div><div><b class="good">+288</b><span>Stone</span></div><div><b class="good">+114</b><span>Iron</span></div><div><b class="bad">−12</b><span>Food</span></div></div>`;
const thr=`<div class="thr"><div class="nh">Threats</div><div>Rival 1 army (8 units) 3 tiles from North Keep.</div></div>`;
const yours=`<div class="xs muted" style="padding:6px 2px 0">Your own orders this round (1) are not listed.</div>`;
const skipRow=`<div class="skip">${I('clock',20)}<span class="grow">Skip digests for</span><div class="stepper" style="height:40px"><b style="width:38px;height:40px">−</b><span style="min-width:64px">3 rounds</span><b style="width:38px;height:40px">+</b></div></div>`;
const skipOpen=`<div class="acard" style="padding:10px 12px 12px 16px"><div class="row"><span class="gold">${I('clock',20)}</span><div class="ct grow">Skip digests for…</div></div>
 <div class="chips2" style="margin:8px 0 6px"><span>1 round</span><span class="s">3 rounds</span><span>5 rounds</span><span>10 rounds</span><span>Until round 30</span></div>
 <div class="cdsc" style="margin:0">END TURN then ends the round at once. You get one combined digest afterwards. It also opens early if one of your cities is attacked.</div></div>`;
const dsheet=(mid,foot)=>`<div class="sheet" style="top:56px;display:flex;flex-direction:column"><div class="grab"></div><div class="sh"><span class="gold">${I('crown',22)}</span><h3>Round 17 digest<div class="xs muted" style="font-weight:400">Computer player · Hard · 10 actions</div></h3>${X}</div>
 <div style="flex:1;overflow:hidden;padding:4px 14px 0;position:relative" class="col">${mid}<div class="fade" style="bottom:0"></div></div>${foot}</div>`;
const dfoot=(sk)=>`<div style="padding:8px 14px 14px;border-top:1px solid rgba(227,194,126,.28);display:flex;flex-direction:column;gap:8px">${sk}<div class="row"><div class="bigbtn" style="flex:0 0 120px">Take over</div><div class="bigbtn pri">Confirm &amp; end round</div></div></div>`;
h+=R('ph','d09a',bgi(MP,.5)+dsheet(res+thr+`<div class="dg">${G.tr}${G.bu}${G.re}${G.mv}${G.di}</div>${yours}`,dfoot(skipRow)),'9a · Full: end-of-round digest, what only (phone)');
h+=R('ph','d09b',bgi(MP,.5)+dsheet(res+thr+`<div class="dg">${G.tr}${G.bu}</div>`,dfoot(skipOpen)),'9b · Skip digests: options (phone)');
h+=R('ph','d09c',hudP('f','',{nobanner:1}).replace('Round 17','Round 18')+`<div class="banner cs" style="left:8px;bottom:14px;width:282px"><span class="gold">${I('crown',26)}</span><div class="bt"><div class="bn">Computer player<div><small>Hard · digests off</small></div></div></div><div class="pbtn">Take over</div></div>`+`<div class="toast" style="top:150px"><div class="row"><span class="gold">${I('crown',20)}</span><div class="grow"><div class="ct" style="font-size:14px">Round 18 started</div><div class="cdsc" style="margin:0">8 actions · digest skipped, next one after round 20</div></div><span class="link">Read now</span></div></div>`.replace('x','x'),'9c · Skipping: END TURN ends the round directly (phone)');

/* ===== 10 selective and manual rounds ===== */
const rrBody=`${res}<div class="dg"><div class="gh">Autopilot · 7 actions<span class="cn">3 areas on</span></div>${dl('workers','12 farmers harvested','Workers',1)}${dl('flask','Archery started','Research',1)}${dl('swords','1 Soldier Troop','Training',1)}
 <div class="gh">Your orders<span class="cn">2</span></div>${dl('market','Market in Rivermere','',0)}${dl('flag','Army moved to North Keep','',0)}</div><div class="row"><div class="bigbtn pri">Continue</div></div>`;
h+=R('ph','d10a',bgi(MP,.6)+pwin(winh('book','Round 17 report','Selective · autopilot actions marked AUTO')+`<div class="winb"><div class="sbody">${rrBody}</div></div>`,'left:12px;right:12px;top:130px'),'10a · Selective: end-of-round report (phone)');
h+=R('ph','d10b',hudP('m',`<div class="toast" style="top:150px;border-color:var(--rim)"><div class="row"><span style="color:var(--mn)">${I('hand',20)}</span><div class="grow"><div class="ct" style="font-size:14px">Round 18 started</div><div class="cdsc" style="margin:0">Manual: nothing extra, no report, no digest</div></div></div></div>`).replace('Round 17','Round 18'),'10b · Manual: plain END TURN (phone)');

/* ===== 11 hand-back and take-over result ===== */
const stat=`<div class="stat"><div><b>14</b><span>rounds</span></div><div><b>86</b><span>actions</span></div><div><b>+2</b><span>cities</span></div><div><b>#3→#2</b><span>rank</span></div></div>`;
const act=(c,ic,col,n,d,pri)=>`<div class="act ${c} ${pri?'pri':''}"><span style="color:${col}">${I(ic,24)}</span><div class="t"><div class="nm">${n}</div><div class="ds">${d}</div></div>${I('chev',20,2)}</div>`;
const hbBody=`<div style="text-align:center;padding:2px 0 4px"><div class="gold" style="margin-bottom:4px">${I('crown',34)}</div><div style="font-size:12.5px;color:var(--muted)">The computer player (Hard) played rounds 17 to 30 for you.</div></div>${stat}
 <div class="rs"><div><b class="good">+4.2k</b><span>Wood</span></div><div><b class="good">+3.1k</b><span>Stone</span></div><div><b class="good">+1.4k</b><span>Iron</span></div><div><b class="good">+0.9k</b><span>Food</span></div></div>${lab('What next?')}
 ${act('cs','crown','var(--gold)','Hand over again','Hard · Strategist, hand back: never',1)}${act('cd','sliders','var(--dl)','Switch to Selective','Choose which areas keep running')}${act('cm','hand','var(--mn)','Play by hand','Manual. Settings are kept for later')}
 <div class="row sp"><span class="link">Open full report</span><span class="xs muted">Nothing runs until you choose</span></div>`;
h+=R('ph','d11a',bgi(MP,.6)+pwin(winh('flag','Round 30 reached','Back to you · hand-back round was set')+`<div class="winb"><div class="sbody">${hbBody}</div></div>`,'left:12px;right:12px;top:40px'),'11a · Hand-back screen (phone)');
h+=R('ph','d11b',hudP('m','',{})+`<div class="shd" style="background:rgba(6,9,14,.45)"></div><div class="sheet" style="top:380px"><div class="grab"></div><div class="sh"><span class="gold">${I('hand',22)}</span><h3>You are in control<div class="xs muted" style="font-weight:400">Manual · round 17</div></h3>${X}</div><div class="col" style="padding:4px 14px 16px">
 ${note('The computer player stopped. What it ordered keeps running and stays marked AUTO: 3 buildings, 2 training queues, 1 research, 1 march.','info')}
 <div class="act cm"><span style="color:var(--mn)">${I('hand',24)}</span><div class="t"><div class="nm">Play by hand</div><div class="ds">Stay in Manual</div></div>${I('chev',20,2)}</div>
 <div class="act cd"><span style="color:var(--dl)">${I('sliders',24)}</span><div class="t"><div class="nm">Switch to Selective</div><div class="ds">Areas on again: Workers, Research, Training</div></div>${I('chev',20,2)}</div>
 <div class="bigbtn" style="flex:none">Undo: hand over again</div></div></div>`,'11b · Result of “Take over now” (phone)');

/* ===== 12 desktop ===== */
const dwin=(w,inner,top=20,bot='')=>`<div class="win abs" style="z-index:9;left:${(1280-w)/2}px;top:${top}px;width:${w}px;${bot?'bottom:'+bot+'px':''}">${inner}</div>`;
const dim='<div class="shd" style="z-index:8;background:rgba(0,0,0,.4)"></div>';
const dfull=`<div class="sbody" style="padding:12px 16px;display:grid;grid-template-columns:1fr 1fr;gap:14px">
 <div class="col" style="gap:8px"><div style="grid-column:1">${mseg(2)}</div><div class="acard g"><div class="row"><div class="grow"><div class="ct">The computer player is playing</div><div class="cdsc">Round 17 · your commands always win</div></div><span class="mlabel g">ON</span></div></div>
 <div class="sec">Computer player settings</div>${coll('target','Level','Hard · acts at once, plays to win')}${coll('explore','Character','Strategist · adapts its style')}${handback}</div>
 <div class="col" style="gap:8px">${coll('hist','Round digest','Every round · can be skipped')}${skipRow}<div class="sec">Areas</div>${pausedOpen}<div class="btno" style="height:48px;margin-top:4px">${I('hand',20)}Take over now</div></div></div>`;
h+=R('fr','d12a',bgi(MD,0)+DCH(PF())+endx('f',1184,624,86)+dim+dwin(900,winh('loop','Autopilot','Round 17 · Full · Hard')+`<div class="winb">${dfull}</div>`,40),'12a · Desktop: hub in Full, two columns');
const dg2=`<div class="sbody" style="padding:12px 16px;display:grid;grid-template-columns:1fr 1.25fr;gap:16px">
 <div class="col" style="gap:8px">${res}${thr}<div class="note info">${I('info',16)}<span>Resource change is this round’s total.</span></div>${skipRow}<div class="xs muted">It opens early if one of your cities is attacked.</div>${yours}</div>
 <div class="dg">${G.tr}${G.bu}${G.re}${G.mv}${G.di}</div></div>`;
h+=R('fr','d12b',bgi(MD,0)+DCH(PF())+endx('f',1184,624,86)+dim+dwin(900,winh('crown','Round 17 digest','Computer player · Hard · 10 actions')+`<div class="winb">${dg2}${fadeb}</div><div class="foot" style="border-top:1px solid rgba(227,194,126,.28)"><div class="bigbtn" style="flex:0 0 170px">Take over</div><div class="bigbtn pri">Confirm &amp; end round</div></div>`,16,16),'12b · Desktop: digest, two columns');
h+=R('fr','d12c',bgi(MD,0)+DCH(PF())+`<div class="banner cs" style="left:420px;bottom:16px;width:430px"><span class="gold">${I('crown',28)}</span><div class="bt"><div class="bn">Computer player<small> · Hard · round 17</small></div><div class="xs muted">Playing your side until you take over</div></div><div class="pbtn">Take over</div></div>`+endx('f',1184,624,86)+cl('t','left:700px;top:52px;width:225px','Desktop: pill left of the research chip. Tap: chip menu or settings'),'12c · Desktop HUD with chip, Full running');
h+=R('fr','d12d',bgi(MD,0)+DCH(PS())+endx('s',1184,624,86)+`<div class="shd" style="background:rgba(0,0,0,.25);z-index:9"></div><div class="pop" style="left:828px;top:52px;width:260px;z-index:12"><div style="position:absolute;left:24px;top:-8px;width:14px;height:14px;background:#131A24;border-left:1px solid var(--gold);border-top:1px solid var(--gold);transform:rotate(45deg)"></div>${[['m','hand','Manual','All areas off'],['s','sliders','Selective','3 areas on'],['f','crown','Full','Hard · Strategist']].map(r=>`<div class="prow ${r[0]=='s'?'cur':''}"><span style="color:${r[0]=='f'?'var(--gold)':r[0]=='s'?'var(--dl)':'var(--mn)'}">${I(r[1],20)}</span><div>${r[2]}<small>${r[3]}</small></div><i class="rd"></i></div>`).join('')}<div style="height:1px;background:#3a4250;margin:6px 4px"></div><div class="prow" style="color:var(--gold)">${I('loop',20)}Autopilot settings</div></div>`,'12d · Desktop: chip menu in Selective');

/* ===== 13 matrix ===== */
const mc=(k,t)=>`<div class="row" style="gap:10px;margin-bottom:6px">${({f:PF,s:PS,m:PM})[k]()}</div>`;
h+=`<div class="cap">13 · Overview: the three modes</div><div id="d13" style="width:1280px;background:#131A24;border:1px solid var(--rim);border-radius:14px;padding:18px 22px;color:var(--text)">
<div style="font-size:22px;font-weight:700;color:var(--gold);margin-bottom:2px">Control mode, variant D: chip + one hub</div><div class="muted sm" style="margin-bottom:12px">The chip is the always-visible status and shortcut; all settings live in the Autopilot hub. Your own commands always win; autopilot orders are marked AUTO, yours YOU.</div>
<table class="mx3"><colgroup><col style="width:130px"><col><col><col></colgroup>
<tr><th></th><th>${PM()}<div style="margin-top:8px;font-size:17px;font-weight:700">Manual</div></th><th>${PS()}<div style="margin-top:8px;font-size:17px;font-weight:700">Selective</div></th><th>${PF()}<div style="margin-top:8px;font-size:17px;font-weight:700">Full</div></th></tr>
<tr><td class="rh">Who plays</td><td>You, everything</td><td>You, plus the areas you switch on</td><td>The game’s computer player, your whole side, same logic as the computer opponents</td></tr>
<tr><td class="rh">How chosen</td><td>Default at game start. Hub → segment Manual, or chip menu (1a, 3)</td><td>Hub → segment Selective, or chip menu → Selective (4, 8b)</td><td>Hub → segment Full → “Hand over” → confirm; or chip menu → Full (5a, 7a, 8b)</td></tr>
<tr><td class="rh">HUD</td><td>Grey pill “Manual”. END TURN plain (1a)</td><td>Blue pill “Selective · 3 on”. END TURN with “3 AUTO” (1b)</td><td>Gold pill “Full · Hard” with green dot, banner “Take over”, END TURN shows PLAYING (1c). Collapses to a dot when the map is panned (1d)</td></tr>
<tr><td class="rh">Settings</td><td>None. Hub shows an invitation and areas off (3)</td><td>The hub’s area list, switches and money order (4)</td><td>Level, character, hand back at round N (default never), digest skipping. Areas rest, noted in the hub (5, 6)</td></tr>
<tr><td class="rh">End of round</td><td>Nothing extra (10b)</td><td>Normal round report, AUTO and YOU lines, what only (10a)</td><td>Digest of what the AI did, per area, with “Confirm &amp; end round” and “Take over”; “Skip digests for N rounds” (9a–c)</td></tr>
<tr><td class="rh">How to leave</td><td>Chip menu or hub → Selective or Full (8, 3)</td><td>Chip menu or hub → Manual (all areas off, settings kept) or Full (7a)</td><td>Chip menu “Take over” or banner (1 tap, 11b); hub “Take over now”; hand-back round (11a); confirmations 7b, 7c</td></tr>
<tr><td class="rh">Always true</td><td colspan="3" style="text-align:center;color:#d7dce3">Your commands win · every autopilot order carries AUTO, yours YOU · orders already given keep running when you switch · level, character and area settings are remembered</td></tr></table></div>`;
document.getElementById('root').innerHTML=h;
