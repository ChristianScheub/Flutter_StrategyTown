const sw=on=>`<div class="sw ${on?'on':''}"><i></i><span>${on?'ON':'OFF'}</span></div>`;
const R=(c,id,inner,s='')=>`<div class="${c}" id="${id}" style="${s}">${inner}</div>`;
const bgi=(f,dim)=>`<div class="bgi" style="background-image:url(ref/${f})"></div><div class="shd" style="background:rgba(6,9,14,${dim})"></div>`;
const X='<div class="x">✕</div>';
const winh=(ic,t,sub,right='',left='')=>`<div class="winh">${left}<span class="gold">${I(ic,24)}</span><div class="t"><h2>${t}</h2><p>${sub}</p></div>${right}${X}</div>`;
const pwin=(inner,s='left:12px;right:12px;top:12px;bottom:12px')=>`<div class="win abs" style="${s}">${inner}</div>`;
const cl=(c,s,t)=>`<div class="cl ${c}" style="${s}">${t}</div>`;
const mseg=m=>{const d=[['hand','Manual','By hand'],['sel','Selective','You pick areas'],['steward','Full','AI plays']];
 return `<div class="mseg">${d.map((x,i)=>`<span class="${i===m?'s':''}">${x[1]}<small>${x[2]}</small></span>`).join('')}</div>`};
const fadeb='<div class="fadeb"></div>';

/* ---------- areas ---------- */
const AREAS=[['Workers','workers','Farmers: harvest · Lumberjacks: build'],['Research','book','Recommended path'],['Architects','hammer','Plan buildings per city'],['Training','swords','Queue units per city'],['Upgrades','up','Raise farms, mines and camps'],['Repairs','wrench','Buildings repair themselves'],['Rotation','heal','Wounded fighters heal in the city']];
const arow=(a,on)=>`<div class="arow ${on?'on':'off'}"><div class="wi">${I(a[1])}</div><div class="tx"><div class="nm">${a[0]}</div><div class="st">${a[2]}</div></div><div class="swh">${sw(on)}</div><div class="chev">${I('chev',22,2)}</div></div>`;

let h='';
const bk='<span class="x" style="margin-left:-8px;width:36px">'+I('back',22,2)+'</span>';
const shade=a=>`<div class="shd" style="background:rgba(6,9,14,${a})"></div>`;
const AI_PLAYS='AI plays';

/* ---- real option names (difficulty and character of the computer player) ---- */
const LV=[['Very easy','Slow to act, small ambitions and loose groups; no research. Plays one style all game.',1],
 ['Easy','Researches and attacks in small waves, but takes its time and fights plainly. Plays one style all game.',2],
 ['Medium','Gathers its army before it strikes, builds towers and a strong army. Plays one style all game.',3],
 ['Hard','Acts at once, plays to win, coordinates every front, fights with full tactics and adapts its style to the game. No head start.',4],
 ['Adaptive AI','A trained network adapts its playstyle as the game goes, on top of the Hard logic. Plays differently from Hard; no bonus start.',6]];
const g8=n=>`<span class="g8">${[0,1,2,3,4,5,6,7].map(i=>`<i class="${i<n?'f':''}" style="height:${8+18*i/7}px"></i>`).join('')}</span>`;
const lvl=(l,sel,open)=>`<div class="lvl ${sel?'lit':''}">${g8(l[2])}<div class="t"><div class="nm">${l[0]}${sel?I('check',18,2).replace('<circle cx="12" cy="12" r="9"/>','<circle cx="12" cy="12" r="9" fill="rgba(227,194,126,.2)"/>'):''}</div><div class="ds ${open?'':'cl1'}">${l[1]}</div></div><div class="mx">${I(open?'down':'down',20,2)}</div></div>`;
const CH=[['Strategist','Reads the game and changes its style.','explore',null],['Warlord','Hits the nearest rival early and hard.','swords',[5,2,2]],['Bastion','Towers, walls and pacts. Hard to dislodge.','fort',[1,5,2]],['Pioneer','Many cities first, the army later. Weak against early attacks.','home',[1,3,5]],['Admiral','Researches ships and aircraft, then uses them.','anchor',[2,3,3]],['Raider','Raids the weakest rival, however far away.','plane',[5,1,2]]];
P.explore='<circle cx="12" cy="12" r="9"/><path d="M15.500 8.500l-2 5-5 2 2-5z"/>';P.home='<path d="M4 11l8-7 8 7M6 10v10h12V10M12 13v4M10 15h4"/>';
const chr=(c,sel)=>`<div class="lvl ${sel?'lit':''}"><span class="wi" style="width:40px;height:40px">${I(c[2],24)}</span><div class="t"><div class="nm">${c[0]}${sel?I('check',18,2):''}</div><div class="ds">${c[1]}</div>${c[3]?`<div class="tr3"><span>Attack <b>${'●'.repeat(c[3][0])}</b></span><span>Defence <b>${'●'.repeat(c[3][1])}</b></span><span>Growth <b>${'●'.repeat(c[3][2])}</b></span></div>`:'<div class="tr3"><span>Adapts during the game</span></div>'}</div></div>`;

