import os,re
D=os.path.dirname(os.path.abspath(__file__))
_c={}
def I(name,size=20,color='currentColor',extra=''):
    if name not in _c:
        _c[name]=open(f'{D}/icons/{name}.svg').read()
    s=_c[name].replace('width="24" height="24"',f'width="{size}" height="{size}" fill="{color}" style="vertical-align:middle;flex:none;{extra}"')
    return s
GOLD='#E3C27E';GOOD='#8FD48A';BAD='#FF8A7A'
RC={'forest':'#C08A55','landscape':'#B9B3AA','hardware':'#8FA6BF','grass':'#E3C21C'}
RES=[('forest','640','+18',1),('landscape','210','+4',1),('hardware','95','−3',0),('grass','380','+11',1)]
def top(right=''):
    r=''.join(f'<div class="rv"><b>{I(i,17,RC[i])} {v}</b><i class="{"up" if u else "dn"}">{n}</i></div>' for i,v,n,u in RES)
    return f'<div class="rtop">{r}<span style="flex:1"></span>{right}</div>'
ERA='<span class="pl g" style="padding:0 10px">Ⅰ Antiquity</span>'
def tab(icon,label,on=False,badge=None):
    return f'<div class="tab{" on" if on else ""}"><span class="i">{I(icon,24)}</span>{label}'+(f'<span class="bd">{badge}</span>' if badge else '')+'</div>'
def endc(b='2'): return f'<div class="endc">END<b>R12</b><span class="bd">{b}</span></div>'
def bar(on=None,rb='1'):
    return '<div class="tabbar">'+tab('account_balance','Empire',on=='Empire')+tab('science','Research',on=='Research',rb)+f'<div>{endc()}</div>'+tab('handshake','Diplomacy',on=='Diplomacy')+tab('apps','More',on=='More')+'</div>'
def phone(id,label,inner): return f'<div class="col" id="{id}" style="flex:none"><div class="muted sm" style="width:390px;min-height:36px">{label}</div><div class="ph">{inner}</div></div>'
def desk(id,label,inner): return f'<div class="col" id="{id}"><div class="muted sm">{label}</div><div class="dk">{inner}</div></div>'
def mini(x=10,y=60): return f'<div class="mini" style="left:{x}px;top:{y}px"></div>'
def tools(): return f'<div class="toolp" style="top:62px">{I("auto_mode",18,GOLD)} Manual</div><div class="toolp" style="top:110px">{I("shield",18,GOLD)} Defence</div>'
def tip(text,bottom=82): return f'<div class="strip ab" style="left:10px;right:10px;bottom:{bottom}px"><span>{I("lightbulb",18,GOLD)}</span><span>{text}</span><span style="margin-left:auto">{I("chevron_left",18,GOLD,"transform:rotate(180deg)")}</span><span class="x2">{I("close",16,"#98a2b3")}</span></div>'
def toast(t,bottom=84): return f'<div class="strip ab" style="left:14px;right:14px;bottom:{bottom}px;border-color:var(--good)">{I("check",18,GOOD)}{t}</div>'
def li(icon,t,s='',color=None,chev=False):
    c=f' style="color:{color}"' if color else ''
    return f'<div class="li"><span class="i">{I(icon,22,color or "#C9CFD8")}</span><span{c}>{t}</span><small>{s}</small>'+(f'<span>{I("chevron_left",18,"#98a2b3","transform:rotate(180deg)")}</span>' if chev else '')+'</div>'
def head(title,back=None,extra=''):
    b=f'<span class="gold" style="font-size:15px;font-weight:700;display:flex;align-items:center">{I("chevron_left",24,GOLD)}{back}</span>' if back else ''
    return f'<div class="pgh">{b}<h2>{title}</h2>{extra}<span class="x" style="display:flex">{I("close",22,"#98a2b3")}</span></div>'
