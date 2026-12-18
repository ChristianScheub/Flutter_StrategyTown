from gen2 import *
import json
research_body2=lambda: research_body().replace('<div class="btn" style="width:100%;margin-top:8px;opacity:.55">▶ Research · 5 R</div>','<div class="btn" style="width:100%;margin-top:8px;min-height:46px;opacity:.6">▶ Research · 5 R</div><div class="warn xs" style="margin-top:6px">Needs a Library first · <span class="gold">Show me how ›</span></div>')
def tip2(text,bottom): return f'<div class="strip ab" style="left:10px;right:10px;bottom:{bottom}px"><span>💡</span><span>{text}</span><span class="gold" style="margin-left:auto">›</span><span class="x2">✕</span></div>'
def tiles2(items,cols=2):
    return f'<div class="tgrid" style="grid-template-columns:repeat({cols},1fr)">'+''.join(f'<div class="tile" style="min-height:78px"><span class="i">{i}</span><b>{t}</b><small>{s}</small>'+(f'<span class="bd" style="width:auto;min-width:18px;height:18px;border-radius:9px;padding:0 5px;font-size:11px;font-weight:800;color:#241A08;display:flex;align-items:center;justify-content:center">{b}</span>' if b else '')+'</div>' for i,t,s,b in items)+'</div>'
HUB_ALL=[("🔬","Research","Bronze weapons · needs library","1"),("🤝","Diplomacy","1 rival · peace",""),("🏛","Empire","Score #1 of 2",""),("🤖","Autopilot","Manual",""),
 ("🎖","Eras & mastery","Ⅰ Antiquity · 0 % to Ⅱ",""),("📜","Round report","Quiet round",""),("🛡","Defence view","Off",""),("🌍","World map","Go to city · rival",""),
 ("💾","Save & load","Autosave 4 min ago",""),("👥","Players","Multiplayer · switch",""),("⚙","Settings","3D map · AI level · recording",""),("🧭","Help","First steps 3 of 7",""+"3")]
MORE=[("🤖","Autopilot","Manual",""),("🛡","Defence view","Off",""),("🌍","World map","Go to city · rival",""),("💾","Save & load","Autosave 4 min ago",""),("👥","Players","Multiplayer · switch",""),("⚙","Settings","3D map · AI level",""),("🧭","Help","First steps 3 of 7","3"),("📜","Round report","Quiet round","")]
favs=lambda items:'<div class="grp">Favourites ★ <span class="muted" style="text-transform:none;letter-spacing:0">(you choose)</span></div><div class="row" style="gap:8px;flex-wrap:wrap">'+''.join(f'<span class="pl g" style="height:36px">{i} {t}</span>' for i,t in items)+'</div>'
# ---------- A (revised)
def Abar2(on=None,research_badge='1',end_badge='2'):
    return '<div class="tabbar">'+tab('🏛','Empire',on=='Empire')+tab('🔬','Research',on=='Research',dot=research_badge)+f'<div>{endc(end_badge)}</div>'+tab('🤝','Diplomacy',on=='Diplomacy')+tab('☰','More',on=='More')+'</div>'
def Apage2(title,body,on,back=None,extra=''):
    b=f'<span class="gold" style="font-size:20px">‹ {back}</span>' if back else ''
    return f'<div class="ab" style="left:0;right:0;top:0;bottom:72px;background:var(--solid)"><div class="pgh">{b}<h2>{title}</h2>{extra}<span class="x">✕</span></div>{body}</div>'+Abar2(on)
