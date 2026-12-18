from gen import *   # helpers from the first round (top, tab, endc, tiles, hubbtn, units, grp, research_body, ERA ...)
import json
def seg(items,on=0): return '<div class="seg2">'+''.join(f'<span class="{"on" if i==on else ""}">{t}</span>' for i,t in enumerate(items))+'</div>'
def row(i,t,s='',gold=False):
    cls=' class="gold"' if gold else ''
    return f'<div class="li"><span class="i">{i}</span><span{cls}>{t}</span><small>{s}</small></div>'
def empire_body():
    return (seg(['Overview','Eras','Report','Stats'])+'<div style="padding:6px 14px">'
    '<div class="cardx" style="background:#18212f"><div class="row sp"><b style="font-size:17px">#1 of 2</b><span class="muted sm">100 points</span></div><div class="bar" style="margin:8px 0 4px"><i style="width:100%;background:var(--own)"></i></div><div class="muted xs">You 100 · Computer 0</div></div>'
    +row('🔵','You','1 city · 3 units')+row('🔴','Computer','0 cities · 1 unit')
    +'<div class="grp">More about the empire</div>'+row('🏛','Compare eras','Ⅰ vs Ⅰ ›')+row('🎖','Military mastery','›')+row('📜','Round report','quiet ›')+row('📊','Statistics','Economy · Military · Buildings ›')+'</div>')
def diplo_body():
    return ('<div style="padding:10px 14px"><div class="cardx" style="background:#18212f;border-left:4px solid #d33"><div class="row sp"><b style="font-size:17px">Computer 💻</b><span class="pl">● Peace</span></div><div class="muted sm" style="margin:2px 0 8px">AI: Easy · 0 points · 0 cities</div>'
    '<div class="row" style="gap:8px"><div class="btn" style="flex:1">🤝 Offer pact</div><div class="btn" style="flex:1;color:var(--bad)">⚔ Declare war</div></div>'
    '<div class="muted xs" style="margin-top:8px">Pact: unsure · their plan is not known</div><div class="gold sm" style="margin-top:6px">▾ Details · era comparison</div></div>'
    '<div class="muted xs" style="margin-top:12px;line-height:1.4">Peace is where everybody starts. War is declared by one side. Pacts need both sides to say yes. Offers are answered at the end of your round.</div></div>')
def auto_body():
    areas=[("Workers",1),("Research",0),("Architects",0),("Training",1),("Upgrades",0),("Repair",1),("Rotation",0)]
    sw=lambda on:f'<span style="width:42px;height:24px;border-radius:12px;background:{"var(--gold)" if on else "#2b3547"};display:inline-block;position:relative;margin-left:auto"><i style="position:absolute;top:3px;{"right" if on else "left"}:3px;width:18px;height:18px;border-radius:50%;background:#fff"></i></span>'
    return (seg(['Manual','Selective','Full'],1)+'<div style="padding:4px 14px"><div class="muted xs" style="margin-bottom:4px">You switch single areas on. The rest stays yours. Your own orders always win.</div>'
    +''.join(f'<div class="li"><span>{n}</span>{sw(o)}</div>' for n,o in areas)+'<div class="li"><span class="gold">Order of the money</span><small>Workers › Research › … ›</small></div></div>')
def save_body():
    return '<div style="padding:6px 14px">'+row('💾','Save game')+row('📂','Load game')+row('⚡','Quick save')+row('♻','Load last autosave','4 min ago')+row('➕','New game')+row('🏠','Main menu')+'</div>'
def report_card(bottom=0):
    return (f'<div class="shx" style="bottom:{bottom}px"><div class="gr"></div><div class="row sp"><h2>Round 12 → 13</h2><span class="muted">✕</span></div>'
    '<div class="grp">What happened</div><div class="li"><span class="i">🧑‍🌾</span>Farmer trained in Greywood</div><div class="li"><span class="i">🔬</span>Research: nothing chosen yet<small class="gold">Choose ›</small></div>'
    '<div class="grp">Economy per round</div><div class="row sm" style="gap:14px"><span class="up">+18 🌲</span><span class="up">+4 ⛰</span><span class="dn">−3 ⚒</span><span class="up">+11 🌾</span></div>'
    '<div class="btn pri" style="width:100%;margin-top:12px;min-height:48px">Continue to round 13</div></div>')
