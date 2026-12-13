# Vertiefung: Diplomatie, Weltgröße und Stadtabstand, Zufallsereignisse, Auto-Erkunden

Bilder: `a1` bis `a5` (Diplomatie), `b1` bis `b3` (Karte), `c1` bis `c3` (Ereignisse), `d1` bis `d3` (Auto-Erkunden), alle in diesem Ordner. Quelle der Bilder: `deep.html` (erzeugt mit `make_deep.py`).

Alle Bilder sind **Entwürfe**. Zahlen darin sind Beispiele und nicht gemessen. Flutter läuft hier nicht, also habe ich nichts in der echten App ausprobiert. Was im Code steht, habe ich gelesen und nenne die Datei.

## Gemeinsame Regel für alle vier Themen

Alles Neue kommt als **Spieloption in `GameSetup`**, Standard aus. Dann bleiben die KI-Stufen, das Training des Netzes (`tool/train_es.dart`), die Turniere und `determinism_check` unverändert, und alte Spielstände laden weiter (neue Felder bekommen beim Laden Standardwerte, so wie es `Relation.fromJson` und `GameSetup.fromJson` schon machen).

Ausnahme: Auto-Erkunden braucht keine Option, weil es nur in der App läuft (siehe Thema 4).

---

## 1. Diplomatie

### Was die Spiele zeigen
- **Civ V:** Spieler loben, wenn man die Gründe der KI sieht (einzelne Forenstimmen).
- **Civ VI/VII, Humankind:** Diplomatie wirkt unlesbar oder erratisch. Wut, Forderungen und Gründe bleiben undurchsichtig (Humankind). Kriege enden in Allianzen mit der KI (Civ VII).
- **Age of Empires:** Die KI ignoriert Diplomatie.
- **Siedler/SimCity:** kaum Diplomatie, also kein Vorbild.

Fazit: Es reicht nicht, dass es Diplomatie gibt. Der Spieler muss sehen, **warum** die KI so antwortet, und **was er tun kann**, damit sie anders antwortet.

### Was im Code schon da ist
- `rules/diplomacy_rules.dart`: vier Zustände (Frieden, Krieg, Pakt 10 R, Bündnis 15 R, bis zu 3 Spieler), drei Angebote (`ProposalKind`: Frieden, Pakt, Bündnis), Friedenssperre 2 R, `traitors` (wer ein Bündnis verlassen hat).
- `agents/rule_based/diplomacy_module.dart`: `_decide` gibt Ja/Nein **mit einem Grund-Satz** zurück (z. B. „you share an enemy“). `prognosis` rechnet dieselbe Entscheidung für die Anzeige.
- `flutter_app/lib/ui3d/hud/diplomacy_forecast.dart` und `diplomacy_3d.dart`: zeigen „Pakt: wahrscheinlich ja, weil …“ vor dem Senden.
- Es fehlt: mehrere Gründe mit Gewicht, Haltung als Zahl, Gedächtnis (außer `traitors`), Bedingungen in Angeboten, Folgen einer Kriegserklärung.

### Konzept in drei Stufen
**Stufe 1 (nur Anzeige, keine neue Regel, Aufwand S bis M).**
Statt eines Grund-Satzes liefert `_decide` eine **Liste von Faktoren** mit Zahl (Beispiel Bild `a2`). Die Entscheidung bleibt dieselbe (Summe über der Schwelle = Ja), also ändert sich das Verhalten der KI nicht. Dazu ein Verlauf aus dem Ereignislog (`GameEventLog`): wer hat wann Krieg erklärt, Frieden abgelehnt, Städte erobert. Bilder `a1` (Tabs Gründe, Angebote, Verlauf) und `a2`.
Neu in `a2`: der Block „Was würde helfen?“. Er probiert dieselbe Rechnung mit Beigaben (Zahlung, Warten) durch.