def tools(): return '<div class="toolp" style="top:62px">🤖 Manual</div><div class="toolp" style="top:110px">🛡 Defence</div>'
def Acard(inner,h=None): return f'<div class="shx" style="bottom:72px;padding-bottom:12px"><div class="gr"></div>{inner}</div>'
a_map=P('Map: slim top, two labelled tools on the right, bar with five doors. END TURN sits inside the bar and never moves.',top('',ERA)+mini(10,60)+tools()+tip2('Choose your first research',82)+Abar2())
a_settler=P('1 · Settler selected: one big button; the card ends above the bar, nothing overlaps.',top('',ERA)+marker()+Acard('<div class="row sp"><b style="font-size:18px">Settler <span class="muted sm">50/50 · 2 moves</span></b><span class="muted">✕</span></div><div class="row" style="gap:8px;margin-top:10px"><div class="btn pri" style="flex:1;min-height:50px">🏛 Found city</div><div class="btn" style="min-height:50px">📍 Send to…</div></div>')+Abar2(research_badge='1'))
a_city=P('2 · City founded: Train row; Build, Info, Upgrade are labelled chips (48 px).',top('',ERA)+Acard('<div class="row sp"><b style="font-size:18px">Greywood <span class="muted sm">Village · Lv 1</span></b><span class="muted">✕</span></div><div class="bar g" style="margin:6px 0 8px"><i style="width:100%"></i></div>'+units(5)+'<div class="row" style="gap:8px;margin-top:10px"><span class="pl g" style="height:40px">🔨 Build</span><span class="pl" style="height:40px">ⓘ Info</span><span class="pl" style="height:40px">⚙ Upgrade</span><span class="pl" style="height:40px">⋯</span></div>')+Abar2())
a_build=P('3 · Build mode: building list; hammers appear only now.',top('',ERA)+hammers()+Acard('<div class="row sp"><b style="font-size:17px">Build in Greywood</b><span class="pl g">✓ Done</span></div><div class="muted xs" style="margin:4px 0 8px">Pick a building, then a 🔨 tile.</div>'+buildrow())+Abar2())
a_report=P('4 · END TURN: the round report is a sheet above the bar.',top('',ERA)+report_card(72)+Abar2())
a_empire=P('Empire tab (top level: ✕ returns to the map, no ‹).',top('',ERA)+Apage2('Empire',empire_body(),'Empire'))
a_research=P('Research tab: the reason for the disabled button is written next to it.',top('',ERA)+Apage2('Research',research_body2(),'Research',extra='<span class="pl g" style="margin-left:6px">Ⅰ Antiquity ▾</span>'))
a_diplo=P('Diplomacy tab: one card per rival.',top('',ERA)+Apage2('Diplomacy',diplo_body(),'Diplomacy'))
a_auto=P('One tap on “🤖 Manual” on the map opens the Autopilot (✕ returns to the map).',top('',ERA)+Apage2('Autopilot',auto_body(),None))
a_morefull=P('More = a flat tile page with status, search and quick actions. No folded groups.',top('',ERA)+'<div class="ab" style="inset:0;background:rgba(6,9,14,.55)"></div><div class="shx" style="top:56px;bottom:72px;border-radius:22px 22px 0 0"><div class="gr"></div><div class="row sp"><h2>More</h2><span class="muted">✕</span></div><div class="srch" style="margin:8px 0">🔍 Search a function…</div><div class="row" style="gap:8px;flex-wrap:wrap;margin-bottom:10px"><span class="pl g" style="height:38px">⚡ Quick save</span><span class="pl" style="height:38px">📍 Go to city</span><span class="pl" style="height:38px">♻ Last autosave</span></div>'+tiles2(MORE)+'</div>'+Abar2('More'))
a_save=P('More › Save & load: leaving the game is separated and asks first.',top('',ERA)+Apage2('Save & load','<div style="padding:6px 14px">'+row('💾','Save game')+row('📂','Load game')+row('⚡','Quick save')+row('♻','Load last autosave','4 min ago')+'<div class="dz">'+row('➕','New game…','asks first')+row('🏠','Main menu…','asks first')+'</div></div>','More',back='More'))
a_toast=P('Quick save done: a toast, back on the map.',top('',ERA)+mini(10,60)+tools()+toast('Game quick-saved',84)+Abar2())
# ---------- B (revised)
def Bbar(research_badge='1',end_badge='2'):
    return ('<div class="tabbar" style="justify-content:space-between;padding:0 12px"><div class="hubb">▦ Hub<span class="bd">3</span></div>'
      f'<div class="pinb">🔬 Research<span class="bd" style="position:absolute;top:-6px;right:-4px">{research_badge}</span></div>'+endc(end_badge)+'</div>')