def marker(x=195,y=360): return f'<div class="ab" style="left:{x-12}px;top:{y-16}px;font-size:28px">🧑</div><div class="ring ab" style="left:{x-30}px;top:{y-30}px;width:60px;height:60px"></div>'
def hammers():
    pts=[(110,250),(290,250),(80,330),(310,340),(150,400),(250,400)]
    return ''.join(f'<div class="hm" style="left:{x-15}px;top:{y-15}px">🔨</div>' for x,y in pts)
BUILD=[("🌾","Farm","30 🌲"),("🪵","Camp","40 🌲"),("⛰","Mine","50 🌲"),("📚","Library","80 🌲"),("🗼","Tower","60 ⛰"),("🧱","Wall","20 ⛰")]
def buildrow(n=5): return '<div class="row" style="gap:8px;overflow:hidden">'+''.join(f'<div class="un"><span class="i">{i}</span><b>{l}</b><div class="muted">{c}</div></div>' for i,l,c in BUILD[:n])+'</div>'
def toast(t,bottom): return f'<div class="strip ab" style="left:14px;right:14px;bottom:{bottom}px;border-color:var(--good)"><span class="up">✓</span>{t}</div>'
def arrow(t): return f'<div style="align-self:center;width:92px;text-align:center;color:var(--gold);font-size:12.5px;line-height:1.25;flex:none"><div style="font-size:28px">→</div>{t}</div>'
def flow(id,title,sub,steps):
    out=f'<h1 class="t">{title}</h1><div class="cap">{sub}</div><div class="wrap fl" id="{id}" style="gap:8px;align-items:flex-start;flex-wrap:nowrap;width:max-content;padding:6px;background:#0a0e15">'
    for k,s in enumerate(steps):
        if k: out+=arrow(s[0])
        out+=s[1]
    return out+'</div>'
def P(label,inner): return f'<div class="col" style="flex:none"><div class="muted sm" style="width:390px;min-height:38px">{label}</div><div class="ph">{inner}</div></div>'
# ======== A
def Abar(on=None,dot=True):
    return '<div class="tabbar">'+tab('🏛','Empire',on=='Empire')+tab('🔬','Research',on=='Research',dot='!' if dot else None)+f'<div>{endc("2")}</div>'+tab('🤝','Diplomacy',on=='Diplomacy')+tab('☰','More',on=='More')+'</div>'
def Apage(title,body,on,extra=''):
    return f'<div class="ab" style="left:0;right:0;top:0;bottom:68px;background:var(--solid)"><div class="pgh"><h2>{title}</h2>{extra}<span class="x">✕</span></div>{body}</div>'+Abar(on)
def Amore(open_g):
    def g(name,n,rows):
        h=f'<div class="grp row sp"><span>{name}</span><span class="muted">{"▴" if rows else "▾"} {n}</span></div>'
        return h+''.join(f'<div class="li"><span class="i">{i}</span>{t}<small>{s}</small></div>' for i,t,s in (rows or []))
    play=[("🤖","Autopilot","Manual ›"),("🎚","AI difficulty","Easy ›"),("🛡","Defence view","off"),("📍","Go to…","city · settler · rival"),("🌍","World map",""),("📜","Round report","quiet")]
    game=[("💾","Save game",""),("📂","Load game",""),("⚡","Quick save",""),("♻","Load last autosave","4 min ago"),("➕","New game",""),("🏠","Main menu","")]
    body=g('Play',6,play if open_g=='play' else None)+g('Game',6,game if open_g=='game' else None)+g('Players',3,None)+g('View',2,None)+g('Help',2,None)
    return '<div class="ab" style="inset:0;background:rgba(6,9,14,.55)"></div><div class="shx" style="top:60px;bottom:68px;border-radius:22px 22px 0 0"><div class="gr"></div><div class="row sp"><h2>More</h2><span class="muted">✕</span></div>'+body+'</div>'+Abar('More')
