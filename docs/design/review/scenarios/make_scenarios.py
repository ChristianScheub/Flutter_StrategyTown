# Erzeugt scenarios.html (Entwurfsbilder sc01 ... sc18). Aufruf: python3 make_scenarios.py
import re
from collections import deque
N=18
T=36; COLS=36; ROWS=20
F=[]
def tag(n,t): return f'Entwurf · Szenarien {n}/{N} · {t}'
def frame(id,inner,tg='',phone=False):
    cls='phone' if phone else 'frame'
    if 'class="top"' in inner and not phone: cls+=' hasmap'
    return f'<div class="{cls}" id="{id}">{f"<div class=tag>{tg}</div>" if tg else ""}{inner}</div>\n'
def mapbg(): return '<div class="map"></div>'
def modal(inner,l=60,t=40,w=1160,h=650):
    return f'<div class="dim"></div><div class="panel abs" style="left:{l}px;top:{t}px;width:{w}px;height:{h}px;background:var(--solid);overflow:hidden">{inner}</div>'
def H(t,sub=''):
    return f'<div style="font:600 24px Georgia,serif;color:var(--gold)">{t}</div><div class="sm muted">{sub}</div>'
def P(title,body,style='',new=False):
    return f'<div class="panel{" new" if new else ""}" style="{style}"><h3>{title}</h3>{body}</div>'
def act(state,title,sub,btn='',icon=None):
    ic={'ok':'✓','no':'✗','mid':'!'}[state] if icon is None else icon
    b=''
    if btn: b=f'<span class="btn s{" pri" if state=="ok" and btn in ("Bauen","Zeigen","Tauschen") and False else ""}{" dis" if state=="no" else ""}">{btn}</span>'
    return f'<div class="act {state}"><span class="ai">{ic}</span><div class="at"><b>{title}</b><small>{sub}</small></div>{b}</div>'
def topbar(rnd,food='18.400',delta='+278',extra='',wood='2.140',stone='1.320',iron='640'):
    r=lambda n,v,s='': f'<div class="res"><b>{v}</b><span class="muted">{n}{s}</span></div>'
    return ('<div class="top">'+r('Holz',wood)+r('Stein',stone)+r('Eisen',iron)+r('Nahrung',food,f' <span class="{"good" if delta.startswith("+") else "bad"}">{delta}/R</span>')
            +f'<div style="flex:1"></div>{extra}<div class="chip on">Runde {rnd}</div></div>')
def endturn(): return '<div class="endturn">Runde beenden ▶</div>'

# ---------------- Kartenzeichner ----------------
def hsh(x,y): return ((x*73856093)^(y*19349663))&0xffff
def base_world():
    g={(x,y):'g' for x in range(COLS) for y in range(ROWS)}
    def blob(cx,cy,rx,ry,c):
        for x in range(COLS):
            for y in range(ROWS):
                if ((x-cx)/rx)**2+((y-cy)/ry)**2<=1: g[(x,y)]=c
    blob(4,14,3.2,2.2,'f'); blob(23,3,4,2,'f'); blob(32,16,3,3,'f'); blob(17,5,2.2,2,'f'); blob(5,4,2.5,1.5,'f')
    blob(31,1.5,4.5,2.5,'m'); blob(2,1,2,1.5,'m')
    A=[(6,0),(6,1),(7,2),(7,3),(8,4),(8,5),(9,6),(9,7),(10,8),(11,9),(11,10),(12,11),(12,12),(13,13),(13,14),(14,15),(14,16),(15,17)]
    B=[(35,5),(34,5),(33,6),(32,6),(31,7),(30,8),(29,8),(28,9),(27,10),(26,10),(25,11),(24,12),(23,12),(22,13),(21,13),(20,14),(19,14),(18,15),(17,15),(16,16),(15,17)]
    for p in A+B: g[p]='w'
    for x in range(12,23):
        for y in (18,19): g[(x,y)]='w'
    for p in [(15,18),(14,17),(16,17),(15,19)]: g[p]='w'
    return g,A,B
def tiles_html(g,cols=COLS,rows=ROWS,sandset=(),conv=None):
    out=['<div class="tm">']
    for y in range(rows):
        for x in range(cols):
            c=g.get((x,y),'g')
            if (x,y) in sandset: cl='sd' if hsh(x,y)%2 else 'sd2'
            elif c=='g': cl=('g1','g2','g3')[hsh(x,y)%3]
            elif c=='f': cl='fo'
            elif c=='m': cl='mo'
            else: cl='wa' if hsh(x,y)%2 else 'wb'
            out.append(f'<i class="{cl}"></i>')
    out.append('</div>')
    return ''.join(out)
def ov(x,y,cls,inner='',w=1,h=1,style=''):
    return f'<div class="ov {cls}" style="left:{x*T}px;top:{y*T}px;width:{w*T}px;height:{h*T}px;{style}">{inner}</div>'
def bld(x,y,cls,txt=''): return f'<div class="bld {cls}" style="left:{x*T}px;top:{y*T}px">{txt}</div>'
def unit(x,y,txt,cls=''): return f'<div class="un {cls}" style="left:{x*T}px;top:{y*T}px">{txt}</div>'
def lab(x,y,txt,dx=0,dy=0,style='',cn=False): return f'<div class="lab{" cn" if cn else ""}" style="left:{x*T+dx}px;top:{y*T+dy}px;{style}">{txt}</div>'
def hp(x,y,pct,cls=''): return f'<div class="hp" style="left:{x*T+6}px;top:{y*T+31}px;width:24px"><i class="{cls}" style="width:{pct}%"></i></div>'
def line(x1,y1,x2,y2,cls=''):
    import math
    ax,ay=x1*T+T/2,y1*T+T/2; bx,by=x2*T+T/2,y2*T+T/2
    L=math.hypot(bx-ax,by-ay); a=math.degrees(math.atan2(by-ay,bx-ax))
    return f'<div class="line {cls}" style="left:{ax:.0f}px;top:{ay:.0f}px;width:{L:.0f}px;transform:rotate({a:.1f}deg)"></div>'
def diamond(cx,cy,r,cls):
    # Raute |dx|+|dy|<=r als gedrehtes Quadrat (Kantenlaenge (r+0.5)*sqrt2*T)
    import math
    s=(r+0.5)*math.sqrt(2)*T
    return f'<div class="{cls}" style="left:{cx*T+T/2-s/2:.0f}px;top:{cy*T+T/2-s/2:.0f}px;width:{s:.0f}px;height:{s:.0f}px"></div>'
def md(a,b): return abs(a[0]-b[0])+abs(a[1]-b[1])

def flood_rings(g,src,maxring,dams,cities,protect=2):
    dist={s:0 for s in src}; q=deque(src)
    prot=lambda n: any(md(n,d)<=protect for d in dams)
    while q:
        cur=q.popleft(); d=dist[cur]
        if d>=maxring: continue
        for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
            n=(cur[0]+dx,cur[1]+dy)
            if n in dist or n not in g: continue
            if g[n] in 'gf' and not prot(n) and n not in cities: dist[n]=d+1; q.append(n)
    return {k:v for k,v in dist.items() if v>0}
def nearest_dry(g,p,wet,taken=()):
    seen={p}; q=deque([p])
    while q:
        c=q.popleft()
        if c not in wet and g.get(c) in ('g','f') and c!=p and c not in taken: return c
        for dx,dy in ((0,-1),(1,0),(0,1),(-1,0)):
            n=(c[0]+dx,c[1]+dy)
            if n not in seen and n in g: seen.add(n); q.append(n)
    return p

CITIES={'Eichenau':(9,10),'Salzbach':(22,10),'Rotstein':(29,11)}
def cities_html(extra_own_lbl=True):
    s=''
    s+=bld(9,10,'cap','E')+lab(9,10,'Eichenau',-40,-24,'',True)
    s+=bld(22,10,'cap','S')+lab(22,10,'Salzbach',-46,-24,'',True)
    s+=bld(29,11,'cap e','R')+lab(29,11,'Rotstein',-50,-24,'color:#ffd0d0',True)
    return s
FARMS_OWN=[(10,11),(10,12),(9,12),(8,11),(11,12),(10,10),(8,10),(11,11),(9,8),(21,11),(22,12),(23,10),(21,10),(23,11),(20,9)]
FARMS_EN=[(30,10),(30,11),(28,11),(29,12),(30,12)]
def farms_html(damaged=(),wet=None):
    s=''
    for p in FARMS_OWN: s+=bld(p[0],p[1],'farm','F')
    for p in FARMS_EN: s+=bld(p[0],p[1],'farm e','F')
    return s

# =============== sc01 Wetterbericht Ueberblick
def wcard(name,prob,pcls,meta,eff,acts,hi=False,icon=''):
    return (f'<div class="wc{" hi" if hi else ""}"><h4><span>{icon} {name}</span><span class="prob {pcls}">{prob}</span></h4>'
            f'<div class="meta">{meta}</div><div class="eff">{eff}</div><div class="sub">Was du tun kannst</div>{acts}</div>')