/* ---- hub bodies ---- */
const hint=`<div class="hint"><h4>Three ways to play</h4>
 <div class="hrw"><div class="wi">${I('hand')}</div><div><b>Manual</b><span class="d">You do everything. All autopilot areas are off.</span></div></div>
 <div class="hrw"><div class="wi">${I('sel')}</div><div><b>Selective</b><span class="d">You switch single areas on, such as workers or research.</span></div></div>
 <div class="hrw"><div class="wi">${I('steward')}</div><div><b>Full</b><span class="d">The computer-player AI plays your side completely until you take over.</span></div></div>
 <div class="lockline" style="margin:4px 0 10px">${I('info',16)}<span>Your own commands always win. Change the mode any time, here.</span></div>
 <div class="btno" style="height:44px">Got it</div></div>`;
const HUB_MAN=pwin(winh('loop','Autopilot','Round 3 · Manual')+`<div class="winb"><div class="sbody">${mseg(0)}${hint}
 <div class="acard m"><div class="ct">Everything is by hand</div><div class="cd">All 7 areas are off. Nothing acts on your turn.</div>
  <div class="row" style="margin-top:10px;gap:8px"><div class="btng grow">Pick areas</div><div class="btno grow">Let the AI play</div></div></div>
 <div class="minis" style="opacity:.55">${AREAS.map(a=>`<span style="border-color:rgba(255,255,255,.2);background:rgba(255,255,255,.05)">${I(a[1],14)}${a[0]} · off</span>`).join('')}</div></div></div>`);
const HUB_SEL=pwin(winh('loop','Autopilot','Round 46 · Selective · 2 of 7 areas on')+`<div class="winb"><div class="sbody">${mseg(1)}
 <div class="strip" style="min-height:56px;border-color:rgba(255,255,255,.14);background:rgba(255,255,255,.04)"><span style="flex:1;font-weight:600">The autopilot acts for you on your turn.</span><div class="btng" style="flex:none">Stop all</div></div>
 <div class="sec">Areas</div>${AREAS.map((a,i)=>arow(a,i<2)).join('')}<div class="sec">Who gets the money first</div></div>${fadeb}</div>`);
const coll=(ic,t,d,r)=>`<div class="coll" style="min-height:64px"><div class="wi">${I(ic)}</div><div class="t"><div class="nm">${t}</div><div class="ds">${d}</div></div>${r||`<span class="chev" style="width:34px;height:44px">${I('chev',22,2)}</span>`}</div>`;
const handback=`<div class="acard b" style="border-color:var(--rim);background:rgba(255,255,255,.04)"><div class="ct">Hand back automatically</div>
 <div class="cd">Default: never. The AI plays until you take over.</div>
 <div class="row" style="margin-top:8px;gap:10px"><div class="seg grow" style="flex:1"><span class="s">Never</span><span>At round</span></div><div class="stepper2" style="opacity:.45;height:48px"><b style="width:40px;height:48px">−</b><span class="big" style="font-size:20px;min-width:34px">30</span><b style="width:40px;height:48px">+</b></div></div></div>`;