def Bmap2(inner,bar=True): return top('',ERA)+inner+Bbar()
def Bpage2(title,body,extra=''):
    return f'<div class="ab" style="left:0;right:0;top:0;bottom:72px;background:var(--solid)"><div class="pgh"><span class="gold" style="font-size:18px;font-weight:700">‹ Hub</span><h2>{title}</h2>{extra}<span class="x">✕</span></div>{body}</div>'+Bbar()
def Bcard2(on,content,title='Greywood <span class="muted sm">Village · Lv 1</span>'):
    return (f'<div class="shx" style="bottom:72px;padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">{title}</b><span class="muted">✕</span></div>'
    +seg(['Train','Build','Info'],on).replace('class="seg2"','class="seg2" style="padding:8px 0"')+content+'</div>')
b_map=P('Map: resources, a bottom bar with Hub (labelled), one pinned shortcut and END TURN. The bar never moves.',Bmap2(mini(10,60)+'<div class="toolp" style="top:62px">🤖 Manual</div>'+tip2('Choose your first research',82)))
b_settler=P('1 · Settler selected: one big button, the card ends above the bar.',Bmap2(marker())+'<div class="shx" style="bottom:72px;padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">Settler <span class="muted sm">50/50 · 2 moves</span></b><span class="muted">✕</span></div><div class="row" style="gap:8px;margin-top:10px"><div class="btn pri" style="flex:1;min-height:50px">🏛 Found city</div><div class="btn" style="min-height:50px">📍 Send to…</div></div></div>')
b_city=P('2 · City founded: Train · Build · Info tabs (Train open), 3×2 targets.',Bmap2('')+Bcard2(0,tgrid(UNITS)))
b_build=P('3 · Build tab: hammers on the map only now.',Bmap2(hammers())+Bcard2(1,tgrid(BUILD)))
b_report=P('4 · END TURN: the round report is a sheet above the bar.',top('',ERA)+report_card(72)+Bbar())
b_hub=P('Hub: your favourites first, search, then tiles with status and counts (no dots).','<div class="ab" style="left:0;right:0;top:0;bottom:72px;background:var(--solid)"><div class="pgh"><h2>Hub</h2><span class="x">✕</span></div><div style="padding:10px 12px"><div class="srch">🔍 Search a function…</div>'+favs([("🔬","Research"),("🤝","Diplomacy"),("⚡","Quick save"),("🤖","Autopilot")])+'<div style="height:6px"></div>'+tiles2(HUB_ALL)+'</div></div>'+Bbar())
b_empire=P('‹ Hub goes up one level, ✕ returns to the map.',top('',ERA)+Bpage2('Empire',empire_body()))
b_diplo=P('Hub › Diplomacy.',top('',ERA)+Bpage2('Diplomacy',diplo_body()))
b_auto=P('Hub › Autopilot.',top('',ERA)+Bpage2('Autopilot',auto_body()))
b_save=P('Hub › Save & load: leaving the game is separated and asks first.',top('',ERA)+Bpage2('Save & load','<div style="padding:6px 14px">'+row('💾','Save game')+row('📂','Load game')+row('⚡','Quick save')+row('♻','Load last autosave','4 min ago')+'<div class="dz">'+row('➕','New game…','asks first')+row('🏠','Main menu…','asks first')+'</div></div>'))
b_toast=P('Quick save done: a toast, back on the map.',Bmap2(mini(10,60)+toast('Game quick-saved',84)))
flows3=[
('ga1','A · Flow 1: the first round','Found a city, train, build, end the round.',[('',a_settler),('tap Found city',a_city),('tap 🔨 Build',a_build),('tap END TURN',a_report)]),
('ga2','A · Flow 2: looking things up','Empire, Research, Diplomacy are tabs; the Autopilot is one tap on the map.',[('',a_empire),('tap Research',a_research),('tap Diplomacy',a_diplo),('tap 🤖 Manual on the map',a_auto)]),
('ga3','A · Flow 3: menu and saving','More is a flat tile page with search and quick actions.',[('',a_map),('tap More',a_morefull),('tap Save & load',a_save),('tap ⚡ Quick save',a_toast)]),
('gb1','B · Flow 1: the first round','Hub design with a fixed bottom bar: Hub, one pinned shortcut, END TURN.',[('',b_settler),('tap Found city',b_city),('tap Build tab',b_build),('tap END TURN',b_report)]),
('gb2','B · Flow 2: looking things up','Everything starts at the Hub; ‹ Hub goes up, ✕ goes to the map.',[('',b_hub),('tap Empire',b_empire),('‹ Hub › Diplomacy',b_diplo),('‹ Hub › Autopilot',b_auto)]),
('gb3','B · Flow 3: menu and saving','Favourites row gives Quick save in two taps.',[('',b_map),('tap ▦ Hub',b_hub),('tap Save & load',b_save),('tap ⚡ Quick save',b_toast)]),
]
CHG=[("Both reviewers","END TURN overlapped content and jumped in B","END TURN is now a fixed part of a 72 px bottom bar in A and B; cards and sheets end above it."),
("Both","Autopilot and Defence view were too deep (A)","A: two labelled tools on the map (🤖 Manual, 🛡 Defence). B: Autopilot as a tile, shortcut can be pinned."),
("Sonnet","Hub button top left, small, no label (B)","B: labelled “▦ Hub” in the bottom bar, thumb zone, plus one pinned shortcut (default Research)."),
("Both","Two different back models (‹ and ✕)","One rule: ‹ goes up one level (only on second-level pages), ✕ returns to the map. Tab pages have no ‹."),
("Both","Save was 3 taps in A; New game and Main menu sat next to Save","A: More is a flat tile page with quick actions (⚡ Quick save in 2 taps); B: Favourites row. “New game…” and “Main menu…” are separated and ask first."),
("Both","Targets and labels too small, dots without meaning","Tab labels 12 px, chips 40–50 px high, tile text brighter; dots replaced by counts."),
("Haiku","Disabled Research button without a reason","The reason is written next to it (“Needs a Library first · Show me how”)."),
("Haiku","Tip strip could not be dismissed","The tip strip has a ✕."),
("Sonnet","Tabs opened full pages with a ‹ and ✕ (A)","Tab pages keep the bar; no ‹; ✕ returns to the map."),
("Both","A and B are converging","A's More now shows B's tile page, B gets a bar like A: both reviewers recommended this hybrid (see the end).")]
chg='<table class="fm"><tr><th>Who</th><th>Finding</th><th>What changed</th></tr>'+''.join(f'<tr><td>{a}</td><td>{b}</td><td>{c}</td></tr>' for a,b,c in CHG)+'</table>'
html='<!doctype html><meta charset=utf-8><link rel=stylesheet href=style.css><link rel=stylesheet href=redesign.css><body style="padding:20px;background:#0a0e15"><h1 style="font:600 28px Georgia,serif;color:#E3C27E;margin:0">Variants A and B, revised after the expert review</h1><div class="cap2">Example values from round 12. Desktop keeps the left rail (A) and the left drawer (B) from the first round; the changes below apply to the phone.</div><h1 class="t">What changed after the review</h1>'+chg
html+=''.join(flow(*f) for f in flows3)+'</body>'
open('flows2.html','w').write(html)