cards=[
 wcard('Dürre','Chance 70 %','warn','Beginn <b>R99</b> (in 3 R) · Dauer 6 R<br>Betrifft: Eichenau, Salzbach (15 von 22 Farmen)',
  'Nahrung <b class="bad">−40 %</b> in der Region, <b class="bad">30 % Vorrat verdirbt</b> (−5.520), Wasser weicht 1 Feld zurück.',
  act('ok','Speicher bauen','stoppt das Verderben · 300 Holz 300 Stein 100 Eisen','Zeigen')+
  act('ok','Nahrung tauschen','Markt: 6.000 Nahrung → 3.300 Eisen','Tauschen')+
  act('ok','Ausbildung stoppen','6 geplante Einheiten = −11 Nahrung/R','Zeigen'),hi=True,icon='☀'),
 wcard('Flut','Chance 45 %','warn','Beginn <b>R102</b> · wächst 3 R, sinkt 3 R<br>Betrifft: Eichenau, Salzbach (Flussnähe ≤ 3)',
  'Felder am Fluss werden Wasser: Gebäude <b class="bad">−50 % HP</b>, Farmen dort ohne Ertrag, Einheiten versetzt.',
  act('ok','Damm bauen','Architekt am Ufer · 80 Holz 150 Stein','Zeigen')+
  act('ok','Einheiten wegziehen','5 Einheiten im Gefahrenbereich','Zeigen')+
  act('ok','Auto-Reparatur einschalten','10 % HP pro Runde, halber Preis','Ein'),icon='🌊'),
 wcard('Seuche','Chance 35 %','warn','Beginn <b>R101</b> · Dauer 3 R<br>Mitte: Salzbach · Radius 4',
  'Einheiten im Radius <b class="bad">−15 % HP</b> (Medizin erforscht), kein Heilen außerhalb von Städten.',
  act('ok','Truppen heimführen','9 Einheiten in Salzbach heilen 30 %/R','Zeigen')+
  act('mid','Wohnhaus bauen','heilt in der Stadt schneller (Salzbach hat keins)','Bauen')+
  act('ok','Medizin','schon erforscht: Schaden 15 % statt 20 %',''),icon='☠'),
 wcard('Meteoriten','sicher','good','Einschläge <b>R103</b> · sichtbar ab R101<br>4 Ringe, Radius 1 · Himmelsereignis',
  'Einheiten im Ring <b class="bad">−60 % HP</b>, Gebäude <b class="bad">−50 % HP</b>. Krater bringen +500 Eisen.',
  act('ok','Ringe auf der Karte ansehen','Nächster Ring: 2 Felder neben einer Farm','Zeigen')+
  act('ok','Einheiten aus Ringen ziehen','3 Einheiten betroffen','Zeigen')+
  act('ok','Bergarbeiter bereitstellen','Krater abbauen: +500 Eisen je Krater','Zeigen'),icon='☄'),
 wcard('Nebel','Chance 60 %','warn','Beginn <b>R100</b> · 3 R · alle Spieler',
  'Sicht <b>12 → 6 Felder</b>, für alle gleich.',
  act('no','Kein Gegenmittel','trifft alle gleich, endet nach 3 R','')+
  act('ok','Späher an die Grenze','sieht mit Sicht +2 weiter','Zeigen'),icon='🌫'),
 wcard('Reiche Ernte','Chance 55 %','good','Beginn <b>R100</b> · 5 R · Eichenau (9 Farmen)',
  'Nahrung <b class="good">+30 %</b> in der Region (+45/R).',
  act('ok','Überschuss tauschen','Markt 2:1, vor dem nächsten Verderben','Tauschen')+
  act('ok','Einheiten ausbilden','Nahrung für 5 Soldaten mehr','Zeigen'),icon='🌾'),
 wcard('Fund (Ruine)','Chance 40 %','good','Beginn <b>R101</b> · 14 bis 24 Felder entfernt',
  'Ruine mit altem Wissen: <b>Technologie deiner Epoche</b>, ohne Forschung.',
  act('ok','Späher losschicken','1 Reiter in Eichenau bereit','Zeigen')+
  act('ok','Bibliothek vorhanden','sonst geht Wissen verloren',''),icon='✦'),
]
legend=('<div class="wc" style="background:#141b27"><h4><span>So liest du das</span></h4><div class="meta" style="font-size:12.5px;line-height:1.5">'
 '<b class="gold">Chance</b>: wie wahrscheinlich es kommt. Eine Runde vorher steht es fest, oder es gibt Entwarnung.<br>'
 '<span class="good">✓</span> geht jetzt · <span class="warn">!</span> mit Bedingung · <span class="bad">✗</span> geht nicht, Grund steht dabei<br>'
 '<b class="gold">Nichts tun</b> geht immer. Schäden sind gedeckelt.</div></div>')
inner=(H('Wetterbericht · Runde 96','Vorhersagen für deine Städte · gleiches Los für alle Spieler')+
 '<div class="tabs" style="position:absolute;right:18px;top:18px"><span>Bericht</span><span class="on">Wetter · 6</span><span>Verlauf</span></div>'
 '<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:10px;margin-top:10px">'+''.join(cards)+legend+'</div>'
 '<div class="row sp xs muted" style="margin-top:10px"><span>Entwurf zeigt alle Arten zugleich. Im Spiel liegen meist 0 bis 2 Vorhersagen vor.</span><span>Eine Karte antippen öffnet die Entscheidung (Bild 2 und 6).</span></div>')
F.append(frame('sc01',mapbg()+modal(inner,t=16,h=688),tag(1,'Wetterbericht: alle Vorhersagen mit Handlungen')))

# =============== sc02 Duerre im Detail
bars_no=[('R98',18.4),('R99',13.1),('R100',13.2),('R101',13.4),('R102',13.6),('R103',13.7),('R104',13.9),('R105',14.2)]
bars_yes=[18.4,18.6,18.8,19.0,19.1,19.3,19.5,19.8]
mx=20.0
bh=''
for (lbl,v),w in zip(bars_no,bars_yes):
    bh+=f'<div><span>{w:.1f}k</span><i class="g" style="height:{w/mx*100:.0f}px;width:46%;display:inline-block"></i></div>'
chart='<div style="display:flex;gap:6px;align-items:flex-end;height:150px;border-bottom:1px solid rgba(255,255,255,.2)">'
for (lbl,v),w in zip(bars_no,bars_yes):
    chart+=(f'<div style="flex:1;display:flex;gap:3px;align-items:flex-end;justify-content:center;height:100%">'
            f'<div style="width:44%;display:flex;flex-direction:column;align-items:center;font-size:9.5px;color:var(--bad)">{v:.1f}<i style="display:block;width:100%;height:{v/mx*125:.0f}px;background:var(--bad);border-radius:3px 3px 0 0"></i></div>'
            f'<div style="width:44%;display:flex;flex-direction:column;align-items:center;font-size:9.5px;color:var(--good)">{w:.1f}<i style="display:block;width:100%;height:{w/mx*125:.0f}px;background:var(--good);border-radius:3px 3px 0 0"></i></div></div>')
chart+='</div><div class="xl" style="margin-top:3px">'+''.join(f'<span>{l}</span>' for l,_ in bars_no)+'</div>'
left=(P('Was kommt','<div class="mod"><div>Beginn / Dauer<small>Vorhersage seit R96 · Chance 70 %, Gewissheit in R98</small></div><b>R99 · 6 Runden</b></div>'
  '<div class="mod"><div>Betroffene Städte<small>Region um die Hauptstadt, Radius 14</small></div><b>Eichenau, Salzbach</b></div>'
  '<div class="mod"><div>Nahrungsertrag<small>15 von 22 Farmen in der Region</small></div><b class="bad">−40 % (−105/R)</b></div>'
  '<div class="mod"><div>Verderben beim Start<small>30 % des Vorrats 18.400, mindestens 5 R Unterhalt bleiben</small></div><b class="bad">−5.520</b></div>'
  '<div class="mod"><div>Wasser<small>Ufer-Felder trocknen 5 R, Boote stranden</small></div><b>1 Ring</b></div>','')+
 '<div class="panel" style="margin-top:10px"><h3>Nahrungsvorrat in Tausend</h3>'+chart+
 '<div class="row xs" style="margin-top:6px;gap:14px"><span><span class="pill" style="background:var(--bad)"></span> ohne Maßnahme</span><span><span class="pill" style="background:var(--good)"></span> mit Speicher (kein Verderben, Unterhalt −10 %)</span></div></div>')
right=('<div class="panel big" style="border-color:var(--gold)"><h3>Was du tun kannst</h3>'
 +act('ok','Speicher bauen (Wahrzeichen) · in Eichenau','Verhindert das Verderben ganz: +5.520 Nahrung. Senkt Unterhalt um 10 % (wie heute). Kosten 300 Holz, 300 Stein, 100 Eisen · 1 Architekt, 2 Aktionen · Platz frei (Stufe 6)','Bauen')
 +act('ok','Nahrung vor dem Verderben tauschen','Markt (Technologie Trade): 6.000 Nahrung → 3.300 Eisen (2:1, +300 durch Wohnhaus neben dem Markt). Danach verdirbt weniger.','Tauschen')
 +act('mid','Nahrung nachkaufen, wenn es eng wird','Markt: 2 Holz → 1 Nahrung. Nur nötig, falls der Vorrat unter 5 Runden Unterhalt fällt (hier nicht der Fall).','Zeigen')
 +act('ok','Ausbildung stoppen','6 geplante Einheiten würden 11 Nahrung pro Runde mehr essen. Nichts ausbilden spart 66 über die Dürre.','Zeigen')
 +act('no','Fischerboote einsetzen','braucht Technologie Fishing (Epoche 2, Forschung 6 Runden). Boote stranden außerdem, wenn das Wasser weicht.','Erforschen')
 +'</div><div class="row" style="margin-top:10px"><span class="btn" style="flex:1">Nichts tun (Aussitzen)</span><span class="btn pri" style="flex:1">Zur Entscheidung ▶</span></div>')