def page(title,body,on,back=None,extra=''):
    return f'<div class="ab" style="left:0;right:0;top:0;bottom:72px;background:var(--solid);overflow:hidden">{head(title,back,extra)}{body}</div>'+bar(on)
def seg(items,on=0): return '<div class="seg2">'+''.join(f'<span class="{"on" if i==on else ""}">{t}</span>' for i,t in enumerate(items))+'</div>'
def card(inner): return f'<div class="shx" style="bottom:72px;padding-bottom:12px"><div class="gr"></div>{inner}</div>'
def chip(icon,t,gold=False): return f'<span class="pl{" g" if gold else ""}" style="height:40px">{I(icon,18,GOLD if gold else "#C9CFD8")}{t}</span>'
def unit(icon,label,cost): return f'<div class="un"><span class="i">{I(icon,26,GOLD)}</span><b>{label}</b><div class="muted" style="display:flex;justify-content:center;gap:3px;align-items:center">{cost[0]} {I("grass",12,RC["grass"])}</div></div>' if cost[1]=='f' else f'<div class="un"><span class="i">{I(icon,26,GOLD)}</span><b>{label}</b><div class="muted" style="display:flex;justify-content:center;gap:3px;align-items:center">{cost[0]} {I(cost[1],12,RC[cost[1]])}</div></div>'
UNITS=[('agriculture','Farmer',('50','grass')),('carpenter','Lumberjack',('40','grass')),('engineering','Miner',('60','grass')),('military_tech','Commander',('70','grass')),('architecture','Architect',('55','grass')),('luggage','Settler',('100','grass'))]
BUILD=[('agriculture','Farm',('30','forest')),('forest','Camp',('40','forest')),('landscape','Mine',('50','forest')),('menu_book','Library',('80','forest')),('fort','Tower',('60','landscape')),('fence','Wall',('20','landscape'))]
def urow(items,n=5): return '<div class="row" style="gap:8px;overflow:hidden">'+''.join(unit(*u) for u in items[:n])+'</div>'
def hammers(): 
    pts=[(110,250),(290,250),(80,330),(310,340),(150,400),(250,400)]
    return ''.join(f'<div class="hm" style="left:{x-16}px;top:{y-16}px;width:32px;height:32px">{I("construction",17,GOLD)}</div>' for x,y in pts)
def marker(x=195,y=360): return f'<div class="ring ab" style="left:{x-30}px;top:{y-30}px;width:60px;height:60px;border-radius:50%;display:flex;align-items:center;justify-content:center;background:rgba(10,15,23,.5)">{I("person_pin_circle",34,"#9CC4FF")}</div>'
def tile(icon,t,s,badge=None,wide=False):
    return f'<div class="tile" style="min-height:80px">{I(icon,26,GOLD)}<b>{t}</b><small>{s}</small>'+(f'<span class="bd" style="width:auto;min-width:18px;height:18px;border-radius:9px;padding:0 5px;font-size:11px;font-weight:800;color:#241A08;display:flex;align-items:center;justify-content:center;background:var(--gold)">{badge}</span>' if badge else '')+'</div>'
MORE=[('auto_mode','Autopilot','Manual',None),('shield','Defence view','Off',None),('public','World map','Go to city · rival',None),('save','Save & load','Autosave 4 min ago',None),('group','Players','Multiplayer · switch',None),('settings','Settings','3D map · AI level',None),('explore','Help','First steps 3 of 7','3'),('receipt_long','Round report','Quiet round',None)]
def tiles(items): return '<div class="tgrid">'+''.join(tile(*t) for t in items)+'</div>'
def report(): return (f'<div class="shx" style="bottom:72px"><div class="gr"></div><div class="row sp"><h2>Round 12 → 13</h2>{I("close",22,"#98a2b3")}</div>'
  f'<div class="grp">What happened</div>{li("agriculture","Farmer trained in Greywood")}{li("science","Research: nothing chosen yet","Choose",GOLD)}'
  f'<div class="grp">Economy per round</div><div class="row sm" style="gap:14px"><span class="up">{I("forest",16,RC["forest"])} +18</span><span class="up">{I("landscape",16,RC["landscape"])} +4</span><span class="dn">{I("hardware",16,RC["hardware"])} −3</span><span class="up">{I("grass",16,RC["grass"])} +11</span></div>'
  '<div class="btn pri" style="width:100%;margin-top:12px;min-height:48px">Continue to round 13</div></div>')
