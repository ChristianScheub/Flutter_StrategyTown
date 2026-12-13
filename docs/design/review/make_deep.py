import re
def frame(id,inner,tag='',w=1280,h=720,phone=False):
    cls='phone' if phone else 'frame'
    return f'<div class="{cls}" id="{id}"><div class="map"></div>{f"<div class=tag>{tag}</div>" if tag else ""}{inner}</div>\n'
def modal(inner,l=70,t=40,w=1140,h=640):
    return f'<div class="dim"></div><div class="panel abs" style="left:{l}px;top:{t}px;width:{w}px;height:{h}px;background:var(--solid)">{inner}</div>'
def P(title,body,style='',new=False):
    return f'<div class="panel{" new" if new else ""}" style="{style}"><h3>{title}</h3>{body}</div>'
def mods(rows):
    out=''
    for t,sub,v in rows:
        c='ok' if v.startswith('+') else ('no' if v.startswith('−') or v.startswith('-') else 'muted')
        out+=f'<div class="mod"><div>{t}<small>{sub}</small></div><b class="{c}">{v}</b></div>'
    return out
def H(t,sub=''):
    return f'<div class="row sp"><div><div style="font:600 24px Georgia,serif;color:var(--gold)">{t}</div><div class="sm muted">{sub}</div></div></div>'
F=[]
# ---------- A1 overview
F.append(frame('a1',modal(
 H('Diplomatie','Dein Ruf: <b class="ok">vertrauenswürdig (+8)</b> · 0 gebrochene Verträge · 1 Verrat gemerkt (Grünmark → Bündnis verlassen, R64)')+
 '<div class="row" style="align-items:flex-start;gap:16px;margin-top:14px">'
 '<div class="col" style="width:340px">'
 '<div class="card on new"><div class="row sp"><b>Rotland</b><span class="badge bad">Krieg</span></div><div class="xs muted">Warlord · 15 Städte · Heer 1,4× deins</div><div class="gauge" style="margin:10px 0 4px"><i style="left:22%"></i></div><div class="row sp xs"><span>feindselig −46</span><span class="muted">sinkt weiter</span></div></div>'
 '<div class="card new"><div class="row sp"><b>Grünmark</b><span class="badge ok">Pakt · 6 R</span></div><div class="xs muted">Bastion · 6 Städte · Heer 0,4× deins</div><div class="gauge" style="margin:10px 0 4px"><i style="left:62%"></i></div><div class="row sp xs"><span>freundlich +22</span><span class="muted">stabil</span></div></div>'
 '<div class="xs muted">Haltung = was die KI von dir hält, aus Gründen, die du unten siehst.</div></div>'
 '<div style="flex:1" class="col"><div class="row sp"><div class="tabs"><span class="on">Gründe</span><span>Angebote</span><span>Verlauf</span></div><span class="xs muted">Rotland · Haltung gegen dich</span></div>'
 +P('Warum Rotland so denkt',mods([('Du hast 2 ihrer Städte erobert','R130, klingt in 40 R ab','−25'),('Krieg dauert 82 Runden','Müdigkeit','+6'),('Gemeinsamer Feind: Grünmark','Beide im Krieg mit Grünmark','+8'),('Du bist stärker (1,4×)','Respekt','+10'),('Früherer Frieden gebrochen','R96, bleibt 30 R','−12'),('Grenzverletzung deiner Truppen','R140, klingt in 6 R ab','−8')]),'',True)+
 '<div class="row"><span class="btn pri">Frieden vorschlagen</span><span class="btn">Deal zusammenstellen</span><span class="btn" style="margin-left:auto;border-color:var(--bad);color:var(--bad)">Kriegserklärung</span></div></div></div>'),'Entwurf · Diplomatie 1/5 · Übersicht mit Haltung und Gründen'))