inner=(H('Dürre · Runde 99 bis 104','Wetterbericht, Runde 96 · die Zahlen sind für deine Städte berechnet')+
 '<div class="row" style="align-items:flex-start;gap:14px;margin-top:12px"><div style="width:470px">'+left+'</div><div style="flex:1">'+right+'</div></div>')
F.append(frame('sc02',mapbg()+modal(inner),tag(2,'Wetterbericht: Dürre mit Zahlen und Gegenmitteln')))

# =============== sc03 frueh: nichts moeglich
def tnode(name,sub,st):
    c={'ok':'var(--good)','no':'var(--bad)','mid':'var(--warn)'}[st]
    m={'ok':'✓ erforscht','no':'✗ fehlt','mid':'! nächster Schritt'}[st]
    return f'<div class="card" style="flex:1;border-color:{c};padding:8px 10px"><b>{name}</b><div class="xs muted">{sub}</div><div class="xs" style="color:{c}">{m}</div></div>'
arr='<div style="align-self:center;color:var(--gold);font-size:18px">→</div>'
path=('<div class="row" style="gap:8px;align-items:stretch">'+tnode('Quarrying · Masonry','Epoche 1 · 8 Runden','ok')+arr+tnode('Sawmilling','Epoche 1 · 4 Runden','ok')+arr
 +tnode('Forestry','Epoche 2 · 7 Runden','mid')+arr+tnode('Shipbuilding','Epoche 2 · 7 Runden','no')+arr+tnode('Hydraulics','Epoche 2 · 9 Runden · Damm','no')+'</div>'
 '<div class="xs muted" style="margin-top:6px">Mit einer Universität ≈ 23 Forschungsrunden bis zum Damm (Forestry 7 + Shipbuilding 7 + Hydraulics 9). Bibliothek und zweite Universität verkürzen das.</div>')
inner=(H('Wetterbericht · Runde 62','Flut-Vorhersage · Chance 50 % · Beginn R65 · 3 Ringe bis R67')+
 '<div class="row" style="align-items:flex-start;gap:14px;margin-top:12px"><div style="width:420px">'
 +P('Was kommt','<div class="mod"><div>Betroffen<small>Felder bis 3 neben Wasser</small></div><b>Eichenau: 4 Farmen</b></div>'
  '<div class="mod"><div>Gebäude<small>keines wird zerstört</small></div><b class="bad">−50 % HP</b></div>'
  '<div class="mod"><div>Einheiten<small>ertrinken nie, werden aufs nächste trockene Feld gesetzt</small></div><b>versetzt</b></div>'
  '<div class="mod"><div>Ertrag<small>Farmen im Wasser liefern nichts, solange es steht</small></div><b class="bad">etwa −200 Nahrung</b></div>','')
 +'<div class="panel" style="margin-top:10px;border-color:var(--warn)"><h3>Ehrlich gesagt</h3><div class="sm">Der Damm braucht die Technologie <b>Hydraulics</b> (Epoche 2). Du bist in Epoche 1. Fluten gibt es erst ab Runde 60, und die erste kostet dich nur einige Farmen. <b class="gold">Du kannst gerade nichts bauen, aber:</b></div></div></div>'
 '<div style="flex:1"><div class="panel big" style="border-color:var(--gold)"><h3>Was jetzt geht</h3>'
 +act('ok','Einheiten wegziehen','5 Einheiten stehen im Gefahrenbereich (bis 3 Felder am Fluss). Die Karte zeigt sie.','Zeigen')
 +act('ok','Auto-Reparatur einschalten','Beschädigte Gebäude erholen 10 % pro Runde zum halben Preis: nach 5 Runden wieder voll.','Ein')
 +act('ok','Vorrat bleibt unberührt','Eine Flut vernichtet keine Nahrung. Nur die Farmen im Wasser pausieren.','')
 +act('no','Damm bauen','braucht Technologie Hydraulics (Epoche 2).','Bauen')
 +'</div><div class="row" style="margin-top:10px"><span class="btn" style="flex:1">Nichts tun (Aussitzen)</span><span class="btn pri" style="flex:1">Gefahrenbereich zeigen</span></div></div></div>'
 '<div class="panel" style="margin-top:12px"><h3>Weg zum Damm (für die nächste Flut)</h3>'+path+'</div>')
F.append(frame('sc03',mapbg()+modal(inner),tag(3,'Wetterbericht früh im Spiel: nichts baubar, das geht trotzdem')))

# =============== sc04/05 Handy
def phone_map_hud(rnd):
    return mapbg()+'<div class="top" style="height:46px;gap:4px;padding:0 8px"><div class="res" style="min-width:60px"><b>2.140</b><span class="muted">Holz</span></div><div class="res" style="min-width:60px"><b>18.4k</b><span class="muted">Nahrung</span></div><div style="flex:1"></div><div class="chip warn" style="height:30px;font-size:13px">☀ 6</div><div class="chip on" style="height:30px;font-size:13px">R'+str(rnd)+'</div></div><div class="dim"></div>'
def pcard(name,prob,pcls,meta,acts,hi=False):
    return (f'<div class="wc{" hi" if hi else ""}" style="padding:8px 10px"><h4><span>{name}</span><span class="prob {pcls}">{prob}</span></h4><div class="meta">{meta}</div>{acts}</div>')
sheet1=('<div class="sheet" style="top:70px"><div class="grab"></div><div class="row sp"><b style="font:600 19px Georgia,serif;color:var(--gold)">Wetterbericht · R96</b><span class="btn s">✕</span></div>'
 '<div class="xs muted" style="margin:2px 0 8px">6 Vorhersagen · gleiches Los für alle · tippen für Details</div><div class="col" style="gap:7px;overflow:hidden;height:600px">'
 +pcard('☀ Dürre','70 %','warn','Beginn R99 · 6 R · Eichenau, Salzbach<br>Nahrung −40 %, <b class="bad">30 % Vorrat verdirbt</b>',act('ok','Speicher bauen','verhindert Verderben','Bauen')+act('ok','Nahrung tauschen','Markt 2:1','Tauschen'),True)
 +pcard('🌊 Flut','45 %','warn','Beginn R102 · 3 Ringe<br>Gebäude −50 % HP',act('ok','Damm bauen','Architekt am Ufer','Zeigen')+act('ok','Einheiten wegziehen','5 im Bereich','Zeigen'))
 +pcard('☠ Seuche','35 %','warn','Beginn R101 · 3 R · Radius 4 um Salzbach',act('ok','Truppen heimführen','heilen 30 %/R','Zeigen'))
 +pcard('☄ Meteoriten','sicher','good','R103 · 4 Ringe · ab R101 sichtbar',act('ok','Einheiten aus Ringen ziehen','3 betroffen','Zeigen'))
 +'<div class="xs muted" style="text-align:center">▼ weitere: Nebel, Reiche Ernte, Fund</div></div></div>')
F.append(frame('sc04',phone_map_hud(96)+sheet1,tag(4,'Handy: Liste im Bottom-Sheet'),phone=True))
sheet2=('<div class="sheet"><div class="grab"></div><div class="row sp"><span class="btn s">◀ Liste</span><b style="font:600 18px Georgia,serif;color:var(--gold)">☀ Dürre · R99</b><span class="prob warn">70 %</span></div>'
 '<div class="row" style="gap:6px;margin:8px 0"><div class="kpi" style="flex:1"><b class="bad">−5.520</b><span>Verderben</span></div><div class="kpi" style="flex:1"><b class="bad">−105</b><span>Nahrung/Runde</span></div><div class="kpi" style="flex:1"><b>6 R</b><span>Dauer</span></div></div>'
 '<div class="row xs" style="gap:8px;margin-bottom:8px"><div class="card" style="flex:1;padding:8px"><div class="muted">Vorrat nach Start, Aussitzen</div><b class="bad" style="font-size:16px">12.880</b><div class="bar r" style="margin-top:5px"><i style="width:65%"></i></div></div><div class="card on" style="flex:1;padding:8px"><div class="muted">mit Speicher</div><b class="good" style="font-size:16px">18.400</b><div class="bar g" style="margin-top:5px"><i style="width:93%"></i></div></div></div>'
 '<div class="sub" style="font-size:11px">Was du tun kannst</div>'
 +act('ok','Speicher bauen','Eichenau · 300 Holz 300 Stein 100 Eisen. Stoppt das Verderben: +5.520 Nahrung.','Bauen')
 +act('ok','Nahrung tauschen','6.000 Nahrung → 3.300 Eisen (Markt)','Tauschen')
 +act('ok','Ausbildung stoppen','6 Einheiten = −11 Nahrung/R','Zeigen')
 +act('no','Fischerboote','braucht Technologie Fishing','')
 +'<div class="row" style="margin-top:10px"><span class="btn" style="flex:1;font-size:14px">Aussitzen</span><span class="btn pri" style="flex:1;font-size:14px">Entscheiden ▶</span></div></div>')