# ---- bodies
def empire():
    return (seg(['Overview','Eras','Report','Stats'])+'<div style="padding:6px 14px"><div class="cardx" style="background:#18212f"><div class="row sp"><b style="font-size:17px">#1 of 2</b><span class="muted sm">100 points</span></div><div class="bar" style="margin:8px 0 4px"><i style="width:100%;background:var(--own)"></i></div><div class="muted xs">You 100 · Computer 0</div></div>'
    +li('person','You','1 city · 3 units',"#5B9BE6")+li('computer','Computer','0 cities · 1 unit',BAD)+'<div class="grp">More about the empire</div>'
    +li('account_balance','Compare eras','Ⅰ vs Ⅰ',chev=True)+li('military_tech','Military mastery','',chev=True)+li('receipt_long','Round report','quiet',chev=True)+li('bar_chart','Statistics','Economy · Military · Buildings',chev=True)+'</div>')
def tech(icon,t,s,on=False): return f'<div class="tech{" on" if on else ""}">{I(icon,18,GOLD)} {t}<small>{s}</small></div>'
def research():
    return (seg(['Research','Mastery'])+f'<div class="row" style="padding:6px 14px;gap:8px"><span class="pl" style="height:36px">{I("filter_list",17)} All</span><span class="pl g" style="flex:1;height:36px;overflow:hidden">{I("star",16,GOLD)} Bronze weapons</span><span class="pl" style="height:36px">{I("auto_mode",17)} Auto</span></div>'
    '<div style="padding:4px 14px"><div class="row sp xs muted"><span>Ⅰ Antiquity → Ⅱ</span><span>0 % of 60 %</span></div><div class="bar" style="margin-top:4px"><i style="width:0%"></i></div></div>'
    f'<div class="warn xs" style="padding:6px 14px;display:flex;gap:6px;align-items:center">{I("lock",15,"#F0B35A")} Build a Library with an architect to start research</div>'
    '<div style="padding:6px 14px;display:flex;gap:10px;overflow:hidden"><div class="col">'+tech('handyman','Tools','open')+tech('edit','Writing','needs a library')+'</div><div class="col">'+tech('military_tech','Bronze weapons','needs a library',True)+tech('calculate','Mathematics','Writing')+'</div><div class="col">'+tech('medical_services','Medicine','Writing')+'</div></div>'
    f'<div class="shx" style="padding-bottom:12px"><div class="gr"></div><div class="row sp"><b style="font-size:17px">{I("military_tech",20,GOLD)} Bronze weapons</b><span class="muted xs">Ⅰ · Land military</span></div><div class="sm muted" style="margin:4px 0 6px">Soldiers +15 % attack.</div>'
    f'<div class="row sm" style="gap:14px"><span>{I("forest",16,RC["forest"])} 60</span><span>{I("landscape",16,RC["landscape"])} 40</span><span>{I("hardware",16,RC["hardware"])} 30</span><span>{I("hourglass_empty",16)} 5 rounds</span></div>'
    f'<div class="btn" style="width:100%;margin-top:8px;min-height:46px;opacity:.6">{I("science",18)} Research · 5 R</div><div class="warn xs" style="margin-top:6px">Needs a Library first · <span class="gold">Show me how</span></div></div>')