# ---------- A2 prognosis
F.append(frame('a2',modal(
 H('Angebot: Frieden an Rotland','Antwort kommt am Ende deiner Runde. Die Prognose nutzt dieselbe Rechnung wie die KI.')+
 '<div class="row" style="align-items:flex-start;gap:16px;margin-top:14px"><div style="flex:1" class="col">'
 +P('Faktoren der Antwort (Schwelle: +0)',mods([('Krieg erst 82 Runden alt','über 8 R, ok','+0'),('Sie halten mehr Land als du','18 Städte zu 15','−10'),('Zweifrontenkrieg (auch gegen Grünmark)','sie sind belastet','+18'),('Haltung gegen dich','−46 mal 0,3','−14'),('Du bist ihr letzter Rivale?','nein, Grünmark lebt','+0')])+'<div class="row sp" style="margin-top:10px"><b>Summe</b><b class="mid">−6 → knapp ein Nein</b></div>',new=True)+'</div>'
 '<div style="width:420px" class="col">'+P('Was würde helfen?','<div class="mod"><div>+ 8.000 Eisen anbieten<small>als Entschädigung</small></div><b class="ok">+9 → Ja</b></div><div class="mod"><div>+ Sicht teilen für 10 R<small>Vertrauen</small></div><b class="ok">+4</b></div><div class="mod"><div>6 Runden warten<small>Haltung steigt von selbst</small></div><b class="ok">+3</b></div><div class="mod"><div>Grünmark-Pakt kündigen<small>kostet dich Ruf −10</small></div><b class="ok">+8</b></div>',new=True)+
 '<div class="row"><span class="badge mid">Chance: unsicher (≈ 40 %)</span></div><div class="row"><span class="btn pri">+ Eisen hinzufügen</span><span class="btn">So senden</span></div></div></div>'),'Entwurf · Diplomatie 2/5 · Prognose mit Faktoren und Hilfen'))
# ---------- A3 deal builder
F.append(frame('a3',modal(
 H('Deal mit Grünmark','Wähle, was jede Seite gibt. Die Chance rechnet mit.')+
 '<div class="row" style="align-items:flex-start;gap:14px;margin-top:14px">'
 +P('Du gibst','<div class="col"><span class="chipx on">Nicht-Angriffs-Pakt · 10 R</span><span class="chipx on">Handel: 500 Holz / Runde</span><span class="chipx">Einmalzahlung …</span><span class="chipx">Sicht teilen</span><span class="chipx">Grenzgarantie</span></div>','flex:1',True)+
 P('Du bekommst','<div class="col"><span class="chipx on">Handel: 200 Eisen / Runde</span><span class="chipx on">Sicht teilen · 20 R</span><span class="chipx">Hilfe im Krieg</span><span class="chipx">Einmalzahlung …</span></div>','flex:1',True)+
 P('Laufzeit und Kosten','<div class="sm">Handel läuft <b>20 Runden</b></div><div class="bar" style="margin:8px 0"><i style="width:40%"></i></div><div class="xs muted">Läuft nur im Frieden. Kriegserklärung bricht den Deal und kostet Ruf −10.</div><div class="mod" style="margin-top:8px"><div>Gesamtwert für dich<small>20 R × (200 Eisen − 500 Holz)</small></div><b class="ok">+1.000 netto</b></div>','width:300px',True)+'</div>'
 '<div class="panel" style="margin-top:14px"><div class="row sp"><div><b>Prognose Grünmark</b><div class="xs muted">Haltung +22 · beide gegen Rotland · du bist 2,5× stärker (sie wollen Ruhe)</div></div><div class="row"><span class="badge ok">Chance: hoch (≈ 85 %)</span><span class="btn pri">Vorschlagen</span></div></div></div>'),'Entwurf · Diplomatie 3/5 · Deal-Baukasten (Handel, Sicht, Pakt)'))