const fullBody=(hb=1)=>`<div class="sbody">${mseg(2)}
 <div class="acard g"><div class="row"><div class="grow"><div class="ct">The AI is playing your side</div><div class="cd">Same logic as the computer opponents. Your own commands always win.</div></div><span class="mlabel g">ON</span></div></div>
 <div class="sec">Settings of the computer player</div>
 ${coll('target','AI difficulty','Hard · acts at once, plays to win')}
 ${coll('explore','AI character','Strategist · reads the game, changes style')}
 ${handback}
 ${coll('hist','Round digests','Last: round 16 · 14 actions')}
 <div class="btno" style="height:48px;margin-top:2px">${I('hand',20)}Take over now</div></div>`;
const HUB_FULL=pwin(winh('loop','Autopilot','Round 17 · Full · AI plays')+`<div class="winb">${fullBody()}</div>`);

/* b01 menu */
h+=R('ph','b01',`<div class="bgi" style="background-image:url(ref/01-worker-autopilot-menu-3d-phone.png)"></div>
  <div class="abs" style="left:0;top:556px;width:244px;height:244px;background:url(ref/r8-map-idle-phone.png) 0 -556px/390px 800px no-repeat"></div>
  <div class="abs" style="left:5px;top:556px;width:230px;height:191px;background:#192226;border:3px solid #000;border-top:0;border-radius:0 0 16px 16px;box-shadow:inset 0 0 0 1px #5b5442"></div>
  <div class="menu-hl" style="top:560px">${I('loop',24,1.8)}<span>Autopilot</span><span class="mlabel" style="margin-left:auto">Manual</span></div>
  <div class="menu-row" style="top:608px">${I('target',24)}<span>AI Difficulty</span></div>
  <div class="menu-row" style="top:656px">${I('person',24)}<span>Switch Player</span></div>
  <div class="menu-row" style="top:708px;gap:14px">${I('check',24,2.2).replace('<circle cx="12" cy="12" r="9"/>','')}<span>3D Map</span></div>
  ${cl('l','left:250px;top:548px;width:130px','One entry. The label shows the mode: Manual, Selective or Full')}
  ${cl('l','left:250px;top:300px;width:130px;font-weight:600','Tap “Autopilot” to open the hub')}`);
h+=R('ph','b02',bgi('01-hub-3d-phone.png',0)+HUB_MAN);
h+=R('ph','b03',bgi('01-hub-3d-phone.png',0)+HUB_SEL);
h+=R('ph','b04',bgi('01-hub-3d-phone.png',0)+HUB_FULL+cl('b','left:60px;top:430px;width:0;display:none',''));

/* b05 difficulty window (look of the existing difficulty window) */
h+=R('ph','b05',bgi('01-hub-3d-phone.png',0)+HUB_FULL+shade(.6)+`<div class="win abs" style="left:12px;right:12px;top:70px">
 ${winh('target','AI difficulty','For your side while the AI plays')}
 <div class="winb"><div class="sbody" style="padding:10px;gap:8px">${LV.map((l,i)=>lvl(l,i===3,i===3)).join('')}
 <div class="note info">${I('info',16)}<span>“Very hard” has a head start and is not offered for your own side.</span></div></div></div></div>`);
/* b06 character */
h+=R('ph','b06',bgi('01-hub-3d-phone.png',0)+HUB_FULL+shade(.6)+`<div class="win abs" style="left:12px;right:12px;top:24px">
 ${winh('explore','AI character','How the AI plays your side')}
 <div class="winb"><div class="sbody" style="padding:10px;gap:8px">${CH.map((c,i)=>chr(c,i===0)).join('')}
 <div class="note info">${I('info',16)}<span>With the Adaptive AI there is no choice: it adapts by itself.</span></div></div></div></div>`);

