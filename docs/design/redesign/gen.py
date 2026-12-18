RES=[("🌲","640","+18",1),("⛰","210","+4",1),("⚒","95","−3",0),("🌾","380","+11",1)]
def res(show_net=True):
    return ''.join(f'<div class="rv"><b>{i} {v}</b>'+(f'<i class="{"up" if u else "dn"}">{n}</i>' if show_net else '')+'</div>' for i,v,n,u in RES)
def top(left='',right=''): return f'<div class="rtop">{left}{res()}<span style="flex:1"></span>{right}</div>'
ERA='<span class="pl g" style="padding:0 9px">Ⅰ Antiquity</span>'
def ph(id,label,inner): return f'<div class="col" id="{id}"><div class="muted sm">{label}</div><div class="ph">{inner}</div></div>'
def dk(id,label,inner): return f'<div class="col" id="{id}"><div class="muted sm">{label}</div><div class="dk">{inner}</div></div>'
def tab(i,l,on=False,dot=None): return f'<div class="tab{" on" if on else ""}"><span class="i">{i}</span>{l}'+(f'<span class="bd">{dot}</span>' if dot else '')+'</div>'
def endc(dot=None): return f'<div class="endc">END<b>R12</b>'+(f'<span class="bd">{dot}</span>' if dot else '')+'</div>'
def endsmall(dot=None): return f'<div class="endc ab" style="right:14px;bottom:18px">END<b>R12</b>'+(f'<span class="bd">{dot}</span>' if dot else '')+'</div>'
def mini(x,y): return f'<div class="mini" style="left:{x}px;top:{y}px"></div>'
def tip(text,bottom): return f'<div class="strip ab" style="left:10px;right:10px;bottom:{bottom}px"><span>💡</span><span>{text}</span><span class="gold" style="margin-left:auto">›</span></div>'
# ---------- research body (shared)
def research_body(top_y=58):
    return (f'<div class="seg2" style="margin-top:0"><span class="on">Research</span><span>Mastery</span></div>'
    '<div class="row" style="padding:6px 14px;gap:8px"><span class="pl">☰ All ▾</span><span class="pl g" style="flex:1;overflow:hidden">★ Bronze weapons</span><span class="pl">⚙ Auto</span></div>'
    '<div style="padding:4px 14px"><div class="row sp xs muted"><span>Ⅰ Antiquity → Ⅱ</span><span>0 % of 60 %</span></div><div class="bar" style="margin-top:4px"><i style="width:0%"></i></div></div>'
    '<div class="warn xs" style="padding:6px 14px">🔒 Build a Library with an architect to start research</div>'
    '<div style="padding:6px 14px;display:flex;gap:10px;overflow:hidden"><div class="col"><div class="tech">🛠 Tools<small>open</small></div><div class="tech">✍ Writing<small>needs a library</small></div></div>'
    '<div class="col"><div class="tech on">🎖 Bronze weapons<small>needs a library · ★</small></div><div class="tech">➕ Mathematics<small>Writing</small></div></div><div class="col"><div class="tech">⚕ Medicine<small>Writing</small></div></div></div>'
    '<div class="shx" style="padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:17px">🎖 Bronze weapons</b><span class="muted xs">Ⅰ · Land military</span></div>'
    '<div class="sm muted" style="margin:4px 0 6px">Soldiers +15 % attack.</div><div class="row sm" style="gap:14px"><span>🌲 60</span><span>⛰ 40</span><span>⚒ 30</span><span>⌛ 5 rounds</span></div>'
    '<div class="btn" style="width:100%;margin-top:8px;opacity:.55">▶ Research · 5 R</div></div>')
def page(head,body): return f'<div class="pg"><div class="pgh">{head}<span class="x">✕</span></div>{body}</div>'
UNITS=[("🧑‍🌾","Farmer","50 🌾"),("🪓","Lumberjack","40 🌾"),("⛏","Miner","60 🌾"),("🎖","Commander","70 🌾"),("📐","Architect","55 🌾"),("🧳","Settler","100 🌾")]
def units(n=6): return '<div class="row" style="gap:8px;overflow:hidden">'+''.join(f'<div class="un"><span class="i">{i}</span><b>{l}</b><div class="muted">{c}</div></div>' for i,l,c in UNITS[:n])+'</div>'