# ---------- A4 war declaration
F.append(frame('a4','<div class="dim"></div>'+f'<div class="panel abs" style="left:340px;top:90px;width:600px;background:var(--solid)"><h3>Krieg erklären: Grünmark?</h3><div class="sm muted">Ihr habt einen Pakt (noch 6 Runden). Ein Bruch hat Folgen:</div>'+mods([('Ruf: Vertragsbruch','bei allen KI-Spielern, 40 Runden','−10'),('Kein Kriegsgrund','mit einer Grenzverletzung des Gegners entfiele das','−5'),('Grünmark ist Rotlands Gegner','Rotland findet das gut','+8 Haltung'),('Allianz mit Rotland möglich','ihr hättet einen gemeinsamen Feind','offen')])+'<div class="panel new" style="margin-top:10px;border-color:var(--warn)"><h3>Voraussichtliche Reaktionen</h3><div class="sm">Grünmarks Verbündete: <b>keine</b><br>Rotland: Haltung <b class="ok">+8</b> · Angebot Bündnis wahrscheinlich<br>Alle anderen: Vertrauen <b class="no">−15</b></div></div><div class="row sp" style="margin-top:12px"><span class="btn">Abbrechen</span><span class="btn" style="border-color:var(--bad);color:var(--bad)">Pakt brechen, Krieg erklären</span></div></div>','Entwurf · Diplomatie 4/5 · Kriegserklärung mit Folgen'))
# ---------- A5 incoming + phone
F.append(frame('a5','<div class="dim"></div>'+f'<div class="panel abs" style="left:300px;top:120px;width:680px;background:var(--solid);border-color:var(--gold)"><div class="row"><div class="av" style="width:48px;height:48px;border-radius:50%;background:#c95a5a;display:flex;align-items:center;justify-content:center;font-weight:700;color:#10151d">R</div><div><b style="font-size:18px">Rotland · Warlord</b><div class="xs muted">Runde 143 · Krieg seit R82</div></div></div><div style="margin:14px 0;font:italic 17px Georgia,serif;line-height:1.4">„Unser Heer ist müde, und Grünmark wird fett. Ein Waffenstillstand für 5.000 Eisen, und wir zielen auf andere.“</div>'+mods([('Wenn du annimmst','Frieden für 10 R, dann Pakt möglich','+12 Haltung'),('Wenn du ablehnst','Sie fragen in 8 Runden erneut','±0'),('Wenn du gegenbietest','z. B. 2.500 Eisen, 50 % Chance','')])+'<div class="row sp" style="margin-top:12px"><span class="btn">Ablehnen</span><span class="btn">Gegenangebot</span><span class="btn pri">Annehmen · 5.000 Eisen</span></div></div>','Entwurf · Diplomatie 5/5 · Eingehendes Angebot mit Persönlichkeit'))
# ---------- B1 new game world
F.append(frame('b1',modal(
 H('Neues Spiel · Welt','Die Karte ist unendlich. Hier legst du fest, wie viel Platz du hast.')+
 '<div class="row" style="align-items:flex-start;gap:18px;margin-top:12px"><div style="width:560px" class="col">'
 '<div class="xs muted" style="letter-spacing:.08em">WELTGRÖSSE · ABSTAND DER STARTPUNKTE</div>'
 '<div class="row" style="gap:8px"><div class="card" style="flex:1"><b>Kompakt</b><div class="xs muted">Radius 10 · 20 Felder<br>Reiter ≈ 5 R</div></div><div class="card" style="flex:1"><b>Standard</b><div class="xs muted">Radius 22 · 44<br>Reiter ≈ 11 R</div></div><div class="card on" style="flex:1"><b>Weit</b><div class="xs muted">Radius 40 · 80<br>Reiter ≈ 20 R</div></div><div class="card new" style="flex:1"><b>Riesig</b><div class="xs muted">Radius 70 · 140<br>Reiter ≈ 35 R</div></div></div>'
 '<div class="xs muted" style="letter-spacing:.08em;margin-top:10px">STADTABSTAND · KLEINSTER ABSTAND ZWEIER STÄDTE</div>'
 '<div class="row" style="gap:8px"><div class="card" style="flex:1"><b>Dicht</b><div class="xs muted">6 · wie heute</div></div><div class="card" style="flex:1"><b>Normal</b><div class="xs muted">9</div></div><div class="card on new" style="flex:1"><b>Weit</b><div class="xs muted">12</div></div><div class="card new" style="flex:1"><b>Sehr weit</b><div class="xs muted">16</div></div></div>'
 '<div class="panel" style="margin-top:8px"><div class="sm"><b class="gold">Was das bedeutet</b></div><div class="xs muted" style="margin-top:4px">• Jede Stadt hat mehr eigenes Land, Nachbarn stehen nicht in Sichtweite (Sicht 12).<br>• Weniger Städte pro Spieler, jede zählt mehr.<br>• Märsche dauern länger: Auto-Reise und Auto-Erkunden helfen.<br>• Gilt für dich und alle KI-Spieler gleich.</div></div></div>'
 '<div style="flex:1;height:400px;position:relative;border-radius:12px;border:1px solid var(--rim);background:#121c2a;overflow:hidden"><div class="xs gold" style="position:absolute;left:12px;top:8px">Vorschau: 2 Spieler, Weit / Weit</div>'
 '<div class="ringg" style="left:70px;top:150px;width:120px;height:120px"></div><div class="dot" style="left:130px;top:210px"></div><div class="ringg" style="left:170px;top:90px;width:100px;height:100px"></div><div class="dot" style="left:220px;top:140px"></div><div class="ringg" style="left:200px;top:270px;width:100px;height:100px"></div><div class="dot" style="left:250px;top:320px"></div>'
 '<div class="ringg" style="left:360px;top:60px;width:120px;height:120px;border-color:rgba(255,138,122,.7);background:rgba(255,138,122,.1)"></div><div class="dot e" style="left:420px;top:120px"></div><div class="ringg" style="left:420px;top:210px;width:100px;height:100px;border-color:rgba(255,138,122,.7);background:rgba(255,138,122,.1)"></div><div class="dot e" style="left:470px;top:260px"></div>'
 '<div class="route" style="left:140px;top:215px;width:290px;transform:rotate(-18deg)"></div><div class="xs" style="position:absolute;left:240px;top:150px;color:var(--gold)">80 Felder · ≈ 20 Runden zu Pferd</div></div></div>'
 '<div class="row sp" style="margin-top:14px"><span class="xs muted">Empfohlen für Einsteiger: Standard / Normal</span><span class="btn pri">Weiter</span></div>'),'Entwurf · Karte 1/3 · Neues Spiel: Weltgröße und Stadtabstand'))