def diplo():
    return (f'<div style="padding:10px 14px"><div class="cardx" style="background:#18212f;border-left:4px solid #d33"><div class="row sp"><b style="font-size:17px">Computer {I("computer",17)}</b><span class="pl">● Peace</span></div><div class="muted sm" style="margin:2px 0 8px">AI: Easy · 0 points · 0 cities</div>'
    f'<div class="row" style="gap:8px"><div class="btn" style="flex:1;min-height:46px">{I("handshake",18,GOLD)} Offer pact</div><div class="btn" style="flex:1;min-height:46px;color:{BAD}">{I("gavel",18,BAD)} Declare war</div></div>'
    f'<div class="muted xs" style="margin-top:8px">Pact: unsure · their plan is not known</div><div class="gold sm" style="margin-top:6px;display:flex;align-items:center">{I("expand_more",18,GOLD)} Details · era comparison</div></div>'
    '<div class="muted xs" style="margin-top:12px;line-height:1.4">Peace is where everybody starts. War is declared by one side. Pacts need both sides to say yes. Offers are answered at the end of your round.</div></div>')
def auto():
    areas=[("Workers",1),("Research",0),("Architects",0),("Training",1),("Upgrades",0),("Repair",1),("Rotation",0)]
    sw=lambda on:f'<span style="width:44px;height:26px;border-radius:13px;background:{"var(--gold)" if on else "#2b3547"};display:inline-block;position:relative;margin-left:auto"><i style="position:absolute;top:3px;{"right" if on else "left"}:3px;width:20px;height:20px;border-radius:50%;background:#fff"></i></span>'
    return (seg(['Manual','Selective','Full'],1)+'<div style="padding:4px 14px"><div class="muted xs" style="margin-bottom:4px">You switch single areas on. The rest stays yours. Your own orders always win.</div>'
    +''.join(f'<div class="li" style="padding:9px 4px"><span>{n}</span>{sw(o)}</div>' for n,o in areas)+f'<div class="li"><span class="gold">Order of the money</span><small>Workers › Research › …</small></div></div>')
def savepage():
    return ('<div style="padding:6px 14px">'+li('save','Save game')+li('folder_open','Load game')+li('bolt','Quick save')+li('restore','Load last autosave','4 min ago')+'<div class="dz">'+li('add_circle','New game…','asks first',BAD)+li('home','Main menu…','asks first',BAD)+'</div></div>')
def income():
    return (f'<div class="ab" style="left:12px;right:12px;top:58px;background:var(--solid);border:1px solid var(--gold);border-radius:14px;padding:12px 14px;box-shadow:0 12px 36px rgba(0,0,0,.65)">'
    f'<div class="row sp"><b class="gold" style="display:flex;gap:6px;align-items:center">{I("hardware",20,RC["hardware"])} Iron</b><span class="dn" style="font-size:22px;font-weight:800">−3 /round</span></div>'
    '<table class="tbl lt"><tr><td>Mines ×2</td><td class="n up">+8</td></tr><tr><td>Workers</td><td class="n up">+1</td></tr><tr><td>Unit upkeep (9 units)</td><td class="n dn">−6</td></tr><tr><td>Upgrades (autopilot)</td><td class="n dn">−6</td></tr><tr class="tot"><td>Net</td><td class="n dn">−3</td></tr></table>'
    '<div class="warn sm" style="margin-top:6px">Stock 95 · lasts 32 rounds</div><div class="row sp" style="margin-top:8px"><span class="btn" style="min-height:40px">Full statement</span><span class="muted xs">tap outside to close</span></div></div>')