# ================= A  bottom bar =================
A1=ph('a1','A1 · Map: a slim top, a bottom bar with five doors, END TURN in the middle. Nothing moves.',
  top('',ERA)+mini(10,60)+tip('Choose your first research',76)+
  '<div class="tabbar">'+tab('🏛','Empire')+tab('🔬','Research',dot='!')+f'<div style="margin-bottom:0">{endc("2")}</div>'+tab('🤝','Diplomacy')+tab('☰','More')+'</div>')
def grp(name,n,rows=None,open=False):
    h=f'<div class="grp row sp"><span>{name}</span><span class="muted">{"▾" if not open else "▴"} {n}</span></div>'
    if not rows: return h
    return h+''.join(f'<div class="li"><span class="i">{i}</span>{t}<small>{s}</small></div>' for i,t,s in rows)
A2=ph('a2','A2 · “More”: every menu entry, in five folded groups (the first one open)',
  '<div class="ab" style="inset:0;background:rgba(6,9,14,.55)"></div><div class="shx" style="top:60px"><div class="gr"></div><div class="row sp"><h2>More</h2><span class="muted">✕</span></div>'
  +grp('Play',6,[("🤖","Autopilot","Manual ›"),("🎚","AI difficulty","Easy ›"),("🛡","Defence view","off"),("📍","Go to…","city · settler · rival"),("🌍","World map",""),("📜","Round report","quiet")],True)
  +grp('Game',6)+grp('Players',3)+grp('View',2)+grp('Help',2)
  +'<div class="muted xs" style="margin-top:12px">Game: save, load, quick save, last autosave, new game, main menu · Players: multiplayer setup, manage players, switch player · View: 3D map, recording · Help: first steps 3/7, how to play</div></div>'
  +'<div class="tabbar">'+tab('🏛','Empire')+tab('🔬','Research')+f'<div>{endc()}</div>'+tab('🤝','Diplomacy')+tab('☰','More',True)+'</div>')
A3=ph('a3','A3 · A window is a page: one header, one close, segments, ONE row of controls, then the tree',
  page('<span class="gold" style="font-size:20px">‹</span><h2>Research</h2><span class="pl g" style="margin-left:6px">Ⅰ Antiquity ▾</span>',research_body()))
A4=ph('a4','A4 · A selected city: a peek card with the actions; info and building are one tap away (hammers only in Build mode)',
  top('',ERA)+'<div class="shx" style="bottom:68px;padding-bottom:10px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">Greywood <span class="muted sm">Village · Lv 1</span></b><span class="muted">✕</span></div>'
  '<div class="bar g" style="margin:6px 0 8px"><i style="width:100%"></i></div>'+units(5)+
  '<div class="row" style="gap:8px;margin-top:10px"><span class="pl g">🔨 Build</span><span class="pl">ⓘ Info</span><span class="pl">⚙ Upgrade</span><span class="pl">⋯</span></div></div>'
  '<div class="tabbar">'+tab('🏛','Empire')+tab('🔬','Research',dot='!')+f'<div>{endc("2")}</div>'+tab('🤝','Diplomacy')+tab('☰','More')+'</div>')