# ---------- B2 world overview
F.append(frame('b2','<div class="fogbox" style="--x:38%;--y:50%;--r:300px"></div>'
 '<div class="top"><div class="res"><b>Weltübersicht</b><span>erkundet 41 %</span></div><div style="flex:1"></div><div class="chip on">Städte · Gebiete</div><div class="chip">Wege</div></div>'
 '<div class="ringg" style="left:200px;top:210px;width:150px;height:150px"></div><div class="dot" style="left:275px;top:285px"></div><div class="ringg" style="left:380px;top:300px;width:130px;height:130px"></div><div class="dot" style="left:445px;top:365px"></div><div class="ringg" style="left:340px;top:110px;width:130px;height:130px"></div><div class="dot" style="left:405px;top:175px"></div>'
 '<div class="ring" style="left:850px;top:200px;width:150px;height:150px"></div><div class="dot e" style="left:925px;top:275px"></div><div class="xs" style="position:absolute;left:560px;top:300px;color:var(--gold)">Rotland: letzte Sichtung R120 · ≈ 72 Felder</div><div class="route" style="left:455px;top:365px;width:430px;transform:rotate(-13deg)"></div>'
 +P('Marsch','<div class="sm">Soldaten: ≈ 24 Runden<br>Reiter: ≈ 18 Runden<br>Flugzeug: ≈ 9 Runden</div><div class="xs muted" style="margin-top:6px">Tippe auf eine Stadt, dann „Marsch planen“.</div>','position:absolute;right:16px;top:70px;width:260px',True)+
 P('Stadtabstand','<div class="sm">Mindestens <b>12</b> Felder zwischen zwei Städten.<br>Dein nächster freier Platz: 14 Felder östlich.</div>','position:absolute;left:16px;bottom:16px;width:320px',True),'Entwurf · Karte 2/3 · Weltübersicht mit Wegen und Marschdauer'))
# ---------- B3 founding preview
F.append(frame('b3','<div class="ring" style="left:340px;top:200px;width:360px;height:360px"></div><div class="dot" style="left:520px;top:380px"></div><div class="ringg" style="left:760px;top:260px;width:240px;height:240px"></div><div class="dot e" style="left:880px;top:380px"></div>'
 '<div class="unit" style="left:660px;top:380px">S</div>'
 '<div class="callout b" style="left:540px;top:318px;max-width:300px">Zu nah an Nordhafen: Abstand 7, nötig 12. Der Ring zeigt die Sperrzone.</div>'
 +P('Siedler · Stadt gründen','<div class="sm">Gründen möglich ab Abstand 12.<br>Beste Stelle in Reichweite: <b>3 Felder weiter östlich</b> (Eisen und Fluss).</div><div class="row" style="margin-top:8px"><span class="btn pri">Dorthin gehen</span><span class="btn" style="opacity:.5">Hier gründen</span></div>','position:absolute;left:16px;bottom:16px;width:360px',True),'Entwurf · Karte 3/3 · Gründung mit Sperrzone und Vorschlag'))