F.append(frame('sc05',phone_map_hud(96)+sheet2,tag(5,'Handy: Dürre-Details'),phone=True))

# =============== sc06 Entscheidungsfenster Duerre
def choice(title,sub,rows,sel=False,btn='Wählen'):
    return (f'<div class="card{" on" if sel else ""}" style="flex:1;display:flex;flex-direction:column;gap:6px"><div class="row sp"><b style="font-size:16px">{title}</b></div>'
            f'<div class="xs muted" style="min-height:48px">{sub}</div>'+''.join(f'<div class="mod" style="padding:5px 0"><div>{a}</div><b class="{c}">{v}</b></div>' for a,v,c in rows)+
            f'<div style="flex:1"></div><span class="btn{" pri" if sel else ""}" style="width:100%">{btn}</span></div>')
inner=(H('Dürre in 3 Runden: was tust du?','Entscheidung vor dem Beginn · du kannst bis zum Start jederzeit ändern · kein Zeitdruck')+
 '<div class="row" style="align-items:stretch;gap:12px;margin-top:12px">'
 +choice('Nahrung tauschen','Markt (Trade): einen Teil in Eisen umwandeln, bevor er verdirbt. Der Rest verdirbt zu 30 %.',
   [('Getauscht','6.000 Nahrung','muted'),('Du bekommst','3.300 Eisen','good'),('Verdirbt (30 % von 12.400)','−3.720','bad'),('Vorrat danach','8.680','muted'),('Kosten','kein Bau','muted')],btn='6.000 tauschen')
 +choice('Speicher bauen','Wahrzeichen in Eichenau (Stufe 6, Platz frei). Kein Verderben, Unterhalt −10 %.',
   [('Verdirbt','0','good'),('Vorrat danach','18.400','good'),('Kosten','300 H 300 S 100 E','warn'),('Architekt','1 · 2 Aktionen','muted'),('Danach dauerhaft','Unterhalt 96 → 84','good')],sel=True,btn='Speicher bauen')
 +choice('Aussitzen','Nichts tun. Der Standard, wenn du nicht wählst. Es kann dich nie in Hunger stürzen.',
   [('Verdirbt (30 % von 18.400)','−5.520','bad'),('Vorrat danach','12.880','muted'),('Mindestens bleiben','5 R Unterhalt','muted'),('Kosten','0','good'),('Ertrag in der Dürre','−105/R','bad')],btn='Aussitzen')
 +'</div><div class="panel" style="margin-top:12px"><h3>Vergleich nach 7 Runden (R105)</h3><table class="tbl"><tr><th></th><th class="n">Nahrung</th><th class="n">Eisen</th><th class="n">Holz/Stein</th><th class="n">Unterhalt</th><th>Bemerkung</th></tr>'
 '<tr><td>Aussitzen</td><td class="n bad">14.200</td><td class="n">640</td><td class="n">unverändert</td><td class="n">96</td><td class="xs muted">Netto +173 pro Runde während der Dürre, +278 danach</td></tr>'
 '<tr><td>Tauschen (6.000)</td><td class="n warn">10.000</td><td class="n good">3.940</td><td class="n">unverändert</td><td class="n">96</td><td class="xs muted">Eisen bleibt, nur 3.720 statt 5.520 verderben</td></tr>'
 '<tr><td><b>Mit Speicher</b></td><td class="n good">19.800</td><td class="n">540</td><td class="n bad">−300 / −300</td><td class="n good">84</td><td class="xs muted">+5.600 Nahrung gegenüber Aussitzen, bleibt für alle künftigen Dürren</td></tr></table></div>'
 '<div class="xs muted" style="margin-top:8px">Hinweis: Der Nahrungsvorrat gehört dem Spieler, nicht einer Stadt: ein Speicher (ein Wahrzeichen je Spieler) schützt den ganzen Vorrat. Zahlen sind ein Beispiel, die Vorhersage rechnet sie live.</div>')
F.append(frame('sc06',mapbg()+modal(inner),tag(6,'Entscheidungsfenster Dürre mit Folgen-Vorschau')))

# =============== sc07-09 Flut
g,RA,RB=base_world()
SRC=RA+RB
CITYSET=set(CITIES.values())
DAM=[(12,11)]
def flood_scene(maxring,phase):
    s=tiles_html(g)
    ring=flood_rings(g,SRC,maxring,DAM,CITYSET) if maxring>0 else {}
    ringfull=flood_rings(g,SRC,3,DAM,CITYSET)
    if phase=='warn':
        for p in ringfull: s+=ov(p[0],p[1],'warnz')
    for p in ring: s+=ov(p[0],p[1],'fl' if ring[p]<maxring else 'fl2')
    s+=cities_html()+farms_html()
    s+=bld(DAM[0][0],DAM[0][1],'dam','D')
    return s,ring,ringfull
# ---- sc07 Warnung R141
s,ring,rf=flood_scene(0,'warn')
for p in [(7,2),(9,6),(11,9),(13,14),(26,10),(30,8),(34,5),(21,13)]:
    s+=lab(p[0],p[1],'▲',6,-4,'color:#9ed3ff;font-size:20px')
s+=unit(10,9,'S')+unit(11,8,'S')+unit(23,9,'S')+unit(23,12,'B','boat')+unit(24,11,'S')
s+=lab(3,12,'Fluss Nordwest: Pegel steigt',0,0,'font-size:13px;color:#cfe8ff')+lab(24,14,'Fluss Ost: Pegel steigt',0,0,'font-size:13px;color:#cfe8ff')
s+=lab(12,11,'Damm',-6,-18,'color:#e9edf2')
banner=('<div class="banner"><span style="font-size:20px">🌊</span><div><b>Hochwasser-Warnung · Pegel steigt</b><div class="xs muted">Beginn morgen (R142) · bis zu 3 Felder breit an beiden Flüssen · schraffiert = Gefahrenbereich</div></div></div>')
side=('<div class="panel abs" style="right:14px;top:128px;width:300px;z-index:6;background:var(--solid)"><h3>Das kannst du jetzt tun</h3>'
 +act('ok','Damm steht bei Eichenau','schützt Felder bis 2 Felder um den Damm','')
 +act('ok','5 Einheiten wegziehen','stehen im Gefahrenbereich (markiert)','Zeigen')
 +act('ok','Auto-Reparatur ist an','Gebäude erholen 10 % pro Runde','')
 +act('mid','Salzbach: kein Damm','2 Architekten frei · Bau am Ufer','Zeigen')
 +'<div class="xs muted" style="margin-top:6px">Nichts tun ist erlaubt: nichts wird zerstört.</div></div>')
F.append(frame('sc07',mapbg()+s+topbar(141,extra='<div class="chip" style="border-color:var(--warn);color:var(--warn)">🌊 Flut morgen</div>')+banner+side+endturn(),tag(7,'Flut 1/3 · Runde 141: Warnung, Pegel steigt an mehreren Flüssen')))

# ---- sc08 R143 Ring 2
s,ring,rf=flood_scene(2,'grow')
wet=set(ring)|set(SRC)
moves=[]; taken=set()
for p in [(10,9),(11,8),(23,11),(24,11)]:
    if p in ring:
        n=nearest_dry(g,p,wet,taken); taken.add(n); moves.append((p,n))
for p,n in moves:
    s+=unit(p[0],p[1],'S','gh')+line(p[0],p[1],n[0],n[1],'d')+unit(n[0],n[1],'S')
s+=unit(23,12,'B','boat')+unit(22,12,'B','boat')
dmg=[p for p in FARMS_OWN+FARMS_EN if p in ring]
for p in dmg: s+=hp(p[0],p[1],50,'w')
prot=[p for p in FARMS_OWN if p not in ring and md(p,DAM[0])<=2]
for p in prot: s+=lab(p[0],p[1],'🛡',8,-14,'font-size:15px')
s+=lab(12,11,'Damm hält',-10,-18,'color:#e9edf2')
s+=lab(21,14,'Boote fahren in die überflutete Fläche',0,0,'font-size:12px;color:#cfe8ff')
panel=('<div class="panel abs" style="left:14px;bottom:44px;width:262px;z-index:6;background:var(--solid)"><h3>Hochwasser · Tag 2 von 6</h3>'
 '<div class="mod"><div>Pegel</div><b class="warn">Ring 2 von 3</b></div>'
 f'<div class="mod"><div>Beschädigt</div><b class="bad">{len(dmg)} Gebäude −50 %</b></div>'
 f'<div class="mod"><div>Ohne Ertrag</div><b class="bad">{len(dmg)} Farmen</b></div>'
 f'<div class="mod"><div>Versetzt</div><b>{len(moves)} Einheiten</b></div>'
 f'<div class="mod"><div>Damm hält</div><b class="good">{len(prot)} Farmen</b></div>'
 '<div class="xs muted" style="margin-top:6px">Auch Rotstein (Rotland) steht im Wasser: gleiches Los.</div></div>')
