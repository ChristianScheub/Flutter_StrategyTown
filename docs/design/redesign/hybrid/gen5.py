from gen4 import *
CAT=[('Economy','#E3C27E'),('Military','#FF8A7A'),('Cities','#6FD0D8'),('Buildings','#B99CF0'),('Research','#8FD48A')]
def sseg(items,on=0):
    return '<div class="seg2" style="overflow:hidden;white-space:nowrap;flex-wrap:nowrap">'+''.join(f'<span class="{"on" if i==on else ""}">{t}</span>' for i,t in enumerate(items))+'</div>'
EMP=['Overview','Economy','Military','Buildings','Research','Timeline','Events','Eras']
def stack(parts,h=14): return f'<div style="display:flex;height:{h}px;border-radius:6px;overflow:hidden;gap:2px">'+''.join(f'<i style="width:{w}%;background:{c}"></i>' for w,c in parts)+'</div>'
legend=lambda: '<div class="lg" style="display:flex;flex-wrap:wrap;gap:4px 12px;font-size:12px;margin:6px 0">'+''.join(f'<span><b style="display:inline-block;width:10px;height:10px;border-radius:3px;background:{c};margin-right:5px"></b>{n}</span>' for n,c in CAT)+'</div>'
def pcard(place,name,sub,score,parts,own=False):
    return (f'<div class="cardx" style="background:{"#1f2a3d" if own else "#18212f"};margin-bottom:8px;{"border-color:#5B9BE6" if own else ""}"><div class="row sp"><div class="row" style="gap:10px"><b style="font-size:20px;color:var(--gold)">#{place}</b><div><b style="font-size:15px">{name}</b><div class="muted xs">{sub}</div></div></div><b style="font-size:22px">{score}</b></div><div style="margin-top:8px">{stack(parts)}</div></div>')
def e_overview():
    return (sseg(EMP,0)+'<div style="padding:6px 14px"><div class="grp">Ranking · total score</div>'
    +pcard(1,'Player (you)','Human player','100',[(34,CAT[0][1]),(10,CAT[1][1]),(20,CAT[2][1]),(18,CAT[3][1]),(18,CAT[4][1])],True)
    +pcard(2,'Computer','AI: Easy','0',[(100,'#2b3547')])+legend()+'<div class="grp">Share now</div>'+stack([(100,'#5B9BE6')],10)+'<div class="muted xs" style="margin-top:4px">You 100 % · Computer 0 %</div></div>')
def e_economy():
    chips=''.join(f'<span class="pl{" g" if k==0 else ""}" style="height:38px;flex:1;justify-content:center">{I(i,16,RC[i])} {n}</span>' for k,(i,n) in enumerate([('forest','+18'),('landscape','+4'),('hardware','−3'),('grass','+11')]))
    return (sseg(EMP,1)+f'<div style="padding:6px 14px"><div class="row" style="gap:6px">{chips}</div>'
    f'<div class="cardx" style="background:#1f2a3d;margin-top:8px;border-color:#5B9BE6"><div class="muted xs">Your wood production</div><div class="row" style="align-items:baseline;gap:8px"><b style="font-size:30px">37</b><span class="muted">per round</span><span style="margin-left:auto" class="gold"><b>#1</b> of 2</span></div><div class="muted xs">4 lumber camps · share of all 100 %</div></div>'
    '<div class="grp">Income statement · wood</div><table class="tbl lt"><tr><td>Lumber camps ×4</td><td class="n up">+37</td></tr><tr><td>Trade deal · Computer</td><td class="n up">+0</td></tr><tr class="tot"><td>Net per round</td><td class="n up">+37</td></tr></table>'
    '<div class="grp">Production per round <span class="muted" style="text-transform:none;letter-spacing:0;float:right">stock · net</span></div>'
    '<div class="cardx" style="background:#18212f;padding:8px 12px"><div class="row sp sm"><span>Player (you)</span><b>37 /round</b></div><div class="bar" style="margin:6px 0"><i style="width:100%;background:var(--own)"></i></div><div class="muted xs">Stock 640 · net +18</div></div>'
    '<div class="grp">All resources</div><div class="cardx" style="background:#18212f;padding:8px 12px;font-size:12.5px"><div class="row sp"><span class="muted">Net per round</span><span class="up">+18</span><span class="up">+4</span><span class="dn">−3</span><span class="up">+11</span></div></div></div>')