# ---------- C1 setup events
F.append(frame('c1',modal(
 H('Neues Spiel · Ereignisse','Kleine Wendungen, die du auffangen kannst. Nie ohne Vorwarnung, nie ohne Ausweg.')+
 '<div class="row" style="align-items:flex-start;gap:18px;margin-top:12px"><div style="width:600px" class="col">'
 '<div class="xs muted" style="letter-spacing:.08em">HÄUFIGKEIT</div><div class="row" style="gap:8px"><span class="chipx">Aus</span><span class="chipx">Selten · alle ~30 R</span><span class="chipx on">Normal · alle ~15 R</span><span class="chipx">Wild · alle ~6 R</span></div>'
 '<div class="xs muted" style="letter-spacing:.08em;margin-top:8px">ART</div><div class="row" style="gap:8px"><span class="chipx on">Chancen</span><span class="chipx on">Naturereignisse</span><span class="chipx">Plünderer</span><span class="chipx">Seuchen</span></div>'
 '<div class="xs muted" style="letter-spacing:.08em;margin-top:8px">FAIRNESS</div><div class="card on new"><b>Gleiches Los für alle</b><div class="xs muted">Jedes Ereignis trifft alle Spieler in vergleichbarer Stärke. Wer hinten liegt, bekommt eher die Chancen.</div></div>'
 '<div class="card"><b>Vorwarnung 3 Runden vorher</b><div class="xs muted">Wetterbericht im Rundenbericht. Aus = nur im Wild-Modus.</div></div></div>'
 +P('So fühlt sich „Normal“ an','<div class="sm">Etwa 1 Ereignis alle 15 Runden pro Spieler.<br>Schaden gedeckelt: nie mehr als 40 % Ertrag einer Stadt für 6 Runden, nie die Hauptstadt zerstört.<br>Gegenmittel: Brunnen, Speicher, Damm, Markt.</div><div class="xs muted" style="margin-top:6px">Auch die KI bekommt sie, und antwortet darauf.</div>','flex:1',True)+'</div>'),'Entwurf · Ereignisse 1/3 · Spieloption'))
# ---------- C2 forecast in report
F.append(frame('c2','<div class="top"><div class="chip">Runde 138</div><div style="flex:1"></div><div class="chip">Rundenbericht</div></div>'
 +P('Wetterbericht · Vorschau 3 Runden','<div class="row sp mod"><div><b>Dürre</b> in Nordhafen und Ostfeld<small>Wahrscheinlichkeit hoch · ab R141 · −40 % Nahrung für 6 R</small></div><span class="badge warn">Gegenmittel</span></div><div class="row sp mod"><div><b>Handelskarawane</b> zieht durch Ostfeld<small>mittel · ab R140 · Handel +20 %</small></div><span class="badge ok">Chance</span></div><div class="row sp mod"><div><b>Flut</b> am Fluss (nur Städte mit Damm geschützt)<small>niedrig · ab R145</small></div><span class="badge" style="color:var(--muted)">beobachten</span></div>','position:absolute;left:20px;top:80px;width:520px',True)+
 P('Berater','<div class="col sm"><div class="row"><span class="pill" style="background:var(--warn)"></span>Brunnen in Nordhafen bauen (15.000 Stein) schützt vor der Dürre</div><div class="row"><span class="pill" style="background:var(--good)"></span>Speicher in Ostfeld ist fast voll</div></div>','position:absolute;left:560px;top:80px;width:420px',True)
 +P('Unter Angriff · Braucht dich · Erledigt','<div class="sm muted">Wie bisher: 2 Verluste bei Südwall, 1 Stadt fertig.</div>','position:absolute;left:20px;top:340px;width:520px'),'Entwurf · Ereignisse 2/3 · Vorwarnung im Rundenbericht'))