**Stufe 2 (Haltung, Ruf, Kriegsgrund, Aufwand M).**
- **Haltung** (−100 bis +100): eine Summe aus Vorfällen, jeder mit Gewicht und Ablauf („klingt in 40 Runden ab“). Vorfälle liegen als Liste in `Diplomacy` (`incidents`), JSON-kompatibel mit leerer Standardliste.
- **Ruf:** global, aus gebrochenen Pakten und Verrat (ersetzt `traitors` als Zahl, `traitors` bleibt für alte Saves).
- **Kriegsgrund** (Grenzverletzung, Bündnisbruch, Plünderei): senkt den Ruf-Verlust bei einer Kriegserklärung. Dialog in Bild `a4` mit Vorschau der Reaktionen, bevor du bestätigst.
- Die KI nutzt Haltung als zusätzlichen Faktor in `_decide`. Die Persönlichkeit (Warlord, Bastion, Pioneer, Admiral, Raider) wirkt als Gewicht: Ein Warlord vergibt Gebietsverlust langsam, eine Bastion legt Wert auf Verträge.

**Stufe 3 (Deals, Aufwand L).**
- Angebote bekommen Bedingungen (`Proposal.terms`): Einmalzahlung, Handel (Rohstoff A gegen B pro Runde für N Runden), Sicht teilen, Grenzgarantie. Bild `a3`.
- Handel und Sicht laufen im `DiplomacyRules.endOfRound` (existiert, pur und deterministisch). Sicht teilen ist fast geschenkt: `Vision.sideOf` teilt schon alles mit Verbündeten, ein Deal macht das für Nicht-Verbündete möglich.
- Eingehende Angebote der KI mit Text und Gegenangebot (Bild `a5`). Texte kommen aus einer kleinen Tabelle je Persönlichkeit, kein Zufall.

### Einbau
| Schicht | Datei(en) | Änderung |
|---|---|---|
| Kern | `models/game/diplomacy.dart` | `incidents`, später `deals`, `Proposal.terms` (alle mit Standard, JSON-tolerant) |
| Kern | `rules/diplomacy_rules.dart` | Vorfälle schreiben bei Krieg, Bruch, Eroberung; Deals im `endOfRound` abrechnen |
| KI | `agents/rule_based/diplomacy_module.dart` | `_decide` → Faktorenliste; Haltung als Faktor; Gegenangebote |
| UI | `ui3d/hud/diplomacy_3d.dart`, `diplomacy_forecast.dart` | Tabs, Faktorentabelle, Deal-Baukasten; Dialog für Kriegserklärung (existiert, `war-dialog`) erweitern |
| Option | `GameSetup.diplomacy` (`classic` / `deep`) | Stufe 2 und 3 nur bei `deep` |

Tests: je ein Szenariotest pro Faktor („Eroberung senkt Haltung, klingt nach 40 R ab“), Handel über 20 Runden, Bruch bricht Deal. Dazu `determinism_check` bei `classic` unverändert.

### Risiken
- Die KI-Stufen sind per Turnier abgestimmt. Stufe 1 ändert die Entscheidung nicht. Stufe 2 und 3 laufen nur bei `deep`, die Stufen dafür müssten neu gemessen werden.
- Das Netz sieht heute den ganzen Zustand. Neue Felder im Zustand verändern es nicht, solange die Beobachtung sie nicht liest.

---

## 2. Karte größer, Stadtabstand deutlich größer