F.append(frame('sc08',mapbg()+s+topbar(143,extra='<div class="chip" style="border-color:var(--bad);color:var(--bad)">🌊 Flut · Tag 2/6</div>')+panel+endturn(),tag(8,'Flut 2/3 · Runde 143: Ringe an mehreren Flüssen, Schäden, versetzte Einheiten')))

# ---- sc09 R147 Rueckgang + Schlamm
s=tiles_html(g)
ringfull=flood_rings(g,SRC,3,DAM,CITYSET)
mudt=[p for p in ringfull if g[p]=='g' and min(md(p,c) for c in CITYSET)<=5]
for p in mudt: s+=ov(p[0],p[1],'mud')
s+=cities_html()+farms_html()+bld(DAM[0][0],DAM[0][1],'dam','D')
for p in [q for q in FARMS_OWN+FARMS_EN if q in ringfull]: s+=hp(p[0],p[1],70,'w')
s+=unit(10,9,'S')+unit(11,8,'S')+unit(23,11,'S')+unit(24,11,'S')
nm=len([p for p in ringfull if g[p]=='f'])
occupied=set(FARMS_OWN+FARMS_EN)|CITYSET|set(DAM)|{(10,9),(11,8),(23,11),(24,11)}
chosen=[]
for p in sorted(mudt,key=lambda q:(q[0]//9,q[1])):
    if any(md(p,o)<=1 for o in occupied): continue
    if any(md(p,c)<9 for c in chosen): continue
    chosen.append(p)
for p in chosen[:4]: s+=lab(p[0],p[1],'Schlamm +20 %',-24,8,'font-size:11px;color:#f3d9b8',True)
panel=('<div class="panel abs" style="left:14px;bottom:44px;width:262px;z-index:6;background:var(--solid)"><h3>Hochwasser vorbei · R147</h3>'
 '<div class="mod"><div>Gelände</div><b class="good">alles zurück</b></div>'
 f'<div class="mod"><div>Schlamm<small>nur Gras bei Städten</small></div><b class="good">{len(mudt)} Felder</b></div>'
 f'<div class="mod"><div>Kein Schlamm<small>Wald, Berg, fern der Städte</small></div><b class="muted">{nm}+ Felder</b></div>'
 '<div class="mod"><div>Gebäude</div><b class="warn">70 % HP, +10 %/R</b></div>'
 '<div class="xs muted" style="margin-top:6px"><span class="pill" style="background:#9a6a3a"></span> braun: Farmen dort +20 % Nahrung, 10 R.</div></div>')
F.append(frame('sc09',mapbg()+s+topbar(147,'19.060','+296',extra='<div class="chip" style="border-color:var(--good);color:var(--good)">Schlamm · noch 10 R</div>')+panel+endturn(),tag(9,'Flut 3/3 · Runde 147: Rückgang, Schlamm nur auf Farmland')))

# =============== sc10 Duerre auf der Karte
def drought_world():
    g={(x,y):'g' for x in range(COLS) for y in range(ROWS)}
    for y in range(0,5):
        for x in range(14,19): g[(x,y)]='w'
    for y in range(5,11):
        for x in (17,18): g[(x,y)]='w'
    for y in range(11,20):
        for x in range(14,21): g[(x,y)]='w'
    for y in range(0,5):
        for x in range(19,21): g[(x,y)]='w'
    def blob(cx,cy,rx,ry,c):
        for x in range(COLS):
            for y in range(ROWS):
                if ((x-cx)/rx)**2+((y-cy)/ry)**2<=1 and g[(x,y)]!='w': g[(x,y)]=c
    blob(4,15,3.2,2.2,'f'); blob(6,3,3,1.6,'f'); blob(31,3,4,2.4,'m'); blob(28,15,3,2.5,'f'); blob(1,6,1.5,2,'m')
    return g
gd=drought_world()
DR=(10,8); REG=14
shore=set()
for p,c in gd.items():
    if c!='w' or md(p,DR)>REG: continue
    if any(gd.get((p[0]+dx,p[1]+dy),'w') in ('g','f','m') for dx,dy in ((1,0),(-1,0),(0,1),(0,-1))): shore.add(p)
s=tiles_html(gd,sandset=shore)
import math
s+=f'<div class="ov" style="left:{(DR[0]-REG)*T+T//2}px;top:{(DR[1]-REG)*T+T//2}px;width:{2*REG*T}px;height:{2*REG*T}px;border-radius:50%;border:2px dashed rgba(240,179,90,.8);pointer-events:none"></div>'
s+=bld(10,8,'cap','E')+lab(10,8,'Eichenau',-20,-24,'',True)
s+=bld(13,13,'cap','N')+lab(13,13,'Nordhafen',-70,-24,'',True)+bld(13,12,'hs','H')
s+=bld(22,8,'cap e','R')+lab(22,8,'Rotstein',-20,-24,'color:#ffd0d0',True)
for p in [(9,10),(11,10),(10,10),(8,8),(12,8),(11,6),(9,6),(7,9)]: s+=bld(p[0],p[1],'farm','F')
for p in [(23,9),(21,9),(22,10),(24,8)]: s+=bld(p[0],p[1],'farm e','F')
s+=unit(14,12,'B','boat')+lab(14,12,'gestrandet',-14,26,'font-size:11.5px;color:#ffe2b0',True)
s+=unit(17,17,'B','boat')+lab(17,17,'Fischboot: schwimmt',-30,26,'font-size:11.5px',True)
s+=unit(16,7,'S')+unit(17,7,'S')+unit(18,7,'S')+unit(19,7,'S')+line(16,7,19,7,'d')
s+=lab(16,6,'Landbrücke: zu Fuß nach Rotstein',-40,-26,'font-size:12px;color:#ffe2b0',True)
s+='<div class="callout l" style="left:690px;top:150px">Meerenge trocknet: 2 Felder breit, 5 Runden lang</div>'
s+='<div class="callout t" style="left:200px;top:560px">Dürre-Region (Radius 14 um die Hauptstadt)</div>'
food=('<div class="chip" style="border-color:var(--bad);color:var(--bad);height:38px">Vorrat 13.226 · <b>−5.520 verdorben (30 %)</b></div>'
      '<div class="chip" style="border-color:var(--warn);color:var(--warn);height:38px">☀ Dürre · noch 4 Runden</div>')
panel=('<div class="panel abs" style="right:14px;top:70px;width:300px;z-index:6;background:var(--solid)"><h3>Dürre · Runde 101 von 99 bis 104</h3>'
 '<div class="mod"><div>Nahrungsertrag<small>15 von 22 Farmen</small></div><b class="bad">−40 %</b></div>'
 '<div class="mod"><div>Wasser<small>Ufer-Felder bleiben trocken</small></div><b class="warn">noch 3 R</b></div>'
 '<div class="mod"><div>Verderben (einmalig, R99)<small>ein Speicher hätte es verhindert</small></div><b class="bad">−5.520</b></div>'
 '<div class="xs muted" style="margin-top:6px">Wenn das Wasser zurückkommt, werden Landeinheiten auf trockenen Feldern aufs nächste Land versetzt. Boote schwimmen wieder.</div></div>')
F.append(frame('sc10',mapbg()+s+topbar(101,'13.226','+173',food)+panel+endturn(),tag(10,'Dürre auf der Karte: Wasser weicht, Landbrücke, gestrandetes Boot, Verderben')))

# =============== sc11 Seuche
g,RA,RB=base_world()
SC=(22,10)
s=tiles_html(g)
s+=diamond(SC[0],SC[1],4,'ringm')
s+=cities_html()+farms_html()
s+=bld(23,9,'hs','W')
inside=[((19,8),'S',90,76),((20,12),'S',90,76),((24,8),'R',50,42),((25,10),'S',90,76),((23,13),'S',90,76),((18,10),'S',90,76)]
for (p,t,mx,hpv) in inside:
    s+=unit(p[0],p[1],t)+hp(p[0],p[1],hpv/mx*100,'w')
    s+=lab(p[0],p[1],f'−{round(mx*0.15)}',24,-2,'color:#ff8a7a;font-size:12px',True)
for p,t in [((13,9),'S'),((14,11),'S'),((29,8),'S')]: s+=unit(p[0],p[1],t)+hp(p[0],p[1],100)
s+=line(19,8,21,9,'d')+line(18,10,21,10,'d')+line(25,10,23,10,'d')+line(20,12,21,11,'d')
s+=lab(22,10,'Radius 4',-26,-170,'font-size:12px;color:#ffd0c8',True)
s+='<div class="callout r" style="left:520px;top:236px">In der Stadt heilen sie 30 %/R, mit Wohnhaus (W) 40 %</div>'
s+='<div class="callout t" style="left:1020px;top:330px;max-width:190px">Außerhalb der Stadt: 3 Runden kein Heilen</div>'
panel=('<div class="panel abs" style="left:14px;top:70px;width:372px;z-index:6;background:var(--solid)"><h3>Seuche · Salzbach · R101 bis R103</h3>'
 '<table class="tbl"><tr><th>Einheit</th><th class="n">vorher</th><th class="n">jetzt</th><th class="n">danach</th></tr>'
 '<tr><td>Söldner (S)</td><td class="n">90</td><td class="n bad">76 (−14)</td><td class="n good">90</td></tr>'
 '<tr><td>Reiter (R)</td><td class="n">50</td><td class="n bad">42 (−8)</td><td class="n good">50</td></tr>'
 '<tr><td>(S) ohne Medizin</td><td class="n">90</td><td class="n bad">72 (−18)</td><td class="n good">90</td></tr></table>'
 '<div class="xs muted" style="margin-top:6px">„danach“ = nach 1 Runde in der Stadt (30 %). 6 Einheiten betroffen · mindestens 1 HP bleibt · Städtewachstum pausiert 3 R · kein Gebäudeschaden</div></div>')
act_panel=('<div class="panel abs" style="right:14px;top:70px;width:290px;z-index:6;background:var(--solid)"><h3>Das kannst du tun</h3>'
 +act('ok','Truppen heimführen','6 Einheiten in 1 bis 4 Feldern Abstand','Zeigen')
 +act('mid','Wohnhaus in Eichenau bauen','heilt dort schneller (60 Holz, 40 Stein)','Bauen')
 +act('ok','Medizin ist erforscht','Schaden 15 % statt 20 %','')
 +act('no','Modern medicine','braucht Epoche 3 (Electricity)','')+'</div>')
F.append(frame('sc11',mapbg()+s+topbar(101,extra='<div class="chip" style="border-color:var(--bad);color:var(--bad)">☠ Seuche · 3 Runden</div>')+panel+act_panel+endturn(),tag(11,'Seuche: Radius um Salzbach, −15 % HP, Heilen nur in Städten')))

# =============== sc12/13 Meteoriten
g,RA,RB=base_world()
IMP=[(9,13),(22,11),(32,14),(17,16)]
s=tiles_html(g)+cities_html()+farms_html()
s+=unit(9,14,'S')+unit(21,11,'S')+unit(23,11,'S')+unit(32,13,'S','e')
for p in IMP:
    s+=diamond(p[0],p[1],1,'ringm')+lab(p[0],p[1],'Einschlag in 2 R',(62 if p[0]<30 else -160),6,'color:#fff;font-size:12px',True)
s+='<div class="callout r" style="left:70px;top:455px;max-width:200px">Gebäude im Ring: −50 % HP (Farm)</div>'
s+='<div class="callout r" style="left:560px;top:420px;max-width:210px">Einheiten im Ring: −60 % HP, nie tot</div>'
banner=('<div class="banner" style="border-color:var(--bad)"><span style="font-size:20px">☄</span><div><b>Himmelsereignis: Meteoriten · Einschlag in 2 Runden</b><div class="xs muted">4 Ringe, Radius 1 · Mindestabstand 6 Felder · nie die Hauptstadt</div></div></div>')
side=('<div class="panel abs" style="right:14px;top:128px;width:300px;z-index:6;background:var(--solid)"><h3>Das kannst du jetzt tun</h3>'
 +act('ok','3 Einheiten aus Ringen ziehen','bis zum Einschlag R103','Zeigen')
 +act('ok','Bergarbeiter bereithalten','Krater ergeben +500 Eisen (Meteoreisen)','Zeigen')
 +act('ok','Auto-Reparatur ist an','Gebäude erholen 10 % pro Runde','')
 +'<div class="xs muted" style="margin-top:6px">Stadtzentrum im Ring: −50 % HP ohne Folgen (nicht reparierbar, entscheidet nicht über die Eroberung).</div></div>')
F.append(frame('sc12',mapbg()+s+topbar(101,extra='<div class="chip" style="border-color:var(--bad);color:var(--bad)">☄ Einschlag in 2 R</div>')+banner+side+endturn(),tag(12,'Meteoriten 1/2 · Runde 101: vier Ringe mit Zähler')))
s=tiles_html(g)+cities_html()+farms_html()
for p in IMP:
    s+=ov(p[0]-1,p[1],'warnz',style='background:rgba(0,0,0,.25);border:0')+ov(p[0]+1,p[1],'warnz',style='background:rgba(0,0,0,.25);border:0')+ov(p[0],p[1]-1,'warnz',style='background:rgba(0,0,0,.25);border:0')+ov(p[0],p[1]+1,'warnz',style='background:rgba(0,0,0,.25);border:0')
    s+=bld(p[0],p[1],'crat','Fe')+lab(p[0],p[1],'+500 Eisen',(40 if p[0]<30 else -96),8,'color:#ffe2b0;font-size:11.5px',True)
s+=hp(10,12,50,'w')+hp(22,10,50,'w')+unit(9,14,'S')+hp(9,14,40,'b')+unit(21,11,'S')+hp(21,11,40,'b')
s+=unit(12,15,'M')+line(12,15,9,13,'d')+lab(12,15,'Bergarbeiter geht hin',8,26,'font-size:11.5px',True)
s+=unit(32,13,'S','e')+hp(32,13,40,'b')
panel=('<div class="panel abs" style="right:14px;top:70px;width:310px;z-index:6;background:var(--solid)"><h3>Meteoriten · Runde 103</h3>'
 '<div class="mod"><div>Einschläge<small>vier, jeweils Radius 1</small></div><b>4 Krater</b></div>'
 '<div class="mod"><div>Deine Verluste<small>2 Einheiten auf 40 % HP</small></div><b class="bad">1 Farm, Stadtzentrum −50 %</b></div>'
 '<div class="mod"><div>Rotland<small>1 Einheit auf 40 % HP</small></div><b class="muted">kein Gebäude</b></div>'
 '<div class="mod"><div>Krater (Meteoreisen)<small>Feld mit Eisen, Bergarbeiter bauen ab</small></div><b class="good">4 × +500</b></div></div>')
F.append(frame('sc13',mapbg()+s+topbar(103,extra='<div class="chip" style="border-color:var(--warn);color:var(--warn)">Krater: 4 Eisenfelder</div>')+panel+endturn(),tag(13,'Meteoriten 2/2 · Runde 103: Krater mit Meteoreisen, Bergarbeiter unterwegs')))

# =============== sc14 Fund: Ruine + Dialog + Baum
def fog_html(g,sees):
    o=[]
    for (x,y) in g:
        if not sees(x,y): o.append(f'<div class="ov fg" style="left:{x*T}px;top:{y*T}px;width:{T}px;height:{T}px"></div>')
    return ''.join(o)
OWNC=[(9,10),(22,10)]
RUIN=(3,17); SCOUT=(5,16)
def seen_f(x,y): return any(md((x,y),c)<=12 for c in OWNC) or md((x,y),SCOUT)<=7
g,RA,RB=base_world()
s=tiles_html(g)+cities_html()+farms_html()+fog_html(g,seen_f)
s+=bld(RUIN[0],RUIN[1],'ruin','')+lab(RUIN[0],RUIN[1],'Ruine · Fund',-30,-26,'',True)
s+=unit(SCOUT[0],SCOUT[1],'R')
s+='<div class="callout l" style="left:236px;top:560px;max-width:250px">Dein Reiter hat die Ruine gesehen: sie erscheint erst jetzt auf der Karte (14 Felder von Eichenau)</div>'
def node(x,y,cls,name,sub): return f'<div class="node {cls}" style="left:{x}px;top:{y}px;width:140px">{name}<small>{sub}</small></div>'
def hline(x,y,w,dash=False): return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;border-top:2px {"dashed" if dash else "solid"} rgba(227,194,126,.7)"></div>'
def vline(x,y,h,dash=False): return f'<div style="position:absolute;left:{x}px;top:{y}px;height:{h}px;border-left:2px {"dashed" if dash else "solid"} rgba(227,194,126,.7)"></div>'
tree=('<div style="position:relative;height:190px;margin-top:6px">'
 +node(0,10,'ok2','Ironworking','Epoche 1 · erforscht')+node(0,110,'ok2','Bronze Weapons','Epoche 1 · erforscht')
 +node(165,10,'dn','Gunpowder','Epoche 2 · fehlt')+node(165,110,'dn','Siege Engineering','Epoche 2 · fehlt')
 +node(330,60,'fd','Artillery','Epoche 2 · GEFUNDEN')
 +node(500,60,'dn','Heavy Ordnance','Epoche 3 · braucht Siege Crews')
 +hline(140,32,25)+hline(140,132,25)+hline(305,32,12,True)+vline(317,32,52,True)+hline(317,84,13,True)+hline(305,132,12,True)+vline(317,84,48,True)+hline(470,84,30))
tree+='</div>'
dlg=('<div class="panel abs" style="left:530px;top:70px;width:730px;background:var(--solid);border-color:var(--gold);z-index:8;box-shadow:0 8px 40px rgba(0,0,0,.8)"><div class="row sp"><div>'
 '<div style="font:600 24px Georgia,serif;color:var(--gold)">Du hast gefunden: Artillery (Epoche 2)</div>'
 '<div class="sm muted">Alte Aufzeichnungen in der Ruine: sofort deine, ohne Forschung.</div></div><span class="badge good">neu</span></div>'
 +tree+
 '<div class="row" style="gap:12px;align-items:flex-start;margin-top:2px"><div class="panel" style="flex:1"><h3>Was du jetzt hast</h3><div class="sm">Die Kanone (Reichweite 4, stark gegen Gebäude) kann ausgebildet werden. <span class="muted">Forschen hätte 9 Runden gedauert.</span></div></div>'
 '<div class="panel" style="flex:1;border-color:var(--warn)"><h3>Die Lücke im Baum</h3><div class="sm">Gunpowder und Siege Engineering fehlen noch: erlaubt. Heavy Ordnance (Epoche 3) bleibt gesperrt.</div></div></div>'
 '<div class="row sp" style="margin-top:10px"><span class="btn">Im Baum zeigen</span><span class="btn pri">Weiter</span></div></div>')
F.append(frame('sc14',mapbg()+s+topbar(77,extra='<div class="chip" style="border-color:var(--good);color:var(--good)">✦ Fund</div>')+dlg,tag(14,'Fund 1/2 · Runde 77: Ruine entdeckt, Technologie aus der eigenen Epoche mit Lücke im Baum')))

# =============== sc15 Schwert
g,RA,RB=base_world()
CX,CY=17,11
def seen2(x,y): return any(md((x,y),c)<=12 for c in OWNC) or md((x,y),SCOUT)<=7
s=tiles_html(g)+cities_html()+farms_html()+fog_html(g,seen2)
s+=bld(RUIN[0],RUIN[1],'ruin','')+lab(RUIN[0],RUIN[1],'Schwert-Ruine',-34,-26,'',True)+unit(SCOUT[0],SCOUT[1],'R')
s+='<div class="callout l" style="left:236px;top:560px;max-width:250px">Der Reiter kann es nicht aufnehmen: <b>braucht einen Kommandeur</b></div>'
s+=diamond(CX,CY,3,'aura')
for p in [(15,11),(16,12),(18,10),(19,11),(17,9),(16,10),(18,12)]:
    s+=unit(p[0],p[1],'S')
    if p in [(15,11),(19,11),(17,9),(16,12)]: s+=lab(p[0],p[1],'×2',20,-4,'color:#ffe2b0;font-size:11.5px',True)
s+=unit(CX,CY,'K')+lab(CX,CY,'Kommandeur mit Schwert',-60,-142,'',True)
s+=unit(22,6,'S')+lab(22,6,'außerhalb: ×1',-24,28,'font-size:11px',True)
s+=unit(21,15,'S','e')+unit(22,14,'S','e')+lab(21,15,'Rotland',-12,30,'color:#ffd0d0;font-size:11.5px',True)
timer=('<div class="chip" style="border-color:var(--gold);color:var(--gold);height:38px">⚔ Magisches Schwert · noch 15 Runden</div>')
panel=('<div class="panel abs" style="right:14px;top:70px;width:310px;z-index:6;background:var(--solid)"><h3>Magisches Schwert</h3>'
 '<div class="mod"><div>Wirkung<small>eigene Einheiten mit |dx|+|dy| ≤ 3</small></div><b class="good">Angriff ×2</b></div>'
 '<div class="mod"><div>Dauer<small>ab Aufnehmen</small></div><b>15 Runden</b></div>'
 '<div class="mod"><div>Stirbt der Kommandeur<small>Schwert bleibt liegen, Restzeit bleibt</small></div><b class="warn">liegen</b></div>'
 '<div class="xs muted" style="margin-top:6px">Auch Gegner können es aufnehmen.</div></div>')
F.append(frame('sc15',mapbg()+s+topbar(81,extra=timer)+panel+endturn(),tag(15,'Fund 2/2 · Schwert: Ruine braucht einen Kommandeur, Aura Radius 3 über der Truppe')))

# =============== sc16 Nebel + Reiche Ernte
def ring_demo(r1,r2,label1,label2):
    # Kreise in einem 200x200 Feld
    return (f'<div style="position:relative;width:200px;height:200px;border-radius:12px;background:#121b29;border:1px solid var(--rim);flex:none">'
      f'<div style="position:absolute;left:{100-r1}px;top:{100-r1}px;width:{2*r1}px;height:{2*r1}px;border-radius:50%;border:2px dashed rgba(227,194,126,.8)"></div>'
      f'<div style="position:absolute;left:{100-r2}px;top:{100-r2}px;width:{2*r2}px;height:{2*r2}px;border-radius:50%;border:2px solid var(--own);background:rgba(91,155,230,.18)"></div>'
      '<div class="un" style="left:88px;top:88px;margin:0;width:24px;height:24px;position:absolute">S</div>'
      f'<div class="xs gold" style="position:absolute;left:8px;top:6px">{label1}</div><div class="xs" style="position:absolute;left:8px;bottom:6px;color:#9fc4f2">{label2}</div></div>')
fog_card=('<div class="panel" style="flex:1;border-color:var(--warn)"><div class="row sp"><b style="font-size:17px">🌫 Nebel zieht auf</b><span class="prob warn">Chance 60 %</span></div>'
 '<div class="xs muted" style="margin:2px 0 10px">Runde 100 bis 102 · alle Spieler gleich</div>'
 '<div class="row" style="align-items:flex-start;gap:14px">'+ring_demo(94,47,'normal: 12 Felder','Nebel: 6 Felder')+
 '<div class="col" style="flex:1;gap:6px"><div class="mod" style="padding:3px 0"><div>Sicht aller Einheiten und Gebäude<small>Vision.sight 12</small></div><b class="warn">12 → 6</b></div>'
 '<div class="mod" style="padding:3px 0"><div>Türme und Reichweiten<small>unverändert</small></div><b>gleich</b></div>'
 '<div class="mod" style="padding:3px 0"><div>Gegner außerhalb 6 Felder<small>nicht sichtbar (nur im Fog-of-war-Modus)</small></div><b class="bad">verborgen</b></div>'
 '<div class="xs muted">Gegenmittel: keines. Späher (Sicht +2) und Wachtürme am Rand helfen etwas.</div></div></div></div>')
ernte_card=('<div class="panel" style="flex:1;border-color:var(--good)"><div class="row sp"><b style="font-size:17px">🌾 Reiche Ernte</b><span class="prob good">Chance 55 %</span></div>'
 '<div class="xs muted" style="margin:2px 0 10px">Runde 100 bis 104 · Region Eichenau (9 von 22 Farmen)</div>'
 '<div class="row" style="align-items:flex-end;gap:16px"><div style="width:200px"><div class="xs muted">Nahrungseinkommen pro Runde</div>'
 '<div style="display:flex;gap:14px;align-items:flex-end;height:120px;margin-top:4px;border-bottom:1px solid rgba(255,255,255,.2)">'
 '<div style="width:60px;text-align:center;font-size:12px">374<i style="display:block;height:75px;background:#6c7a90;border-radius:3px 3px 0 0;margin-top:2px"></i></div>'
 '<div style="width:60px;text-align:center;font-size:12px" class="good">419<i style="display:block;height:84px;background:var(--good);border-radius:3px 3px 0 0;margin-top:2px"></i></div></div>'
 '<div class="xl" style="width:150px"><span>sonst</span><span>mit Ernte</span></div></div>'
 '<div class="col" style="flex:1;gap:6px"><div class="mod" style="padding:3px 0"><div>Ertrag der 9 Farmen<small>×1,3 auf den Endertrag der Farm</small></div><b class="good">+30 %</b></div>'
 '<div class="mod" style="padding:3px 0"><div>Gewinn insgesamt<small>+45 pro Runde × 5 Runden</small></div><b class="good">+225 Nahrung</b></div>'
 '<div class="mod" style="padding:3px 0"><div>Schon heute nutzbar<small>mehr Einheiten oder Tausch am Markt</small></div><b>ohne Kosten</b></div></div></div></div>')
inner=('<div class="abs" style="left:40px;right:40px;top:76px;display:flex;gap:16px;z-index:6">'+fog_card+ernte_card+'</div>')
s=tiles_html(base_world()[0])+cities_html()+farms_html()
F.append(frame('sc16',mapbg()+s+'<div class="dim"></div>'+topbar(99,extra='<div class="chip" style="border-color:var(--warn);color:var(--warn)">2 Meldungen</div>')+
 '<div class="abs" style="left:40px;top:62px;font:600 14px system-ui;color:var(--gold);letter-spacing:.08em;z-index:6">MELDUNGEN ZU RUNDENBEGINN</div>'+inner.replace('top:76px','top:90px')
 +'<div class="abs" style="left:40px;right:40px;top:380px;z-index:6;display:flex;gap:16px"><div class="panel" style="flex:1"><h3>Wie die Meldung auftaucht</h3><div class="sm">Eine Zeile im Rundenbericht (Abschnitt „Wetter“) und ein Chip oben rechts mit der Restdauer. Tippen öffnet die Details. Gegenmittel gibt es hier keines, darum steht keine „Was du tun kannst“-Liste dabei.</div></div>'
 '<div class="panel" style="flex:1"><h3>Beispielzeilen im Rundenbericht</h3><div class="sm"><span class="warn">🌫</span> Nebel · R100 bis R102 · Sicht 12 → 6<br><span class="good">🌾</span> Reiche Ernte · R100 bis R104 · +45 Nahrung/Runde<br><span class="muted">Beides: „Aussitzen“ ist die einzige Wahl, und sie ist harmlos.</span></div></div></div>'
 ,tag(16,'Nebel (Sicht halbiert) und Reiche Ernte (+30 %) als Meldungen')))

# =============== sc17 Spieloption Ereignisse
def seg(opts,sel):
    return '<div class="row" style="gap:6px">'+''.join(f'<div class="card{" on" if i==sel else ""}" style="flex:1;padding:8px 6px;text-align:center"><b>{a}</b><div class="xs muted">{b}</div></div>' for i,(a,b) in enumerate(opts))+'</div>'
def trow(name,sub,on=True,note=''):
    return f'<div class="row sp" style="padding:6px 0;border-bottom:1px solid rgba(255,255,255,.07)"><div><b>{name}</b><div class="xs muted">{sub}</div></div><div class="row" style="gap:8px"><span class="xs muted">{note}</span><span class="tgl{" on" if on else ""}"></span></div></div>'
left=('<div class="col" style="width:600px;gap:8px"><div class="xs muted" style="letter-spacing:.08em">HÄUFIGKEIT</div>'
 +seg([('Aus','keine Ereignisse'),('Selten','etwa alle 30 R'),('Normal','etwa alle 15 R'),('Wild','etwa alle 6 R')],2)
 +'<div class="xs muted" style="letter-spacing:.08em;margin-top:6px">ARTEN</div>'
 +trow('Chancen','Reiche Ernte, Fund (Ruine), Magisches Schwert',True,'positiv')
 +trow('Natur','Dürre, Flut, Seuche, Nebel',True,'ab R10 mild, ab R60 voll')
 +trow('Himmel','Meteoriten, eigener Schalter, eigene Häufigkeit: selten',True,'ab R60')
 +'<div class="xs muted" style="letter-spacing:.08em;margin-top:6px">FAIRNESS UND WARNUNG</div>'
 +trow('Gleiches Los für alle','jeder Spieler und jede KI bekommt dasselbe Ereignis in gleicher Stärke',True)
 +'<div class="row sp" style="padding:6px 0"><div><b>Vorwarnung</b><div class="xs muted">im Wetterbericht, Meteoriten 2 Runden vorher</div></div><span class="chip on">3 Runden</span></div>'
 +'<div class="xs muted">Schäden sind gedeckelt, „Aussitzen“ geht immer, kein Zeitdruck. Mit der Option „Aus“ verläuft das Spiel genau wie bisher.</div></div>')
marks=[(10,'Reiche Ernte','good'),(18,'Nebel','warn'),(27,'Seuche (klein)','warn'),(36,'Fund','good'),(44,'Dürre mild','warn'),(53,'Schwert','good'),(62,'Flut','bad'),(69,'Meteoriten','bad')]
tlh='<div class="tl" style="height:104px;margin-top:6px">'
for r in (0,25,50,75):
    x=r/75*96+2
    tlh+=f'<div style="position:absolute;left:{x:.1f}%;top:0;bottom:16px;border-left:1px dashed rgba(255,255,255,.14)"></div><span class="xs muted" style="position:absolute;left:{x:.1f}%;bottom:1px;transform:translateX(-50%)">R{r}</span>'
for i,(r,n,c) in enumerate(marks):
    x=r/75*96+2
    tlh+=(f'<b style="left:{x:.1f}%;background:var(--{c});top:{12 if i%2==0 else 40}px"></b>'
          f'<span class="xs" style="position:absolute;left:{x:.1f}%;top:{26 if i%2==0 else 54}px;transform:translateX(-50%);white-space:nowrap;color:var(--text)">{n}</span>')
tlh+='</div>'
right=('<div class="col" style="flex:1"><div class="panel" style="flex:none"><h3>So fühlt sich „Normal“ an</h3><div class="sm">Beispielverlauf der ersten 75 Runden (nur eine Vorschau, jede Welt würfelt anders):</div>'+tlh+
 '<div class="row" style="gap:10px;margin-top:8px"><div class="kpi" style="flex:1"><b>8</b><span>Ereignisse in 75 R</span></div><div class="kpi" style="flex:1"><b class="bad">2</b><span>schwere (ab R60)</span></div><div class="kpi" style="flex:1"><b class="good">3</b><span>positive</span></div></div></div>'
 '<div class="panel"><h3>Was das für dich heißt</h3><div class="sm">• Vor Runde 50 nur milde und positive Ereignisse.<br>• Schwere Ereignisse erst, wenn Gegenmittel möglich sind (Damm, Markt, Speicher).<br>• Jedes Ereignis kündigt sich 3 Runden vorher an.<br>• Im Fog-of-war-Modus kommt auch Nebel dazu.</div></div></div>')
inner=(H('Neues Spiel · Ereignisse','Zufallsereignisse (Szenarien): Wetter, Funde, Himmel. Standard: Aus')+
 '<div class="row" style="align-items:flex-start;gap:16px;margin-top:12px">'+left+right+'</div>')
F.append(frame('sc17',mapbg()+modal(inner),tag(17,'Spieloption „Ereignisse“ im Neuen Spiel')))

# =============== sc18 Ereignisverlauf in der Statistik
rows=[
 ('R63','Flut','3 Ringe, 6 R','<span class="bad">6 Gebäude −50 %</span>, Damm hielt 3 Farmen','8 Gebäude −50 %','Damm half dir','done'),
 ('R77','Fund (Ruine)','Artillery, Epoche 2','<span class="good">Technologie sofort</span>','Technologie gefunden (R80)','beide profitiert','done'),
 ('R81','Magisches Schwert','15 Runden, ×2','<span class="good">Angriff ×2 in Radius 3</span>','—','du hast es aufgenommen','done'),
 ('R96','— heute: Runde 96 —','','','','','now'),
 ('R99','Dürre','−40 %, 6 R · Chance 70 %','<span class="bad">−5.520 Nahrung</span>, −105/R','−3.100 Nahrung (ohne Speicher)','Speicher entscheidet','next'),
 ('R100','Nebel','Sicht 12 → 6, 3 R','Sicht halbiert','Sicht halbiert','gleich für alle','next'),
 ('R100','Reiche Ernte','+30 %, 5 R','<span class="good">+45 Nahrung/R</span>','+38/R','gleich','next'),
 ('R101','Seuche','Radius 4 um Salzbach','<span class="bad">6 Einheiten −15 % HP</span>','—','Truppen heimführen','next'),
 ('R102','Flut','3 Ringe','4 Farmen −50 %','5 Gebäude −50 %','Damm hält Felder','next'),
 ('R103','Meteoriten','4 Einschläge','Stadtzentrum −50 %, 1 Farm, 2 Einheiten','1 Einheit −60 %','+500 Eisen je Krater','next'),
]
tr=''
for r,n,d,a,b,c,st in rows:
    cls={'done':'','now':'style="background:rgba(227,194,126,.12)"','next':'style="opacity:.78"'}[st]
    if st=='now': tr+='<tr style="background:rgba(227,194,126,.14)"><td colspan="5" class="gold" style="text-align:center;padding:3px"><b>— heute: Runde 96 · Wetterbericht gelesen —</b></td></tr>'; continue
    tr+=f'<tr {cls}><td><b>{r}</b></td><td><b>{n}</b><div class="xs muted">{d}</div></td><td>{a}</td><td>{b}</td><td class="xs muted">{c}</td></tr>'
inner=(H('Statistik · Ereignisse','Vergangene und kommende Ereignisse, mit Wirkung für dich und Rotland (gleiches Los)')+
 '<div class="tabs" style="position:absolute;right:18px;top:18px"><span>Übersicht</span><span>Wirtschaft</span><span>Militär</span><span>Forschung</span><span>Verlauf</span><span class="on">Ereignisse</span></div>'
 '<div class="row" style="gap:10px;margin:12px 0"><div class="kpi" style="flex:1"><b>3</b><span>Ereignisse bisher</span></div><div class="kpi" style="flex:1"><b class="good">+2</b><span>Chancen genutzt</span></div><div class="kpi" style="flex:1"><b class="bad">1</b><span>Schaden für dich, gedeckelt</span></div><div class="kpi" style="flex:1"><b>6</b><span>angekündigt, kommen noch</span></div></div>'
 '<table class="tbl tight" style="margin-top:4px"><tr><th>Runde</th><th>Ereignis</th><th>Wirkung auf dich</th><th>Wirkung auf Rotland</th><th>Anmerkung</th></tr>'+tr+'</table>'
 '<div class="xs muted" style="margin-top:8px">Blasse Zeilen sind Vorhersagen (wie in Bild 1): „sicher“ wird es erst eine Runde vorher. Zahlen der KI siehst du nur, soweit du ihre Gebiete im Blick hast (Fog of war).</div>')
F.append(frame('sc18',mapbg()+modal(inner),tag(18,'Statistik: Ereignisverlauf mit Wirkung in Zahlen')))

html=('<!DOCTYPE html><html lang="de"><head><meta charset="utf-8"><title>Szenarien (Zufallsereignisse): Entwürfe</title>'
 '<link rel="stylesheet" href="../style.css"><link rel="stylesheet" href="sc.css"></head><body>\n'+''.join(F)+'</body></html>')
open('scenarios.html','w').write(html)
for m in re.finditer(r'<div class="(frame|phone)[^"]*" id="(\w+)">(.*?)(?=<div class="(?:frame|phone)[^"]*" id=|</body>)',html,re.S):
    seg=m.group(3); a,b=seg.count('<div'),seg.count('</div>')
    print(m.group(2),a,b,'' if a+1==b else '  <-- UNBALANCED')