# ---------- C3 decision
F.append(frame('c3','<div class="dim"></div>'+f'<div class="panel abs" style="left:300px;top:90px;width:680px;background:var(--solid);border-color:var(--gold)"><h3>Ereignis · Dürre in Nordhafen</h3><div class="sm muted">Seit 3 Runden kein Regen. Wirkt ab nächster Runde, 6 Runden lang.</div><div class="row" style="margin:10px 0;gap:10px"><div class="card" style="flex:1"><b class="no">−40 %</b><div class="xs muted">Nahrung Nordhafen<br>≈ −860 / Runde</div></div><div class="card" style="flex:1"><b class="mid">−6</b><div class="xs muted">Zufriedenheit<br>falls eingeführt</div></div><div class="card" style="flex:1"><b>6 R</b><div class="xs muted">Dauer ohne Eingriff</div></div></div>'
 '<div class="col"><div class="panel row sp"><div><b>Brunnen bauen</b><div class="xs muted">15.000 Stein · Wirkung sofort · hält 20 R · schützt vor jeder Dürre</div></div><span class="btn pri">Wählen</span></div><div class="panel row sp"><div><b>Nahrung kaufen</b><div class="xs muted">8.000 Holz · gleicht 6 R aus · bleibt keine Spur</div></div><span class="btn">Wählen</span></div><div class="panel row sp"><div><b>Aussitzen</b><div class="xs muted">kostet nichts · −5.100 Nahrung insgesamt</div></div><span class="btn">Wählen</span></div></div><div class="xs muted" style="margin-top:8px">Keine Wahl bis Rundenende: wir nehmen „Aussitzen“. Ohne Zeitdruck, ohne Echtgeld.</div></div>','Entwurf · Ereignisse 3/3 · Entscheidung mit Vorschau der Folgen'))
# ---------- D1 unit panel
F.append(frame('d1','<div class="unit" style="left:520px;top:380px">R</div><div class="dot" style="left:420px;top:420px"></div>'
 +P('Reiter · Späher','<div class="sm muted">4 Aktionen · Sicht 12 · 50 Leben</div><div class="row" style="margin:8px 0"><span class="chipx">Gehen</span><span class="chipx">Angriff</span><span class="chipx on">Auto-Erkunden ▾</span></div>','position:absolute;left:16px;bottom:16px;width:380px',True)+
 P('Auto-Erkunden: Art wählen','<div class="mod"><div><b>Nach außen</b><small>Fächer um deine Städte, immer das nächste Unbekannte</small></div><span class="chipx on">Standard</span></div><div class="mod"><div><b>Rivalen suchen</b><small>Kreis der Startpunkte ablaufen (wie die KI)</small></div><span class="chipx">wählen</span></div><div class="mod"><div><b>Küste folgen</b><small>nur Boote</small></div><span class="chipx" style="opacity:.4">nicht verfügbar</span></div><div class="mod"><div><b>Gebiet markieren</b><small>auf der Karte ein Feld ziehen</small></div><span class="chipx">wählen</span></div><div class="xs muted" style="margin-top:6px">Pausiert bei Feind in Sicht. Meldet Funde. Kehrt zurück, wenn fertig.</div>','position:absolute;left:420px;bottom:16px;width:420px',True),'Entwurf · Auto-Erkunden 1/3 · Befehl am Späher'))