# ---- screens
S=[]
S.append(('h01','1 · Map: resources with net, two labelled tools, a tip you can dismiss, five doors. END TURN sits inside the bar and never moves.',lambda: top(ERA)+mini()+tools()+tip('Choose your first research')+bar()))
S.append(('h02','2 · Tap a resource: the income statement (where it comes from, how long it lasts).',lambda: top(ERA)+mini()+tools()+'<div class="ab" style="inset:0;background:rgba(6,9,14,.45)"></div>'+income()+bar()))
S.append(('h03','3 · Round 1: the settler is selected. One big button; nothing overlaps.',lambda: top(ERA)+marker()+card(f'<div class="row sp"><b style="font-size:18px">Settler <span class="muted sm">50/50 · 2 moves</span></b>{I("close",22,"#98a2b3")}</div><div class="row" style="gap:8px;margin-top:10px"><div class="btn pri" style="flex:1;min-height:50px">{I("account_balance",20,"#241A08")} Found city</div><div class="btn" style="min-height:50px">{I("my_location",20,GOLD)} Send to…</div></div>')+bar(rb='1')))
S.append(('h04','4 · City card: Train row; Build, Info, Upgrade as labelled chips.',lambda: top(ERA)+card(f'<div class="row sp"><b style="font-size:18px">Greywood <span class="muted sm">Village · Lv 1</span></b>{I("close",22,"#98a2b3")}</div><div class="bar g" style="margin:6px 0 8px"><i style="width:100%"></i></div>'+urow(UNITS)+'<div class="row" style="gap:8px;margin-top:10px">'+chip('construction','Build',True)+chip('info','Info')+chip('upgrade','Upgrade')+chip('more_horiz','')+'</div>')+bar()))
S.append(('h05','5 · Build mode: the card becomes the building list; the hammer tiles appear only now.',lambda: top(ERA)+hammers()+card(f'<div class="row sp"><b style="font-size:17px">Build in Greywood</b><span class="pl g">{I("check",16,GOLD)} Done</span></div><div class="muted xs" style="margin:4px 0 8px">Pick a building, then a gold tile.</div>'+urow(BUILD))+bar()))
S.append(('h06','6 · END TURN: the round report is a sheet above the bar.',lambda: top(ERA)+report()+bar()))
S.append(('h07','7 · Empire tab: overview first; eras, report and statistics are segments.',lambda: top(ERA)+page('Empire',empire(),'Empire')))
S.append(('h08','8 · Research tab: the reason for the disabled button is written next to it.',lambda: top(ERA)+page('Research',research(),'Research',extra='<span class="pl g" style="margin-left:6px">Ⅰ Antiquity</span>')))
S.append(('h09','9 · Diplomacy tab: one card per rival.',lambda: top(ERA)+page('Diplomacy',diplo(),'Diplomacy')))
S.append(('h10','10 · One tap on “Manual” on the map: the Autopilot (✕ returns to the map).',lambda: top(ERA)+page('Autopilot',auto(),None)))
S.append(('h11','11 · More: a flat tile page with search, quick actions and live status. No folded groups.',lambda: top(ERA)+'<div class="ab" style="inset:0;background:rgba(6,9,14,.55)"></div><div class="shx" style="top:56px;bottom:72px;border-radius:22px 22px 0 0"><div class="gr"></div><div class="row sp"><h2>More</h2>'+I("close",22,"#98a2b3")+f'</div><div class="srch" style="margin:8px 0">{I("search",18,"#98a2b3")} Search a function…</div><div class="row" style="gap:8px;flex-wrap:wrap;margin-bottom:10px">'+chip('bolt','Quick save',True)+chip('my_location','Go to city')+chip('restore','Last autosave')+'</div>'+tiles(MORE)+'</div>'+bar('More')))
S.append(('h12','12 · More › Save & load: leaving the game is set apart and asks first. ‹ goes up one level.',lambda: top(ERA)+page('Save & load',savepage(),'More',back='More')))
S.append(('h13','13 · Quick save: a toast, back on the map.',lambda: top(ERA)+mini()+tools()+toast('Game quick-saved')+bar()))
# desktop
def rail():
    items=[('account_balance','Empire'),('science','Research'),('handshake','Diplomacy'),('apps','More')]
    return '<div class="ab" style="left:0;top:50px;bottom:0;width:86px;background:rgba(14,20,29,.97);border-right:1px solid var(--rim);display:flex;flex-direction:column;gap:6px;padding:10px 6px">'+''.join(f'<div class="tab{" on" if n=="More" else ""}" style="width:auto;padding:9px 0;border-radius:10px;{"background:rgba(227,194,126,.12)" if n=="More" else ""}"><span class="i">{I(i,24)}</span>{n}</div>' for i,n in items)+'</div>'