A_map=P('Map: slim top, five doors, END TURN in the middle.',top('',ERA)+mini(10,60)+tip('Choose your first research',76)+Abar())
A_settler=P('1 · Round 1: settler selected. One big button.',top('',ERA)+marker()+'<div class="shx" style="bottom:68px;padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">Settler <span class="muted sm">50/50 · 2 moves</span></b><span class="muted">✕</span></div><div class="row" style="gap:8px;margin-top:10px"><div class="btn pri" style="flex:1;min-height:48px">🏛 Found city</div><div class="btn" style="min-height:48px">📍 Send to…</div></div></div>'+Abar(dot=False))
A_city=P('2 · City founded: peek card, Train row; Build and Info are chips.',top('',ERA)+'<div class="shx" style="bottom:68px;padding-bottom:10px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">Greywood <span class="muted sm">Village · Lv 1</span></b><span class="muted">✕</span></div><div class="bar g" style="margin:6px 0 8px"><i style="width:100%"></i></div>'+units(5)+'<div class="row" style="gap:8px;margin-top:10px"><span class="pl g">🔨 Build</span><span class="pl">ⓘ Info</span><span class="pl">⚙ Upgrade</span><span class="pl">⋯</span></div></div>'+Abar())
A_build=P('3 · Build mode: the card is the building list, hammers appear only now.',top('',ERA)+hammers()+'<div class="shx" style="bottom:68px;padding-bottom:10px"><div class="gr"></div><div class="row sp"><b style="font-size:17px">Build in Greywood</b><span class="pl g">✓ Done</span></div><div class="muted xs" style="margin:4px 0 8px">Pick a building, then a 🔨 tile.</div>'+buildrow()+'</div>'+Abar())
A_report=P('4 · END TURN: the round report is a sheet above the bar.',top('',ERA)+report_card(68)+Abar())
A_empire=P('Empire tab: overview first; eras, report, statistics are segments.',top('',ERA)+Apage('Empire',empire_body(),'Empire'))
A_research=P('Research tab: the bar stays, END TURN stays reachable.',top('',ERA)+Apage('Research',research_body(),'Research','<span class="pl g" style="margin-left:6px">Ⅰ Antiquity ▾</span>'))
A_diplo=P('Diplomacy tab: one card per rival.',top('',ERA)+Apage('Diplomacy',diplo_body(),'Diplomacy'))
A_auto=P('More › Play › Autopilot: the three modes, areas as switches.',top('',ERA)+Apage('Autopilot',auto_body(),'More'))
A_more1=P('More (Play open by default).',top('',ERA)+Amore('play'))
A_more2=P('Game group opened: all save / load entries.',top('',ERA)+Amore('game'))
A_toast=P('Quick save done: a toast, back on the map.',top('',ERA)+mini(10,60)+toast('Game quick-saved',84)+Abar())
# ======== B
def Bmap(inner,end_bottom=18,dot=True):
    return top('',ERA)+hubbtn(10,62)+inner+f'<div class="endc ab" style="right:14px;bottom:{end_bottom}px">END<b>R12</b><span class="bd">2</span></div>'
def Bpage(title,body,extra=''):
    return f'<div class="pg"><div class="pgh"><span class="gold" style="font-size:20px">‹</span><div><div class="muted xs">Hub</div><h2 style="font-size:19px">{title}</h2></div>{extra}<span class="x">✕</span></div>{body}</div>'
def Bcard(tabs_on,content,title='Greywood <span class="muted sm">Village · Lv 1</span>'):
    return (f'<div class="shx" style="padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">{title}</b><span class="muted">✕</span></div>'
    +seg(['Train','Build','Info'],tabs_on).replace('class="seg2"','class="seg2" style="padding:8px 0"')+content+'</div>')