def chart():
    return ('<svg viewBox="0 0 330 150" width="100%" style="background:#131c2a;border-radius:10px"><g stroke="#2b3547" stroke-width="1"><line x1="30" y1="20" x2="320" y2="20"/><line x1="30" y1="60" x2="320" y2="60"/><line x1="30" y1="100" x2="320" y2="100"/><line x1="30" y1="135" x2="320" y2="135"/></g>'
    '<g fill="#98a2b3" font-size="9"><text x="2" y="23">100 %</text><text x="2" y="63">66</text><text x="2" y="103">33</text><text x="6" y="138">0</text><text x="30" y="148">1</text><text x="150" y="148">6</text><text x="290" y="148">12</text></g>'
    '<polygon points="30,135 30,70 90,66 150,58 210,50 270,42 320,38 320,135" fill="rgba(91,155,230,.35)"/><polyline fill="none" stroke="#5B9BE6" stroke-width="2.5" points="30,70 90,66 150,58 210,50 270,42 320,38"/>'
    '<polyline fill="none" stroke="#FF8A7A" stroke-width="2.5" points="30,100 90,102 150,106 210,108 270,111 320,112"/></svg>')
def e_timeline():
    pills=''.join(f'<span class="pl{" g" if k==0 else ""}" style="height:36px">{t}</span>' for k,t in enumerate(['Score','Production','Army','Cities']))
    return (sseg(EMP,5)+f'<div style="padding:8px 14px"><div class="row" style="gap:6px;flex-wrap:wrap">{pills}</div><div class="grp">Share of score per player over the rounds</div>{chart()}'
    '<div class="row" style="gap:14px;margin:8px 0;font-size:12.5px"><span><b style="display:inline-block;width:10px;height:10px;border-radius:3px;background:#5B9BE6;margin-right:5px"></b>Player (you)</span><span><b style="display:inline-block;width:10px;height:10px;border-radius:3px;background:#FF8A7A;margin-right:5px"></b>Computer</span></div>'
    '<div class="grp">Share now</div>'+stack([(64,'#5B9BE6'),(36,'#FF8A7A')],12)+'<div class="muted xs" style="margin-top:4px">64 % · 36 %</div></div>')
def e_military():
    return (sseg(EMP,2)+'<div style="padding:6px 14px"><div class="grp">Army · by strength</div>'
    +''.join(f'<div class="cardx" style="background:#18212f;margin-bottom:8px"><div class="row sp"><b>{n}</b><span class="muted xs">kills {k} / losses {l}</span></div>{stack(a,12).replace("<i","<i")}<div class="lg" style="font-size:12px;margin-top:6px;color:#98a2b3">{u}</div></div>' for n,k,l,a,u in [('Player (you)',2,0,[(30,'#8FA6BF'),(70,'#FF8A7A')],'3 civilian · 7 military units'),('Computer',0,2,[(60,'#8FA6BF'),(40,'#FF8A7A')],'fog of war: shown after the game')])+'</div>')