rail=lambda on='': '<div class="ab" style="left:0;top:50px;bottom:0;width:78px;background:rgba(14,20,29,.97);border-right:1px solid var(--rim);display:flex;flex-direction:column;gap:6px;padding:10px 6px">'+''.join(f'<div class="tab{" on" if n==on else ""}" style="width:auto;padding:8px 0;border-radius:10px;{"background:rgba(227,194,126,.12)" if n==on else ""}"><span class="i">{i}</span>{n}</div>' for i,n in [('🏛','Empire'),('🔬','Research'),('🤝','Diplomacy'),('🤖','Autopilot'),('☰','More')])+'</div>'
A5=dk('a5','A5 · Desktop: the same five doors as a left rail (shortcuts R, D, S, A); info docks on the right',
  top('<span class="gold" style="font-weight:700;margin:0 12px 0 4px">STRATEGY TOWN</span>','<span class="pl">Round 12</span>&nbsp;'+ERA+'&nbsp;<span class="pl">👤 Player</span>')+rail('More')+
  '<div class="cardx ab" style="left:90px;top:60px;width:270px;padding:6px 0"><div class="grp" style="margin:6px 14px">Play</div>'
  +''.join(f'<div class="cmd"><span>{i}</span>{t}<kbd>{k}</kbd></div>' for i,t,k in [("🤖","Autopilot · Manual","A"),("🛡","Defence view","T"),("📍","Go to city","C"),("🌍","World map","M"),("📜","Round report","P")])
  +'<div class="grp" style="margin:8px 14px 2px">Game ▾ 6 · Players ▾ 3 · View ▾ 2 · Help ▾ 2</div></div>'
  '<div class="cardx ab" style="right:14px;top:62px;width:290px"><b style="font-size:17px">Greywood</b> <span class="muted sm">Village · Lv 1</span><div class="bar g" style="margin:6px 0 8px"><i style="width:100%"></i></div>'+units(3)+'<div class="row" style="gap:8px;margin-top:8px"><span class="pl g">🔨 Build</span><span class="pl">ⓘ Info</span></div></div>'
  '<div class="strip ab" style="left:98px;bottom:16px;width:300px"><span>💡</span>Choose your first research<span class="gold" style="margin-left:auto">›</span></div>'
  '<div class="endc ab" style="right:20px;bottom:18px">END<b>R12</b><span class="bd">2</span></div>')

# ================= B  hub tiles =================
def tiles(cols=2):
    T=[("🔬","Research","Bronze weapons · needs library",True),("🤝","Diplomacy","1 rival · peace",False),("🏛","Empire","Score #1 of 2 · stats",False),("🤖","Autopilot","Manual",False),
       ("🎖","Eras & mastery","Ⅰ Antiquity · 0 % to Ⅱ",False),("📜","Round report","Quiet round",False),("🛡","Defence view","Off",False),("🌍","World map","Go to city · rival",False),
       ("💾","Save & load","Last autosave 4 min ago",False),("👥","Players","Multiplayer · switch",False),("⚙","Settings","3D map · AI level · recording",False),("🧭","Help","First steps 3/7 · How to play",True)]
    return f'<div class="tgrid" style="grid-template-columns:repeat({cols},1fr)">'+''.join(f'<div class="tile"><span class="i">{i}</span><b>{t}</b><small>{s}</small>'+('<span class="bd"></span>' if d else '')+'</div>' for i,t,s,d in T)+'</div>'
hubbtn=lambda x,y: f'<div class="ab" style="left:{x}px;top:{y}px;width:46px;height:46px;border-radius:14px;background:rgba(14,20,29,.96);border:2px solid var(--gold);display:flex;align-items:center;justify-content:center;font-size:22px">▦<span class="bd ab" style="top:-5px;right:-5px;position:absolute;min-width:18px;height:18px;border-radius:9px;background:var(--gold);color:#241A08;font-size:11px;font-weight:800;display:flex;align-items:center;justify-content:center">2</span></div>'
B1=ph('b1','B1 · Map: only resources, one Hub button and END TURN. The Hub shows a dot when something needs you.',
  top('',ERA)+hubbtn(10,62)+mini(66,60)+tip('Choose your first research',112)+endsmall('2'))
B2=ph('b2','B2 · The Hub: tiles with a live status line, search on top. Every function is one tile or one search away.',
  '<div class="pg"><div class="pgh"><h2>Hub</h2><span class="x">✕</span></div><div style="padding:10px 12px"><div class="srch">🔍 Search a function…</div><div style="height:10px"></div>'+tiles()+'</div></div>')
B3=ph('b3','B3 · A tile opens a page; the header shows where you are (Hub › Research), one back button',
  page('<span class="gold" style="font-size:20px">‹</span><div><div class="muted xs">Hub</div><h2 style="font-size:19px">Research</h2></div><span class="pl g" style="margin-left:6px">Ⅰ Antiquity ▾</span>',research_body()))