B_map=P('Map: resources, one Hub button, END TURN.',Bmap(mini(66,60)+tip('Choose your first research',112)))
B_settler=P('1 · Round 1: settler selected, one big button.',Bmap(marker(),end_bottom=190)+'<div class="shx" style="padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:18px">Settler <span class="muted sm">50/50 · 2 moves</span></b><span class="muted">✕</span></div><div class="row" style="gap:8px;margin-top:10px"><div class="btn pri" style="flex:1;min-height:48px">🏛 Found city</div><div class="btn" style="min-height:48px">📍 Send to…</div></div></div>')
tgrid=lambda items: '<div class="tgrid" style="grid-template-columns:repeat(3,1fr)">'+''.join(f'<div class="un" style="width:auto"><span class="i">{i}</span><b>{l}</b><div class="muted">{c}</div></div>' for i,l,c in items)+'</div>'
B_city=P('2 · City founded: card with Train · Build · Info tabs (Train open).',Bmap('',end_bottom=330)+Bcard(0,tgrid(UNITS)))
B_build=P('3 · Build tab: the building list, hammers on the map only now.',Bmap(hammers(),end_bottom=330)+Bcard(1,tgrid(BUILD)))
B_report=P('4 · END TURN: the round report is a sheet.',top('',ERA)+hubbtn(10,62)+report_card(0))
B_hub=P('Hub: tiles with status, search on top.','<div class="pg"><div class="pgh"><h2>Hub</h2><span class="x">✕</span></div><div style="padding:10px 12px"><div class="srch">🔍 Search a function…</div><div style="height:10px"></div>'+tiles()+'</div></div>')
B_empire=P('Empire tile → page, back goes to the Hub.',Bpage('Empire',empire_body()))
B_diplo=P('Hub › Diplomacy.',Bpage('Diplomacy',diplo_body()))
B_auto=P('Hub › Autopilot.',Bpage('Autopilot',auto_body()))
B_save=P('Hub › Save & load.',Bpage('Save & load',save_body()))
B_toast=P('Quick save done: a toast, back on the map.',Bmap(mini(66,60)+toast('Game quick-saved',112)))
# ======== flows
flows=[
('fa1','A · Flow 1: the first round','Found a city, train, build, end the round.',[('',A_settler),('tap Found city',A_city),('tap 🔨 Build',A_build),('tap END TURN',A_report)]),
('fa2','A · Flow 2: looking things up','Empire, Research, Diplomacy are tabs; the Autopilot lives in More.',[('',A_empire),('tap Research',A_research),('tap Diplomacy',A_diplo),('More › Play › Autopilot',A_auto)]),
('fa3','A · Flow 3: menu and saving','More holds every menu entry in folded groups.',[('',A_map),('tap More',A_more1),('tap Game ▾',A_more2),('tap Quick save',A_toast)]),
('fb1','B · Flow 1: the first round','Same story with the Hub design: card with tabs.',[('',B_settler),('tap Found city',B_city),('tap Build tab',B_build),('tap END TURN',B_report)]),
('fb2','B · Flow 2: looking things up','Everything starts at the Hub; each page says where you are.',[('',B_hub),('tap Empire',B_empire),('‹ Hub › Diplomacy',B_diplo),('‹ Hub › Autopilot',B_auto)]),
('fb3','B · Flow 3: menu and saving','Hub tile Save & load.',[('',B_map),('tap ▦ Hub',B_hub),('tap Save & load',B_save),('tap Quick save',B_toast)]),
]
html='<!doctype html><meta charset=utf-8><link rel=stylesheet href=style.css><link rel=stylesheet href=redesign.css><body style="padding:20px;background:#0a0e15"><h1 style="font:600 28px Georgia,serif;color:#E3C27E;margin:0">Variants A and B as screen flows</h1>'
html+=''.join(flow(*f) for f in flows)+'</body>'
open('flows.html','w').write(html)
json.dump([f[0] for f in flows],open('flows.json','w'))