/* confirmations */
const ik=(c,t,d)=>`<div class="ik"><div class="m ${c}">${c==='k'?'✓':c==='x'?'✕':'→'}</div><div><b>${t}</b><span class="d">${d}</span></div></div>`;
h+=R('ph','b07',bgi('01-hub-3d-phone.png',0)+HUB_MAN+shade(.66)+`<div class="dialog" style="top:110px">
 <div class="dh"><span class="gold">${I('steward',26)}</span><div class="grow"><h2>Let the AI play for you?</h2><p>Manual → Full</p></div></div>
 <div style="padding:0 14px 6px">
 ${ik('n','Starts','The computer-player AI plays your side completely, with the same logic as the computer opponents.')}
 ${ik('n','Your round','END TURN becomes “Review & end round”: you read what the AI did, then confirm.')}
 ${ik('k','Your commands win','Anything you order yourself is kept. “Take over now” is always one tap away.')}
 <div class="acard b" style="margin-top:6px;border-color:var(--rim);background:rgba(255,255,255,.04)"><div class="row"><div class="grow"><div class="ct" style="font-size:14px">Difficulty Hard · Strategist</div><div class="cd">Hand back: never</div></div><span class="link">Change</span></div></div>
 <div class="note" style="margin-top:6px">${I('info',16)}<span>Areas switched on in Selective rest while the AI plays and return when you go back to Selective.</span></div>
 </div>
 <div style="padding:8px 14px 14px;display:flex;flex-direction:column;gap:8px"><div class="btnp">Start Full autopilot</div><div class="btng">Cancel</div></div></div>`);
h+=R('ph','b08',bgi('01-hub-3d-phone.png',0)+HUB_FULL+shade(.66)+`<div class="dialog" style="top:110px">
 <div class="dh"><span class="gold">${I('hand',26)}</span><div class="grow"><h2>Take over from the AI?</h2><p>Full → Manual</p></div></div>
 <div style="padding:0 14px 6px">
 ${ik('k','Stays as it is','Everything built, trained and researched. Orders the AI already gave keep running, and you can change them.')}
 ${ik('x','Stops','The AI stops playing your side. All 7 areas stay off.')}
 ${ik('n','Remembered','Difficulty and character are kept for next time. END TURN is a normal end turn again.')}
 </div>
 <div style="padding:8px 14px 14px;display:flex;flex-direction:column;gap:8px"><div class="btnp">Go Manual</div><div class="btno">Switch to Selective instead</div><div class="btng">Cancel</div></div></div>`);

/* HUD helpers */
const ETB=(l1,l2,badge)=>`<div class="etb" style="%S">${badge?`<span class="bd">${badge}</span>`:''}<span class="ib">${I('play',18,2.2)}</span><div><div class="l1">${l1}</div><div class="l2">${l2}</div></div></div>`;
const patchP=`<div class="patch" style="left:282px;top:682px;width:100px;height:98px;border-radius:44px;background-image:url(ref/r8-map-idle-phone.png);background-size:390px 800px;background-position:-170px -682px;filter:blur(1.5px)"></div>`;
const banP=(txt,btn,cls='')=>`<div class="banner ${cls}" style="left:12px;right:12px;top:748px"><span class="dotg"></span><span>${txt}</span><span class="pz">${btn}</span></div>`;
const banFull=`<b>AI plays</b> · round 17 of 30`;
const tk=`${I('hand',16)}Take over`;

/* b09 HUD Full */
h+=R('ph','b09',`<div class="bgi" style="background-image:url(ref/r8-map-idle-phone.png)"></div>${patchP}
 ${ETB('Review &amp; end round','Round 17 · digest first','').replace('%S','left:140px;top:688px;width:242px;height:54px')}
 ${banP(banFull,tk)}
 ${cl('b','left:150px;top:600px;width:176px','END TURN opens the digest first')}
 ${cl('b','left:40px;top:690px;width:90px;font-size:11.5px;display:none','')}`);