def autopilot_page():
    rows=[('agriculture','Workers','3 units on auto, 1 taken over',1),('science','Research','Goal: next era · prefer military · era gift',1),('architecture','Architects','Reserve 100 · defence first',0),('engineering','Training','2 orders · 1 every round',1),('upgrade','Upgrades','Pays back within 60 rounds · 2 per round',0),('construction','Repair','All buildings',1),('shield','Rotation','Retreat below 50 %, back at 90 %',0)]
    sw=lambda on:f'<span style="width:44px;height:26px;border-radius:13px;background:{"var(--gold)" if on else "#2b3547"};display:inline-block;position:relative;flex:none"><i style="position:absolute;top:3px;{"right" if on else "left"}:3px;width:20px;height:20px;border-radius:50%;background:#fff"></i></span>'
    r=''.join(f'<div class="li" style="padding:9px 4px"><span class="i">{I(i,22,GOLD)}</span><div style="flex:1;min-width:0"><b>{n}</b><div class="muted xs" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{s}</div></div>{sw(o)}<span>{I("chevron_left",18,"#98a2b3","transform:rotate(180deg)")}</span></div>' for i,n,s,o in rows)
    return (seg(['Manual','Selective','Full'],1)+'<div style="padding:2px 14px"><div class="muted xs" style="margin-bottom:2px">You choose single areas. Your own orders always win.</div>'+r
      +f'<div class="grp">Who gets the money first</div><div class="row xs" style="gap:4px;flex-wrap:wrap"><span class="pl" style="height:30px">1 Workers</span><span class="pl" style="height:30px">2 Research</span><span class="pl" style="height:30px">3 Architects</span><span class="pl" style="height:30px">4 Training</span><span class="pl" style="height:30px">5 Upgrades</span></div><div class="muted xs" style="margin-top:4px">Hold and drag to change the order.</div></div>')
def swr(on): return f'<span style="width:44px;height:26px;border-radius:13px;background:{"var(--gold)" if on else "#2b3547"};display:inline-block;position:relative;flex:none;margin-left:auto"><i style="position:absolute;top:3px;{"right" if on else "left"}:3px;width:20px;height:20px;border-radius:50%;background:#fff"></i></span>'
def auto_research():
    return ('<div style="padding:6px 14px"><div class="li"><b>Research autopilot</b>'+swr(1)+'</div><div class="grp">Goal</div>'+seg(['Next era','A technology','Mastery']).replace('class="seg2"','class="seg2" style="padding:4px 0"')
    +'<div class="grp">Preference</div>'+seg(['Economy','Balanced','Military'],2).replace('class="seg2"','class="seg2" style="padding:4px 0"')
    +'<div class="li"><span>Prefer what the rival has</span>'+swr(0)+'</div><div class="li"><span>Pick the era gift</span>'+swr(1)+'</div><div class="li"><span>Spend research on mastery</span>'+swr(0)+'</div><div class="li"><span>Ask for more libraries</span>'+swr(1)+'</div>'
    +'<div class="grp">Next up (preview, can change)</div>'+li('military_tech','Bronze weapons','5 rounds')+li('handyman','Tools','3 rounds')+li('edit','Writing','4 rounds')+'</div>')
def auto_training():
    orders=[('agriculture','Farmer','1 every round · until 3 cities · when food is above 100'),('military_tech','Commander','2 once · keep 100 in the store')]
    r=''.join(f'<div class="li" style="padding:9px 4px"><span class="i">{I(i,22,GOLD)}</span><div style="flex:1"><b>{n}</b><div class="muted xs">{s}</div></div>{I("close",18,"#98a2b3")}</div>' for i,n,s in orders)
    return ('<div style="padding:6px 14px"><div class="li"><b>Training autopilot</b>'+swr(1)+'</div><div class="grp">Orders</div>'+r+f'<div class="btn" style="width:100%;margin-top:10px;min-height:44px">{I("add_circle",18,GOLD)} Add an order</div><div class="grp">Cities</div>'+li('account_balance','Greywood','on')+'</div>')