B4=ph('b4','B4 · A selected city: one card with three tabs (Train · Build · Info), only one is open at a time',
  top('',ERA)+hubbtn(10,62)+'<div class="shx" style="padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">Greywood <span class="muted sm">Village · Lv 1</span></b><span class="muted">✕</span></div>'
  '<div class="seg2" style="padding:8px 0 8px"><span class="on">Train</span><span>Build</span><span>Info</span></div>'
  '<div class="tgrid" style="grid-template-columns:repeat(3,1fr)">'+''.join(f'<div class="un" style="width:auto"><span class="i">{i}</span><b>{l}</b><div class="muted">{c}</div></div>' for i,l,c in UNITS)+'</div></div>'+endsmall('2').replace('bottom:18px','bottom:320px'))
B5=dk('b5','B5 · Desktop: the Hub is a left drawer (key H) with the same tiles in one column; the map stays visible',
  top('<span class="gold" style="font-weight:700;margin:0 12px 0 4px">STRATEGY TOWN</span>','<span class="pl">Round 12</span>&nbsp;'+ERA+'&nbsp;<span class="pl">👤 Player</span>')+
  '<div class="ab" style="left:0;top:50px;bottom:0;width:330px;background:rgba(14,20,29,.97);border-right:1px solid var(--rim);padding:12px"><div class="srch" style="margin-bottom:10px">🔍 Search a function…  <kbd style="margin-left:auto;font:12px monospace">Ctrl K</kbd></div>'+tiles(2)+'</div>'
  '<div class="cardx ab" style="left:380px;right:380px;bottom:16px"><div class="row sp"><b style="font-size:17px">Greywood <span class="muted sm">Village · Lv 1</span></b><span class="muted">✕</span></div><div class="seg2" style="padding:6px 0"><span class="on">Train</span><span>Build</span><span>Info</span></div>'+units(6)+'</div>'
  '<div class="endc ab" style="right:20px;bottom:18px">END<b>R12</b><span class="bd">2</span></div>')

# ================= C  palette + attention strip + quick bar =================
qb=lambda items: '<div class="ab" style="right:8px;top:150px;display:flex;flex-direction:column;gap:8px">'+''.join(f'<div class="hm" style="position:relative;width:44px;height:44px;border-radius:14px;font-size:20px;border-color:{"var(--gold)" if g else "var(--rim)"}">{i}</div>' for i,g in items)+'</div>'
C1=ph('c1','C1 · Map: an attention strip says what needs you (tips, alerts, first steps in ONE place), a quick bar you set up, search at the top left',
  top('<span class="pl" style="height:34px;width:34px;padding:0;justify-content:center;margin-right:4px">🔍</span>',ERA)+
  '<div class="strip ab" style="left:10px;right:10px;top:58px"><span>💡</span><span>Choose your first research</span><span class="muted xs" style="margin-left:auto">1 / 3</span><span class="gold">›</span></div>'
  +mini(10,104)+qb([('🔬',1),('🤝',0),('🛡',0),('＋',0)])+endsmall('2'))
C2=ph('c2','C2 · Search / palette: favourites you starred, recent, then ALL functions in folded groups. Type to filter.',
  '<div class="pg"><div class="pgh"><div class="srch" style="flex:1">🔍 Type a function…</div><span class="x">✕</span></div><div style="padding:6px 14px">'
  '<div class="grp">Favourites ★</div><div class="row" style="flex-wrap:wrap;gap:8px"><span class="pl g">🔬 Research</span><span class="pl g">🤝 Diplomacy</span><span class="pl g">🛡 Defence view</span><span class="pl g">🤖 Autopilot</span><span class="pl g">💾 Quick save</span></div>'
  '<div class="grp">Recent</div><div class="li"><span class="i">🏛</span>Statistics<small>☆</small></div><div class="li"><span class="i">📜</span>Round report<small>☆</small></div><div class="li"><span class="i">🎖</span>Military mastery<small>☆</small></div>'
  '<div class="grp">All functions</div><div class="li"><span class="i">🎮</span>Play<small>Research · Diplomacy · Empire · Autopilot · Eras · Report · Go to · World map ▾ 9</small></div>'
  '<div class="li"><span class="i">💾</span>Game<small>Save · Load · Quick · Autosave · New · Main menu ▾ 6</small></div><div class="li"><span class="i">👥</span>Players<small>Multiplayer · Manage · Switch ▾ 3</small></div>'
  '<div class="li"><span class="i">⚙</span>Settings<small>3D map · AI level · Recording ▾ 3</small></div><div class="li"><span class="i">🧭</span>Help<small>First steps · How to play ▾ 2</small></div></div></div>')