/* b10 take over sheet */
h+=R('ph','b10',`<div class="bgi" style="background-image:url(ref/r8-map-idle-phone.png)"></div>${shade(.4)}
 <div class="sheet2" style="top:376px;bottom:0"><div class="grab"></div>
 <div class="winh" style="border-bottom:1px solid rgba(227,194,126,.28);padding-top:6px"><span class="gold">${I('hand',24)}</span><div class="t"><h2>Take over now?</h2><p>The AI stops playing your side</p></div>${X}</div>
 <div class="sbody" style="padding:12px 14px">
  <div class="acard b" style="padding-left:12px;border-color:var(--rim);background:rgba(255,255,255,.04)"><div class="cd" style="margin:0">Everything the AI ordered stays and keeps running. You can change any of it.</div></div>
  <div class="btnp">${I('sel',20)}Selective · pick areas myself</div>
  <div class="btno">${I('hand',20)}Manual · everything by hand</div>
  <div class="btng">Keep the AI playing</div></div></div>
 ${banP(banFull,tk)}`);

/* digest pieces */
const resrow=`<div class="rs"><div><span>Wood</span><b>3,120</b><em class="good">+180</em></div><div><span>Stone</span><b>2,840</b><em class="good">+64</em></div><div><span>Iron</span><b>1,210</b><em class="bad">−90</em></div><div><span>Food</span><b>2,300</b><em class="good">+146</em></div></div>`;
const threat=`<div class="acard r"><div class="row" style="align-items:flex-start"><span class="bad">${I('alert',22)}</span><div class="t grow"><div class="ct" style="font-size:14px">Rival 2 army, 6 units</div><div class="cd">4 tiles from Eastwatch. Walls 82 %, 5 defenders.</div></div></div></div>`;
const DONE=[['Units trained','swords','6 Archers, 2 Soldier Troops','Eastwatch 4 · Northgate 4'],['Buildings built','hammer','Tower, Market, 3 lumber camps','Eastwatch · Northgate · Greenfield'],['Research','book','Archery started','2 rounds left'],['Attacks and moves','target','5 units to Eastwatch, 4 attacked an outpost','Rival 2 outpost taken, no losses'],['Diplomacy','peace','Peace with Rival 1 accepted','Pact runs 10 rounds']];
const done=(a,org='')=>a.map(d=>`<div class="dn"><div class="wi">${I(d[1])}</div><div class="t"><div class="nm">${d[0]} <span>· ${d[2]}</span></div><div class="rz">${d[3]}${org}</div></div></div>`).join('');
const leftalone=`<div class="lockline" style="padding:4px 2px">${I('lock',16)}<span>Kept as you ordered: 2 units and 1 farm you handled by hand.</span></div>`;

/* b11 digest phone */
h+=R('ph','b11',bgi('r8-map-idle-phone.png',.38)+`<div class="sheet2" style="top:54px"><div class="grab"></div>
 <div class="winh" style="border-bottom:1px solid rgba(227,194,126,.28);padding-top:6px"><span class="gold">${I('steward',24)}</span><div class="t"><h2>Round 17 digest</h2><p>What the AI did · Hard · Strategist</p></div>${X}</div>
 <div class="scrollbody"><div class="sbody">${resrow}
  <div class="sec">Threats <span class="cnt">1</span></div>${threat}
  <div class="sec">Done by the AI <span class="cnt">5 areas · 14 actions</span></div>
  <div class="acard m" style="padding-left:12px;padding-right:10px">${done(DONE)}</div>${leftalone}</div>${fadeb}</div>
 <div class="foot2"><div class="btnp">Confirm &amp; end round</div><div class="row" style="gap:8px"><div class="btno grow">${I('hand',18)}Take over</div></div></div></div>`);

/* b12 hand-back */
const rx=(s,t,d,r='')=>`<div class="rx ${s?'s':''}"><div class="rb"></div><div class="rt"><div class="rn">${t}</div><div class="rd">${d}</div></div>${r}</div>`;
h+=R('ph','b12',bgi('r8-map-idle-phone.png',.6)+pwin(winh('steward','Round 30 reached','The AI hands your side back')+`<div class="winb"><div class="sbody">
 <div class="stat3"><div><b>13</b><span>rounds played</span></div><div><b>118</b><span>AI actions</span></div><div><b>9</b><span>your own orders</span></div></div>
 <div class="acard g"><div class="ct" style="font-size:14px">What the AI did</div><div class="cd">23 buildings · 18 units trained · 4 technologies · 2 pacts. Score 938 → 1,070.</div></div>
 <div class="sec">What next?</div>
 <div class="opt" style="padding:4px 10px">
  ${rx(1,'Let the AI play on','Same difficulty and character.','<div class="stepper" style="height:40px"><b style="width:36px;height:40px">−</b><span>10</span><b style="width:36px;height:40px">+</b></div>')}
  ${rx(0,'Switch to Selective','Pick areas yourself.')}
  ${rx(0,'Switch to Manual','Everything by hand.')}</div>
 <div class="btnp">Confirm</div>
 <div class="row" style="justify-content:center"><span class="link">${I('hist',16)}&nbsp;Open the digest history</span></div></div></div>`)+cl('t','left:150px;top:72px;width:210px;display:none',''));