### Was die Spiele zeigen
- **Civ VII:** Die KI setzt Städte zu nah (Tom's Guide).
- **Civ VI:** Städte werden als Planungsaufgabe gelobt (Distrikte), mehr Städte lohnen sich.
- **Polytopia:** Auf großen Karten eliminieren sich die KIs gegenseitig, Balance kippt (Reddit-Einzelstimme, unsicher).
- **Siedler/Anno:** Platz und Inseln geben Aufbau Raum.

Lehre: Mehr Raum macht das Spiel ruhiger und taktischer, aber nur, wenn die KI damit zurechtkommt (Polytopia) und die Wege nicht zur Wartezeit werden.

### Was im Code steht (wichtig: die Karte ist schon unendlich)
- `models/map/tile_map.dart`: Gelände ist eine reine Funktion aus Seed und Position, die Karte ist unendlich. **„Map vergrößern“ heißt also nicht, ein Raster zu erweitern**, sondern den Abstand und den Platz pro Spieler zu erhöhen.
- `MapSize` (Small/Medium/Large) in `models/game/game_setup.dart` ist **nur der Start-Zoom** (14x8, 22x12, 35x20 Felder sichtbar).
- `StartDistance` (near 10, medium 22, far 40) ist der **Radius des Kreises der Startpunkte**, zwei Spieler stehen also 20, 44 oder 80 Felder auseinander (`init_game_for_gui_service.dart`, `_generateStartPositions`).
- Städte: `BuildRules.foundCity` verbietet nur Gründung im Gebiet einer Stadt (`CityArea`: Kern 2 bis 4 Felder, dazu 3 Felder Umland). Der Mindestabstand zweier Städte liegt damit bei grob 5 bis 7 Feldern.
- Die KI sucht Stellen mit eigenen Konstanten: `minDistToOwnCity = 6`, `minDistToEnemyCity = 8` (`expansion_module.dart`), Suchringe 6 bis 14 und 15 bis 24 um die Heimatstadt, Pfadsuche mit `maxNodes: 3000`.
- Sicht ist 12 Felder (`Vision.sight`). Bei Abstand 8 siehst du also fremde Städte und Einheiten ständig.
- Aus STATUS.md: die KI baut bis 50 oder 80 Städte, das Land ist dicht. Das stützt den Eindruck, dass es eng wird, ist aber keine Messung von Abständen.

### Konzept
Zwei getrennte Regler im Neues-Spiel-Bildschirm (Bild `b1`):
1. **Weltgröße** = Startabstand. Vorhanden sind 10, 22, 40. Neu: **Riesig, Radius 70**. Die Anzeige rechnet in Runden Marsch (Reiter 4 Felder pro Runde: 20 Felder ≈ 5 R, 80 ≈ 20 R, 140 ≈ 35 R).
2. **Stadtabstand** = kleinster Abstand zweier Stadtzentren, **für alle gleich** (Mensch und KI): Dicht 6 (wie heute), Normal 9, Weit 12, Sehr weit 16.

Dazu im Spiel:
- **Gründungsvorschau** (`b3`): Sperrzone als Ring um jede Stadt, Hinweis „Abstand 7, nötig 12“, und ein Vorschlag „beste Stelle 3 Felder östlich“. Das ersetzt die heutige Fehlermeldung `tooCloseToCity`.
- **Weltübersicht** (`b2`): herausgezoomte Karte mit Gebieten, letzter Sichtung der Rivalen und Marschdauer je Truppenart. Heute gibt es nur die Minikarte (150 px).

### Einbau
| Schicht | Datei(en) | Änderung |
|---|---|---|
| Option | `GameSetup`: `cityGap` (Standard 6), `StartDistance.huge` (70) | gespeichert im Setup, alte Saves laden mit 6 |
| Kern | `BuildRules.foundCity` | zusätzliche Prüfung: Abstand zu jeder Stadt ≥ `cityGap` (Manhattan, wie die KI es schon rechnet) |
| Kern | Startpositionen | `StartDistance.huge`, Suchradius der Notlösung prüfen (Schleife bis 10) |
| KI | `expansion_module.dart` | `minDistToOwnCity` und `minDistToEnemyCity` aus dem Setup; Suchringe ab `cityGap`; `maxNodes` mitwachsen lassen |
| KI | `ai_plan.dart` | Städteziel (50/80) bei großem Abstand prüfen, es greift sonst nie |
| UI | `screens/start/new_game_screen.dart` | die zwei Regler und die Vorschau |
| UI | `ui3d/` | Gründungsring, Weltübersicht |
| Wegzeit | `auto_travel_service.dart`, `march_service.dart` | schon da; ggf. Straßen als spätere Idee |

### Was passieren wird (Erwartung, nicht gemessen)
- Weniger Städte pro Spieler, jede zählt mehr. Das trifft den Zustand „die Wirtschaft läuft davon“ nur indirekt.
- Wege werden lang. Ohne Auto-Reise und Auto-Erkunden (Thema 4) wird das zäh. Ich würde beide zusammen ausliefern.
- Die KI muss damit umgehen: Das ist die Lehre aus Polytopia. **Vor Freigabe ein Turnier** (so wie bei den bisherigen KI-Schritten: 2p, 3p, 4p, Gegner-Spielstile, 1000 Runden) mit `Weit/Weit` und `Riesig`.
- Das Training des Netzes läuft bei `near` mit Abstand 6, bleibt bei Standardoption unverändert.

### Offen
- Ob 12 oder 16 reicht, ohne dass Land leer bleibt, ist eine Messfrage. Mein Vorschlag: zuerst nur Regler und Messung, Standard bleibt 6.
- Ob zusätzlich Gelände mit mehr „Inhalt“ (Ruinen, Rohstoffinseln) nötig ist, damit große Karten nicht leer wirken. Die Ruinen aus Bild `d2` wären ein Anfang.

---

## 3. Zufallsereignisse

### Was die Spiele zeigen
- **SimCity (2013):** Glitches und Katastrophen, die Städte zerstören, werden verflucht. Unvermeidbares Unglück ohne Spielraum ist das Hauptproblem.
- **Siedler 7:** Ein einziger Fehler kippt alles („unverzeihlich“).
- **Neue Allianzen:** Kritik „kein Druck“. Das Gegenstück: Spieler wollen etwas, das sie auf Trab hält.
- **Anno 1800:** Die Wirtschaft wirkt fragil, KI schummelt bei Piraten und Inselübernahme.

Lehre: Ereignisse sind erwünscht, wenn sie **angekündigt**, **entscheidbar** und **begrenzt** sind.

### Was im Code steht
- Die Regeln sind **deterministisch**. `TurnService.finishRound` ist „pure: the same state always gives the same result, which a replay relies on“. Zufall (`GameRng`) wird nur für Karte, Ids und Startposition benutzt.
- Folge: Ereignisse dürfen **keinen laufenden Zufallsstrom verbrauchen**. Sonst stimmen Replays und Turniere nicht mehr. Lösung: Würfeln als **reine Funktion** aus (Weltseed, Runde, Spieler, Ereignisplatz), wie das Gelände aus dem Seed entsteht.
- Ich habe keine Zufallsereignisse im Kern gefunden (Suche nach Ereignis-Regeln ohne Treffer, nicht erschöpfend). Dämme, Speicher und Lager gibt es schon (`dam.dart`, `warehouse.dart`, Technologie `granaries`), also gibt es natürliche Gegenmittel.

### Konzept
- **Katalog** (klein, 8 bis 10 Stück): Dürre, Flut (Damm schützt), Seuche (Heilung langsamer), Plünderer verlangen Tribut (zahlen oder Ertrag verlieren; keine neuen Einheiten), reiche Ernte, Handelskarawane, Fund/Ruine, Wanderer (Angebot gegen Preis), Erdbeben (Gebäude verlieren Stufe, gedeckelt).
- **Wetterbericht**: 3 Runden vorher im Rundenbericht (`c2`), mit Wahrscheinlichkeit. Damit ist es kein Überfall.
- **Entscheidung** (`c3`): immer ein Weg zum Abfedern, eine Zahlung, und „Aussitzen“. Keine Zeitnot. Wer nicht wählt, bekommt „Aussitzen“.
- **Deckel**: nie mehr als 40 % Ertrag einer Stadt für 6 Runden, nie Zerstörung der Hauptstadt, nie Spielende durch ein Ereignis.
- **Fairness**: „Gleiches Los für alle“ (`c1`): Jedes Ereignis trifft alle Spieler vergleichbar. Chancen gehen eher an den, der hinten liegt (Aufholmechanik). Die KI bekommt dieselben Ereignisse.
- **Häufigkeit** wählbar: Aus, Selten (~30 R), Normal (~15 R), Wild (~6 R).

### Einbau
| Schicht | Datei(en) | Änderung |
|---|---|---|
| Option | `GameSetup.events` (Aus/Selten/Normal/Wild) und `eventFairness` | Standard Aus |
| Kern | neu `rules/event_rules.dart` | `EventRules.forecast(state, round)` und `roll(state, player)` als reine Funktionen aus Seed+Runde+Spieler |
| Kern | `models/game/game_state.dart` | `pendingEvents` und `activeEffects` (Ablaufrunde), JSON mit Standard leer |
| Kern | `rules/harvest_rules.dart`, `upkeep_rules.dart` | lesen aktive Effekte als Multiplikator (eine Stelle, ein Hilfsaufruf) |
| Kern | `services/game/turn_service.dart` | in `finishRound` Ereignisse auslösen und ablaufen lassen (pur) |
| Befehl | `commands/` | `ChooseEventOption`; Standard „Aussitzen“ am Rundenende |
| KI | neu `agents/rule_based/event_module.dart` | wählt nach einer einfachen Regel (Gegenmittel wenn bezahlbar, sonst Aussitzen) |
| UI | `ui3d/hud/round_report.dart`, `game_hud_3d.dart` | Wetterbericht, Entscheidungsfenster |

Tests: (1) gleicher Seed und gleiche Befehle geben dieselben Ereignisse; (2) Deckel greifen; (3) Aussitzen am Rundenende; (4) Option `Aus` verändert **kein** bestehendes Ergebnis (Hash-Vergleich wie `determinism_check`).

### Risiken
- Das ist die **größte Regeländerung** der vier Themen (Erträge und Unterhalt lesen Effekte). Darum Option, Standard aus, und ein Turnier gegen die KI mit „Normal“.
- Die Neuronalen Netze kennen Ereignisse nicht. Bis zum Neutraining spielen sie nur mit „Aus“.
- Plünderer **ohne** neue Einheiten gehalten (Tribut-Modell), damit die Truppenzahl-Regel unangetastet bleibt.

---

## 4. Auto-Erkunden (neu aufgenommen)

### Was heute da ist
- **Auto-Ernte** und **Auto-Reise** laufen als „Standing Orders“ nur in der App: `flutter_app/lib/services/auto_harvest/` (`auto_order.dart`, `auto_harvest_runner.dart`, `auto_travel_service.dart`, `march_service.dart`). Sie führen **dieselben Befehle wie ein Spieler** aus, sind nicht im Spielzustand und werden in `auto_harvest_save.dart` gespeichert. Meldungen (`AutoNotice`): wartet, Feind nah, blockiert, angekommen, abgebrochen.
- Nebel: `Vision.sight = 12`. Späher haben Zusatzsicht (`UnitSpec.vision`), nur das **Späh-Flugzeug** hat welche (+8). Flugzeuge haben Treibstoff (`fuel`).
- Die KI sucht Rivalen schon automatisch („search along the circle of the starts“, Wachposten, siehe Commits `Fog of war: …`).
- Allierte teilen Sicht (`Vision.sideOf`).

### Konzept
Ein neuer Befehl neben Ernte und Reise: `AutoOrder.explore` mit Modus. Es ist **eine reine App-Funktion** wie die anderen, keine Regeländerung, keine Option nötig.

**Modi** (Bild `d1`):
- *Nach außen*: Fächer um die eigenen Städte, immer zum nächsten unbekannten Feld, verteilt auf mehrere Späher (zwei Späher nehmen nicht dieselbe Richtung).
- *Rivalen suchen*: den Kreis der Startpunkte ablaufen, so wie es die KI tut.
- *Küste folgen*: nur Boote.
- *Gebiet markieren*: Rechteck auf der Karte ziehen.

**Verhalten:**
- Pausiert bei Feind in Sicht (wie `enemyNear` der Auto-Ernte) und meldet. Die Meldung ist ein Fund oder eine Sichtung (`d2`).
- Meldet Funde (Ruine, Rohstoffe, fremde Stadt) und zeigt den erkundeten Anteil.
- Fertig: Einheit kehrt zur nächsten eigenen Stadt zurück, Meldung „fertig“.
- Flugzeuge: Rückflug zum Flugfeld wird mitgeplant (Treibstoff 12), sonst Schaden.
- Wird die Einheit von Hand befohlen, endet der Auftrag (wie bei Ernte).

### Welche Einheiten bekommen das Angebot (Bild `d3`)
Regel: **Angebot nur, wo die Einheit ersetzbar ist, schnell genug (viele Aktionen oder Zusatzsicht) und nichts Wichtigeres zu tun hat.**

| Einheit | Aktionen | Angebot | Grund |
|---|---|---|---|
| Reiter | 4 | **ja** | Standard-Späher, billig, darf verloren gehen |
| Späh-Boot | 5 | **ja** | Küste und Inseln, aber nicht mit Ladung |
| Späh-Flugzeug | 8, Sicht +8 | **ja**, mit Rückflugplanung | Treibstoff 12 |
| Dragoner, Panzer | 3 | nur auf Nachfrage | Kampfeinheit, Heer soll ohne sie auskommen |
| Kriegsschiff, Kreuzer | 4 bis 5 | nur auf Nachfrage | wertvoll, nur ohne Späh-Boot |
| See-Patrouillenbomber | 7 | später als „Patrouille“ | nicht Erkunden |
| Kommandeur | – | **nie** | immer sichtbar (AiView), hoher Wert |
| Siedler, Architekt | 2 | **nie** | Siedler: eigener „Auto-Siedeln“-Vorschlag, Architekt baut |
| Bauer, Holzfäller, Bergarbeiter | 2 bis 3 | **nie** | haben Auto-Ernte |
| Bogen, Soldat, Ritter, Musketier, Kanone, Ramme | 2 bis 4 | **nie** | Heer bleibt in Marsch-Gruppen |
| Fallschirmjäger, Transporter mit Ladung | – | **nie** | Einmal-Einsatz, Ladung |

Prüfbar im Code: Die Kriterien lassen sich aus `UnitSpec` ableiten (`actions >= 4` oder `vision > 0`, nicht `captures`, keine Ladung). Eine feste Liste in der App (Reiter, Späh-Boot, Späh-Flugzeug) ist robuster und einfacher zu testen als eine Formel. Ich würde mit der Liste anfangen.

### Einbau
| Schicht | Datei(en) | Änderung |
|---|---|---|
| App | `services/auto_harvest/auto_order.dart` | `AutoOrder.explore(mode, area)`, JSON mit Standard |
| App | neu `auto_explore_service.dart` | Frontier-Suche über `FogMemory`/erkundete Felder, Verteilung auf mehrere Späher, Pausen und Meldungen |
| App | `auto_harvest_runner.dart` | Aufträge pro Runde ausführen (existierender Weg) |
| App | `auto_harvest_save.dart` | Auftrag speichern |
| UI | `ui3d/hud/action_panel_3d.dart`, `widgets/unified_action_panel.dart` | Knopf „Auto-Erkunden ▾“ bei den erlaubten Einheiten |
| UI | `army_reminders.dart` | Hinweis „Späher untätig“ |

Tests: Späher deckt neues Gelände auf, pausiert bei Feind, Flugzeug kehrt vor Treibstoff-Ende um, Befehl von Hand bricht ab, Kommandeur bekommt kein Angebot.

### Verbindung zu den anderen Themen
- **Thema 2 (Weltgröße):** große Abstände machen Auto-Erkunden und Auto-Reise zur Pflicht.
- **Nebel-Modus:** „Zuletzt gesehen“ und der Erkundungsanteil brauchen dasselbe Wissen.
- **Ereignisse:** Funde (Ruinen) sind ein guter erster Ereignistyp, ohne Risiko.

---

## Reihenfolge, die ich vorschlage

1. **Auto-Erkunden** (nur App, kein Risiko für KI und Training, sofort nützlich, ist Voraussetzung für Thema 2).
2. **Diplomatie Stufe 1** (nur Anzeige, ändert kein Verhalten).
3. **Stadtabstand und Weltgröße** als Option, dann ein Turnier (`near`, `medium`, `far`, `huge`).
4. **Diplomatie Stufe 2**, dann **Ereignisse** (größte Regeländerung, zuletzt).