def rival_page():
    return ('<div style="padding:8px 14px"><div class="cardx" style="background:#18212f;border-left:4px solid #d33"><div class="row sp"><b style="font-size:17px">Computer</b><span class="pl">● Peace</span></div><div class="muted sm" style="margin:2px 0 6px">AI: Easy · opinion of you: Neutral +2</div>'
    f'<div class="row" style="gap:8px"><div class="btn" style="flex:1;min-height:46px">{I("handshake",18,GOLD)} Offer pact</div><div class="btn" style="flex:1;min-height:46px;color:{BAD}">{I("gavel",18,BAD)} Declare war</div></div></div>'
    +sseg(['Overview','Deals','Details'],1)+'<div style="padding:0 0 6px"><div class="grp">Deal builder · chance 72 %</div>'
    +li('swap_horiz','Trade every round','give 10 iron · get 10 food · 5 rounds',chev=True)+li('shield','Border guarantee','off')+li('public','Share sight','off')+li('science','Technology deal','none',chev=True)+li('save','Payment once','none',chev=True)
    +'<div class="grp">What would help?</div><div class="muted xs">A gift of 50 food raises their opinion. Expected reactions: pact likely, alliance unsure.</div><div class="btn pri" style="width:100%;margin-top:10px;min-height:46px">Send offer</div></div></div>')
def army_sheet():
    return ('<div class="shx" style="top:60px;bottom:72px;border-radius:22px 22px 0 0"><div class="gr"></div><div class="row sp"><h2>Your army</h2>'+I("close",22,"#98a2b3")+'</div>'
    '<div class="grp">Needs you · 2</div>'+li('military_tech','Commander ×1','ready, no task','#F0B35A',True)+li('engineering','Miner ×1','ready, no task','#F0B35A',True)
    +'<div class="grp">Busy · 3</div>'+li('my_location','2 soldiers','marching, 4 tiles to go',chev=True)+li('construction','Architect','on the way to build a library',chev=True)
    +'<div class="grp">Garrison · 4</div>'+li('shield','Greywood','4 fighters')
    +f'<div class="row" style="gap:8px;margin-top:10px"><span class="pl g" style="height:40px">{I("my_location",17,GOLD)} Send guard</span><span class="pl" style="height:40px">Stop all marches…</span><span class="pl" style="height:40px">{I("military_tech",17)} Mastery</span></div></div>')
def city_full():
    chips=chip('construction','Build',True)+chip('flag','Plan')+chip('swap_horiz','Market')+chip('info','Info')+chip('upgrade','Upgrade')+chip('more_horiz','')
    return card(f'<div class="row sp"><b style="font-size:18px">Greywood <span class="muted sm">Village · Lv 1</span></b>{I("close",22,"#98a2b3")}</div><div class="bar g" style="margin:6px 0 8px"><i style="width:100%"></i></div>'+urow(UNITS)+f'<div class="row" style="gap:8px;margin-top:10px;overflow:hidden">{chips}</div>')
def more_menu_open():
    return ('<div class="shx" style="bottom:72px;padding-bottom:10px"><div class="gr"></div><div class="row sp"><b style="font-size:17px">Greywood · more</b>'+I("close",22,"#98a2b3")+'</div>'
    +li('construction','Self-repair','on · all walls')+li('flag','Plan: architects and training','2 orders',chev=True)+li('fence','Plan walls · plan dam','',chev=True)+li('warning','Lay sea mine','needs a boat')+li('gavel','Tear down a building…','asks first',BAD)+'</div>')
def troop_card():
    return card(f'<div class="row sp"><b style="font-size:18px">Troop · 3 soldiers <span class="muted sm">Veteran</span></b>{I("close",22,"#98a2b3")}</div><div class="bar" style="margin:6px 0 4px"><i style="width:62%;background:var(--gold)"></i></div><div class="muted xs">XP 25 / 40 to Elite · +8 % attack</div>'
      f'<div class="cardx" style="background:#2a1d1f;border-color:#a44;margin-top:8px"><div class="row sp"><b>Attack the Computer archer</b><b class="up">chance 68 %</b></div><div class="muted xs">You deal about 40, they deal about 15</div></div>'
      f'<div class="row" style="gap:8px;margin-top:8px"><div class="btn pri" style="flex:1;min-height:46px">{I("gavel",18,"#241A08")} Attack</div><div class="btn" style="min-height:46px">{I("my_location",18,GOLD)} Send to…</div></div>'
      f'<div class="row" style="gap:8px;margin-top:8px">{chip("group","Also attack with")}{chip("military_tech","Ranks")}{chip("more_horiz","")}</div>')