/* b13 HUD Selective */
h+=R('ph','b13',`<div class="bgi" style="background-image:url(ref/r8-map-idle-phone.png)"></div>
 ${banP('<b>Autopilot</b> · 2 areas on',`Open`).replace('left:12px;right:12px','left:12px;width:262px')}
 ${cl('b','left:30px;top:690px;width:210px','END TURN stays the normal one. The strip shows how many areas are on')}`);
/* b14 Selective round report */
const rl=(ic,t,why,org)=>`<div class="dn"><div class="wi">${I(ic)}</div><div class="t"><div class="nm">${t}${org}</div><div class="rz">${why}</div></div></div>`;
h+=R('ph','b14',bgi('r8-map-idle-phone.png',.45)+`<div class="sheet2" style="top:300px"><div class="grab"></div>
 <div class="winh" style="border-bottom:1px solid rgba(227,194,126,.28);padding-top:6px"><span class="gold">${I('loop',24)}</span><div class="t"><h2>Round 46 report</h2><p>Autopilot · 2 areas on · 11 actions</p></div>${X}</div>
 <div class="sbody" style="padding:10px 14px"><div class="acard m" style="padding-left:12px;padding-right:10px">
  ${rl('workers','12 farmers harvested','Workers · harvest on','<span class="org s">Autopilot</span>')}
  ${rl('workers','3 lumber camps built','Workers · build on','<span class="org s">Autopilot</span>')}
  ${rl('book','Archery started','Research · recommended path','<span class="org s">Autopilot</span>')}
  ${rl('market','Market built in Northgate','Ordered by you','<span class="org u">You</span>')}</div>
  <div class="btnp">OK</div></div></div>`);
/* b15 HUD Manual */
h+=R('ph','b15',`<div class="bgi" style="background-image:url(ref/r8-map-idle-phone.png)"></div>
 ${cl('b','left:20px;top:640px;width:240px','Manual: the HUD is exactly as it is today. No banner, plain END TURN')}`);

/* b16 history */
const hr=(c,r,t,d,sel='')=>`<div class="hrow ${c} ${sel}"><div class="rn2"><span>Round</span><b>${r}</b></div><div class="t"><div class="nm">${t}</div><div class="ds">${d}</div></div><div class="chev" style="width:30px">${I('chev',20,2)}</div></div>`;
h+=R('ph','b16',bgi('01-hub-3d-phone.png',0)+pwin(winh('hist','Round digests','Full autopilot · last 30 rounds','',bk)+`<div class="winb"><div class="sbody">
 <div class="chips2"><span class="s">All</span><span>Fights</span><span>My orders</span></div>
 <div class="strip" style="border-color:rgba(255,255,255,.14);background:rgba(255,255,255,.04)"><b>12 rounds · 118 AI actions · 9 yours</b></div>
 ${hr('w','16','14 actions · 2 fights','Peace with Rival 1')}
 ${hr('','15','12 actions · all quiet','AI + 1 order by You',' sel')}
 ${hr('r','14','10 actions · city attacked','Northgate held')}
 ${hr('','13','8 actions','AI only')}
 ${hr('g','12','9 actions · era reached','Era II')}
 ${hr('','11','6 actions','AI only')}
 ${hr('','10','7 actions','AI + 2 orders by You')}</div>${fadeb}</div>`));