C3=ph('c3','C3 · A window is a page too; ★ pins it to the quick bar, ⋯ holds the rare things (filter, autopilot switch)',
  page('<span class="gold" style="font-size:20px">‹</span><h2>Research</h2><span class="pl g" style="margin-left:6px">Ⅰ Antiquity ▾</span><span class="star" style="margin-left:auto;font-size:20px">★</span><span class="muted" style="font-size:20px">⋯</span>',research_body()).replace('<span class="x">✕</span>',''))
C4=ph('c4','C4 · A selected city: the 3 best next actions as big buttons; “All actions” opens the full list for power users',
  top('<span class="pl" style="height:34px;width:34px;padding:0;justify-content:center;margin-right:4px">🔍</span>',ERA)+qb([('🔬',1),('🤝',0),('🛡',0),('＋',0)])+
  '<div class="shx" style="padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">Greywood <span class="muted sm">Village · Lv 1</span></b><span class="muted">✕</span></div>'
  '<div class="grp">Suggested now</div><div class="row" style="gap:8px"><div class="un" style="flex:1;width:auto;border-color:var(--gold)"><span class="i">🧑‍🌾</span><b>Farmer</b><div class="muted">food is −1</div></div><div class="un" style="flex:1;width:auto;border-color:var(--gold)"><span class="i">🪓</span><b>Lumberjack</b><div class="muted">no wood yet</div></div><div class="un" style="flex:1;width:auto;border-color:var(--gold)"><span class="i">📚</span><b>Library</b><div class="muted">unlocks research</div></div></div>'
  '<div class="row" style="gap:8px;margin-top:10px"><span class="pl g">All actions ▾ 14</span><span class="pl">ⓘ Info</span><span class="pl">🔨 Build mode</span></div></div>'+endsmall('2').replace('bottom:18px','bottom:296px'))
C5=dk('c5','C5 · Desktop: Ctrl K opens the palette with every function and its key; the quick bar sits top right with keys',
  top('<span class="pl" style="height:34px;width:230px;color:var(--muted);margin-right:8px">🔍 Search · Ctrl K</span>','<span class="pl g">🔬 R</span>&nbsp;<span class="pl">🤝 D</span>&nbsp;<span class="pl">🛡 T</span>&nbsp;<span class="pl">＋</span>&nbsp;'+ERA)+
  '<div class="strip ab" style="left:14px;top:60px;width:340px"><span>💡</span>Choose your first research<span class="muted xs" style="margin-left:auto">1 / 3</span><span class="gold">›</span></div>'
  '<div class="cardx ab" style="left:390px;top:90px;width:500px;padding:0"><div class="srch" style="border-radius:14px 14px 0 0;height:46px">🔍 res<span style="width:1px;height:20px;background:var(--gold)"></span></div>'
  +''.join(f'<div class="cmd"><span>{i}</span>{t}<kbd>{k}</kbd></div>' for i,t,k in [("🔬","Research","R"),("🤖","Research autopilot · off",""),("🎖","Mastery (military)","M"),("↩","Restore last autosave","")])
  +'<div class="muted xs" style="padding:8px 12px">↑↓ choose · Enter open · ★ pin to the quick bar</div></div>'
  '<div class="endc ab" style="right:20px;bottom:18px">END<b>R12</b><span class="bd">2</span></div>')