# ---------- D2 map w/ route
F.append(frame('d2','<div class="fogbox" style="--x:30%;--y:55%;--r:210px"></div><div class="dot" style="left:380px;top:420px"></div>'
 '<div class="route" style="left:380px;top:420px;width:250px;transform:rotate(-28deg)"></div><div class="route" style="left:380px;top:420px;width:300px;transform:rotate(18deg)"></div><div class="unit" style="left:610px;top:305px">R1</div><div class="unit" style="left:660px;top:495px">R2</div><div class="dot e" style="left:930px;top:300px"></div>'
 '<div class="top"><div class="res"><b>Erkundet</b><span>34 % · +4 % diese Runde</span></div><div style="flex:1"></div><div class="chip on">Nebel: Hide &amp; Seek</div></div>'
 +P('Auto-Erkunden · Meldungen','<div class="col sm"><div class="row"><span class="pill" style="background:var(--good)"></span>R1 fand eine Ruine bei (−48, −75): Bonus 300 Holz zu holen</div><div class="row"><span class="pill" style="background:var(--warn)"></span>R2 sah eine fremde Stadt (Rotland), pausiert</div><div class="row"><span class="pill" style="background:var(--own)"></span>R1 setzt Erkunden nach Norden fort</div></div>','position:absolute;left:16px;top:70px;width:440px',True)+
 P('Einheiten im Auftrag','<div class="sm">R1 Reiter · nach außen · Runde 4<br>R2 Reiter · pausiert (Feind)<br>S1 Späh-Flugzeug · Treibstoff 7/12</div><div class="row" style="margin-top:8px"><span class="chipx on">Alle fortsetzen</span><span class="chipx">Rückruf</span></div>','position:absolute;right:16px;bottom:16px;width:340px',True),'Entwurf · Auto-Erkunden 2/3 · Karte, Meldungen, Fortschritt'))
# ---------- D3 matrix
rows=[('Reiter','4 Aktionen','ja','Standard-Späher. Schwach, billig, darf verloren gehen','ok'),
('Späh-Boot','5 Aktionen','ja','Küste und Inseln. Nicht mit Ladung','ok'),
('Späh-Flugzeug','8 Aktionen · Sicht +8','ja, mit Treibstoff','Plant den Rückflug zum Flugfeld (12 Felder), sonst Schaden','ok'),
('Dragoner · Panzer','3 Aktionen','nur auf Nachfrage','Eher Kampfeinheit. Fragt vorher, ob das Heer ohne sie auskommt','mid'),
('Kriegsschiff · Kreuzer','4-5 Aktionen','nur auf Nachfrage','Wertvoll, nur wenn kein Späh-Boot da ist','mid'),
('See-Patrouillenbomber','7 Aktionen','später „Patrouille“','Besser als Wiederholbefehl über Wasser, nicht Erkunden','mid'),
('Kommandeur','immer sichtbar','nie','Der Gegner sieht ihn von überall, hoher Wert','no'),
('Siedler · Architekt','2 Aktionen','nie','Siedler: eigener „Auto-Siedeln“-Vorschlag. Architekt: baut','no'),
('Bauern, Holzfäller, Bergarbeiter','2-3 Aktionen','nie','Haben schon „Auto-Ernte“','no'),
('Bogen, Soldat, Ritter, Musketier, Kanone, Ramme','2-4 Aktionen','nie','Heer bleibt zusammen (Marsch-Gruppe)','no'),
('Fallschirmjäger, Transporter mit Ladung','–','nie','Ein Einsatz bzw. Ladung','no')]
trs=''.join(f'<tr><td><b>{a}</b></td><td class="xs muted">{b}</td><td class="{c}"><b>{d}</b></td><td class="xs muted">{e}</td></tr>' for a,b,d,e,c in [(r[0],r[1],r[2],r[3],r[4]) for r in rows])
F.append(frame('d3',modal(H('Auto-Erkunden: welche Einheit darf?','Regel: Das Angebot erscheint nur dort, wo es sicher ist, die Einheit ersetzbar ist und sie nichts Wichtigeres zu tun hat.')+
 '<table class="tbl" style="margin-top:10px"><tr><th>Einheit</th><th>Merkmal</th><th>Angebot</th><th>Warum</th></tr>'+trs+'</table>',60,40,1160,640),'Entwurf · Auto-Erkunden 3/3 · Welche Einheiten das Angebot bekommen'))
html='<!DOCTYPE html><html lang="de"><head><meta charset="utf-8"><title>Vertiefung: Diplomatie, Karte, Ereignisse, Auto-Erkunden</title><link rel="stylesheet" href="style.css"></head><body>\n'+''.join(F)+'</body></html>'
open('deep.html','w').write(html)
# balance check
for m in re.finditer(r'<div class="(frame|phone)" id="(\w+)">(.*?)(?=<div class="(?:frame|phone)" id=|</body>)',html,re.S):
    seg=m.group(3);print(m.group(2),seg.count('<div'),seg.count('</div>'))