/* b17 past digest */
h+=R('ph','b17',bgi('01-hub-3d-phone.png',0)+pwin(winh('hist','Round 15 digest','Past round · read only','',bk)+`<div class="winb"><div class="sbody">${resrow}
 <div class="sec">Your orders <span class="cnt">1 · always first</span></div>
 <div class="acard b" style="padding-left:12px"><div class="dn"><div class="wi">${I('market')}</div><div class="t"><div class="nm">Market built in Northgate<span class="org u">You</span></div><div class="rz">Ordered by hand. The AI left it alone.</div></div></div></div>
 <div class="sec">Done by the AI <span class="cnt">12 actions</span></div>
 <div class="acard m" style="padding-left:12px">${done(DONE,'<span class="org s">AI</span>')}</div></div>${fadeb}</div><div class="foot2" style="padding:10px 14px"><div class="row" style="gap:8px"><div class="btng grow">${I('back',18)}Round 14</div><div class="btng grow">Round 16${I('chev',18)}</div></div></div>`));

/* ===== desktop ===== */
h+=R('fr','b18',bgi('01-hub-3d-desktop.png',0)+`<div class="win abs" style="left:360px;top:12px;width:560px;height:696px">
 ${winh('loop','Autopilot','Round 17 · Full · AI plays')}<div class="winb">${fullBody()}</div></div>
 ${cl('r','left:150px;top:150px;width:200px','Same 560 px modal as today’s hub')}`);
h+=R('fr','b19',bgi('r8-map-idle-desktop.png',.45)+`<div class="win abs" style="left:170px;top:14px;width:940px;height:692px">
 <div class="winh"><span class="gold">${I('steward',24)}</span><div class="t"><h2>Round 17 digest</h2><p>What the AI did · Hard · Strategist · 14 actions in 5 areas</p></div>${X}</div>
 <div class="winb"><div class="desk-cols" style="padding:12px 16px 8px"><div>${resrow}
   <div class="sec">Threats <span class="cnt">1</span></div>${threat}${leftalone}</div>
  <div><div class="sec">Done by the AI</div><div class="acard m" style="padding-left:12px;padding-right:10px">${done(DONE)}</div></div></div></div>
 <div class="desk-foot"><div class="btnp grow" style="max-width:300px">Confirm &amp; end round</div><div class="btno" style="flex:none">${I('hand',18)}Take over</div><span class="grow"></span><span class="xs muted">Esc closes · the round is not ended</span></div></div>`);
const patchD=`<div class="patch" style="left:1168px;top:612px;width:112px;height:108px;border-radius:50px;background-image:url(ref/r8-map-idle-desktop.png);background-size:1280px 720px;background-position:-1040px -612px;filter:blur(1.5px)"></div>`;
h+=R('fr','b20',`<div class="bgi" style="background-image:url(ref/r8-map-idle-desktop.png)"></div>${patchD}
 ${ETB('Review &amp; end round','Round 17 · digest first','').replace('%S','left:1030px;top:646px;width:236px;height:58px')}
 <div class="banner" style="left:440px;top:664px;width:420px"><span class="dotg"></span><span>${banFull}</span><span class="pz">${tk}</span></div>
 ${cl('b','left:960px;top:596px;width:240px','END TURN keeps its place. In Full mode it opens the digest first')}
 ${cl('b','left:470px;top:610px;width:300px','Banner: text opens the last digest, “Take over” opens the choice (screen 10)')}`);
h+=R('fr','b21',bgi('01-hub-3d-desktop.png',0)+HUB_FULL.replace('left:12px;right:12px;top:12px;bottom:12px','left:360px;top:12px;width:560px;height:696px')+shade(.55)+`<div class="win abs" style="left:380px;top:60px;width:520px">
 ${winh('target','AI difficulty','For your side while the AI plays')}<div class="winb"><div class="sbody" style="padding:10px;gap:8px">${LV.map((l,i)=>lvl(l,i===3,i===3)).join('')}<div class="note info">${I('info',16)}<span>“Very hard” has a head start and is not offered for your own side.</span></div></div></div></div>`);

document.getElementById('root').innerHTML=h;