MAP=[("Resource numbers, income statement","top strip (tap)","top strip (tap)","top strip (tap)"),
("Research chip and flask button","Research tab","Hub › Research","quick bar · palette · R"),
("Era dropdown, “Compare eras”, mastery","Empire tab › Eras · Research › Mastery","Hub › Eras & mastery","palette · Empire page"),
("Rank chip, players panel, full statistics","Empire tab","Hub › Empire","palette · top strip rank"),
("Autopilot chip and its menu","pill appears when not Manual · More › Play","Hub › Autopilot (shows the mode)","quick bar · palette · strip"),
("Diplomacy button","Diplomacy tab","Hub › Diplomacy","quick bar · D"),
("Defence view (shield)","More › Play","Hub › Defence view","quick bar · T"),
("Jump to city, settler, rival capital","More › Play › Go to…","Hub › World map","palette · C"),
("Round report (history chip)","More › Play · badge on Empire","Hub › Round report","attention strip"),
("End turn and the idle counter","centre of the bar, badge","bottom right, badge","bottom right, badge"),
("Minimap, world map, zoom","minimap (tap = world map) · pinch","Hub › World map · pinch","minimap · pinch · +/− on desktop"),
("Menu: save, load, quick save, last autosave, new game, main menu","More › Game","Hub › Save & load","palette › Game"),
("Multiplayer setup, manage players, switch player","More › Players","Hub › Players","palette › Players"),
("3D map, recording, AI difficulty","More › View · More › Play","Hub › Settings","palette › Settings"),
("First steps, how to play","More › Help","Hub › Help","attention strip · palette"),
("Tips, hints, the “New” note, idle badge","one tip strip above the bar","one tip strip + Hub dot","ONE attention strip"),
("City and unit panel, details, settings","peek card, Build / Info / Upgrade chips","card with Train · Build · Info tabs","suggested actions + All actions"),
("Hammer icons on every city tile","only in Build mode","only in the Build tab","only in Build mode")]
def table():
    return '<table class="fm"><tr><th>Function today</th><th>A · Bottom bar</th><th>B · Hub</th><th>C · Palette</th></tr>'+''.join(f'<tr><td>{a}</td><td>{b}</td><td>{c}</td><td>{d}</td></tr>' for a,b,c,d in MAP)+'</table>'
def sec(t,c,items): return f'<h1 class="t">{t}</h1><div class="cap">{c}</div><div class="wrap">'+''.join(items)+'</div>'
html=f'''<!doctype html><meta charset=utf-8><link rel=stylesheet href=style.css><link rel=stylesheet href=redesign.css>
<body style="padding:20px"><h1 style="font:600 28px Georgia,serif;color:#E3C27E;margin:0">Menu and interface redesign: three variants</h1>
<div class="muted sm" style="margin:6px 0 4px;max-width:1200px">Rule for all three: no function is lost. Every function of today has a place (table at the end). The map keeps the same real look; numbers are example values from round 12. What changes is where things live: one door per thing, nothing that moves, help in one place, and the rare things one step deeper.</div>
{sec("Variant A · Bottom bar (five doors, END TURN in the middle)","Like a phone app: Empire, Research, Diplomacy, More and the round button always sit in the same place. Familiar, one thumb, nothing jumps.",[A1,A2,A3,A4,A5])}
{sec("Variant B · Hub with tiles (one button opens everything)","The map is almost empty: resources, one Hub button, END TURN. The Hub is a page of tiles that show live status (so icons never need guessing) and has a search.",[B1,B2,B3,B4,B5])}
{sec("Variant C · Search and favourites (built for power users)","Every function is in a palette with search and stars; you choose which three or four sit on the map as a quick bar. One attention strip replaces tips, alerts and first steps.",[C1,C2,C3,C4,C5])}
<h1 class="t">Where every function goes</h1>{table()}</body>'''
open('screens.html','w').write(html)
open('FUNCTIONS.md','w').write('# Where every function goes\n\n| Function today | A · Bottom bar | B · Hub | C · Palette |\n|---|---|---|---|\n'+''.join(f'| {a} | {b} | {c} | {d} |\n' for a,b,c,d in MAP))