DESK=('d1','14 · Desktop: the same five doors as a left rail (keys: R research, D diplomacy, S empire, C city, T defence, N next unit, Enter end turn), city panel on the right, More as a popover over the map, END TURN fixed bottom right.',
  lambda: top(f'<span class="pl">Round 12</span>&nbsp;{ERA}&nbsp;<span class="pl">{I("person",16)} Player</span>').replace('<div class="rtop">','<div class="rtop"><span class="gold" style="font-weight:700;margin:0 14px 0 4px">STRATEGY TOWN</span>')+rail()
  +f'<div class="toolp" style="top:62px;right:auto;left:100px">{I("auto_mode",18,GOLD)} Manual</div><div class="toolp" style="top:62px;right:auto;left:210px">{I("shield",18,GOLD)} Defence</div>'
  +'<div class="cardx ab" style="left:98px;top:112px;width:430px;padding:12px"><div class="row sp" style="margin-bottom:8px"><h2>More</h2><span class="muted xs">Esc closes</span></div><div class="srch" style="margin-bottom:8px">'+I("search",18,"#98a2b3")+' Search a function…  <span style="margin-left:auto;font:12px monospace">Ctrl K</span></div>'+tiles(MORE[:6])+'</div>'
  +'<div class="cardx ab" style="right:14px;top:62px;width:310px"><b style="font-size:17px">Greywood</b> <span class="muted sm">Village · Lv 1</span><div class="bar g" style="margin:6px 0 8px"><i style="width:100%"></i></div>'+urow(UNITS,3)+'<div class="row" style="gap:8px;margin-top:8px">'+chip('construction','Build',True)+chip('info','Info')+'</div></div>'
  +'<div class="strip ab" style="left:98px;bottom:16px;width:330px">'+I("lightbulb",18,GOLD)+' Choose your first research<span class="x2" style="margin-left:auto">'+I("close",16,"#98a2b3")+'</span></div>'
  +'<div class="endc ab" style="right:20px;bottom:18px;width:72px;height:72px">END<b>R12</b><span class="bd">2</span></div>')
phones=''.join(phone(i,l,f()) for i,l,f in S)
html=f'''<!doctype html><meta charset=utf-8><link rel=stylesheet href=style.css><link rel=stylesheet href=redesign.css>
<style>.ph{{background:#1b2c3a url(bg_phone.jpg) center/cover}}.dk{{background:#1b2c3a url(bg_desk.jpg) center/cover}}.rv b{{display:flex;align-items:center;gap:4px}}.tab .i{{display:flex}}.li .i{{display:flex;justify-content:center}}.un .i{{display:flex;justify-content:center}}.tile{{gap:5px}}</style>
<body style="padding:20px;background:#0a0e15"><h1 style="font:600 28px Georgia,serif;color:#E3C27E;margin:0 0 4px">The planned hybrid: bottom bar (A) with the tile page (B) behind “More”</h1>
<div class="muted sm" style="max-width:1300px;margin-bottom:14px">Icons are the Material set that the app already uses (Flutter Icons), no emojis. Example values from round 12. Every function of today has a place (see FUNCTIONS.md).</div>
<div class="wrap" id="phones" style="gap:20px">{phones}</div><div style="height:10px"></div>{desk(DESK[0],DESK[1],DESK[2]())}</body>'''
open(f'{D}/screens.html','w').write(html)
open(f'{D}/ids.txt','w').write(' '.join(i for i,_,_ in S)+' d1')