S2=[
('n01','Empire › Overview: ranking by total score, split into the five parts (economy, military, cities, buildings, research).',lambda: top(ERA)+page('Empire',e_overview(),'Empire')),
('n02','Empire › Economy: the four resources, production and share, the income statement, production per round of every player, all resources.',lambda: top(ERA)+page('Empire',e_economy(),'Empire')),
('n03','Empire › Timeline: the graphs over the rounds (score, production, army, cities).',lambda: top(ERA)+page('Empire',e_timeline(),'Empire')),
('n04','Empire › Military (and Buildings, Research, Events, Eras in the same strip).',lambda: top(ERA)+page('Empire',e_military(),'Empire')),
('n05','Autopilot: modes, one row per area with its setting in one line, the order of the money. Each row opens the full window of that area.',lambda: top(ERA)+page('Autopilot',autopilot_page(),None)),
('n06','Autopilot › Research: the full window of the area (goal, preference, rival, era gift, mastery, libraries, preview).',lambda: top(ERA)+page('Research autopilot',auto_research(),None,back='Autopilot')),
('n07','Autopilot › Training: the order queue (unit, count, every round, until N cities, when, reserve) and the cities.',lambda: top(ERA)+page('Training autopilot',auto_training(),None,back='Autopilot')),
('n08','Diplomacy › a rival: opinion, pact, war, and the deal builder with the chance and “what would help”.',lambda: top(ERA)+page('Computer',rival_page(),'Diplomacy',back='Diplomacy')),
('n09','Tap the number on END TURN: the army overview (needs you, busy, garrison, send guard, stop all marches, mastery).',lambda: top(ERA)+'<div class="ab" style="inset:0;background:rgba(6,9,14,.5)"></div>'+army_sheet()+bar()),
('n10','City card with every action: Build, Plan, Market, Info, Upgrade and ⋯.',lambda: top(ERA)+city_full()+bar()),
('n11','City › ⋯: self-repair, plan, walls and dam, sea mine, tear down (asks first).',lambda: top(ERA)+more_menu_open()+bar()),
('n12','Troop card: fight preview with the chance, attack, send, also attack with, ranks.',lambda: top(ERA)+troop_card()+bar()),
]
phones2=''.join(phone(i,l,f()) for i,l,f in S2)
html=f'''<!doctype html><meta charset=utf-8><link rel=stylesheet href=style.css><link rel=stylesheet href=redesign.css>
<style>.ph{{background:#1b2c3a url(bg_phone.jpg) center/cover}}.rv b{{display:flex;align-items:center;gap:4px}}.tab .i{{display:flex}}.li .i{{display:flex;justify-content:center}}.un .i{{display:flex;justify-content:center}}.tile{{gap:5px}}.seg2 span{{flex:none}}</style>
<body style="padding:20px;background:#0a0e15"><h1 style="font:600 28px Georgia,serif;color:#E3C27E;margin:0 0 4px">The hybrid, corrected: the functions the first version dropped</h1>
<div class="muted sm" style="max-width:1300px;margin-bottom:14px">Same bar, same icons. What changes: Empire carries the whole statistics window with its graphs, the Autopilot keeps every area window, Diplomacy keeps the deal builder, the army overview and the full city and troop actions are back.</div>
<div class="wrap" style="gap:20px;flex-wrap:wrap">{phones2}</div></body>'''
open(f'{D}/screens2.html','w').write(html)
open(f'{D}/ids2.txt','w').write(' '.join(i for i,_,_ in S2))
