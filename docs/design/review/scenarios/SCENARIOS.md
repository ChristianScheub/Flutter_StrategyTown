# Szenarien (Zufallsereignisse): Konzept und Bildschirm-Entwürfe

Nur Dokumentation und Entwurfsbilder, kein Spielcode. Alle Bilder liegen in diesem Ordner, ihre Quelle ist `scenarios.html` (erzeugt mit `make_scenarios.py`, Stil aus `../style.css` und `sc.css`, Bilder mit `shot_scenarios.js`).

## Bilderliste

Alle Bilder sind **Entwürfe** mit Beispielzahlen aus einem gedachten Spiel (Spieler „Du“ mit Eichenau, Salzbach, Nordhafen; Gegner Rotland mit Rotstein). Die Zahlen sind nicht gemessen und werden später abgestimmt.

| Bild | Inhalt |
|---|---|
| `sc01.png` | Wetterbericht im Rundenbericht: sieben Vorhersagen (Dürre, Flut, Seuche, Meteoriten, Nebel, Reiche Ernte, Fund) mit Chance, Beginn, Dauer, betroffenen Städten und „Was du tun kannst“ |
| `sc02.png` | Wetterbericht, Dürre ausgearbeitet: Zahlen, Vorratsverlauf, Speicher, Markt, Ausbildung stoppen |
| `sc03.png` | Wetterbericht früh im Spiel (Runde 62): „Du kannst gerade nichts bauen, aber …“, Weg zum Damm |
| `sc04.png`, `sc05.png` | Handy (390 x 800): Wetterbericht als Bottom-Sheet, Liste und Dürre-Details |
| `sc06.png` | Entscheidungsfenster Dürre: Nahrung tauschen, Speicher bauen, Aussitzen, mit Folgen-Vorschau |
| `sc07.png`, `sc08.png`, `sc09.png` | Flut in drei Phasen: Runde 141 Warnung, Runde 143 Ringe und Schäden, Runde 147 Rückgang mit Schlamm |
| `sc10.png` | Dürre auf der Karte: Uferringe trocken, Landbrücke, gestrandetes Boot, HUD-Etikett, Verderben |
| `sc11.png` | Seuche: Radius, −15 % HP, Heimführen, Wohnhaus, Hinweise |
| `sc12.png`, `sc13.png` | Meteoriten: vier Ringe mit Zähler, danach Krater mit Meteoreisen |
| `sc14.png` | Fund: Ruine entdeckt, Dialog „Du hast gefunden: Artillery (Epoche 2)“ mit Baumausschnitt und Lücke |
| `sc15.png` | Magisches Schwert: Ruine „braucht einen Kommandeur“, Aura Radius 3, Timer |
| `sc16.png` | Nebel (Sicht halbiert) und Reiche Ernte (+30 %) als Meldungen |
| `sc17.png` | Spieloption „Ereignisse“ im Neuen Spiel |
| `sc18.png` | Statistik, Reiter „Ereignisse“: vergangen und kommend, Wirkung in Zahlen |

Hinweise zu den Bildern: Die Flüsse in `sc07` bis `sc09` sind idealisiert (Entwurf). Echte Bilder aus der App für die Pakete 3 und 4 liegen in `docs/pr-screenshots/events2/`; seit dem neuen Kartengenerator gibt es durchgehende Flüsse (siehe den Abschnitt zu den Paketen 3 und 4; die Aussagen zu 4.2 und Frage 1 unten gelten für den alten Generator). `sc01` zeigt alle Arten zugleich; im Spiel liegen meist null bis zwei Vorhersagen vor.

## Stand der Umsetzung (Pakete 1 und 2)

Gebaut im Zweig `scenarios-impl` (Standard **Aus**, mit Aus byte-identisch zum Stand davor). Entscheidungen des Nutzers, die vor diesem Dokument gelten:

- Keine neuen Einheiten und Gebäude; das Lager kommt nicht vor. Der **Speicher** bekommt den zusätzlichen Effekt, dass der Nahrungsvorrat in der Dürre nicht verdirbt.
- **Dürre:** −40 % auf den Endertrag, 30 % des Vorrats verderben (mindestens 5 Runden Unterhalt bleiben), früh nur mild (−25 %, kein Verderben, 4 Runden). Voll ab Runde 60 oder Epoche 2 des Spielers. Das Zurückweichen des Wassers ist Paket 3.
- **Reiche Ernte** +30 % für 5 Runden. **Seuche:** −20 / −15 / −10 % (Medizin, Modern Medicine), mindestens 1 HP, drei Runden keine Heilung außerhalb von Städten, Wohnhaus +10 Prozentpunkte, kein Städtewachstum.
- **Fund:** zufällige Technologie der eigenen Epoche, Lücke im Baum erlaubt, ohne Bibliothek Rohstoffe. **Schwert:** nur Kommandeur, nur menschliche Spieler, Radius 3, ×2 Angriff, 15 Runden, bleibt bei Tod liegen.
- Wetterbericht 3 Runden vorher, Chance als hohe Wahrscheinlichkeit; „Was du tun kannst“ nur mit dem Möglichen (Fehlendes nur, wenn nichts anderes hilft); Häufigkeit Aus / Selten / Normal / Wild (Abstände 14 / 7 / 2 Runden zwischen zwei Gelegenheiten, gemessen etwa alle 28 / 16 / 6 Runden ein Ereignis).

Abweichungen und Auslegungen gegenüber dem Entwurf:

- **Nur „Gleiches Los für alle“** (je Spieler eine Region um die Hauptstadt); der Modus „eine Region für die Welt“ ist nicht gebaut. Die Dürre ist je Spieler mild oder voll, je nach Stand (Runde 60 / Epoche 2).
- **Entscheidungsfenster:** `ChooseEventOption` kennt „Nahrung kaufen“ (am Markt, beim Beginn, aus dem größten Vorrat an Holz, Stein oder Eisen, höchstens bis zum erwarteten Ausfall) und „Aussitzen“. „Speicher bauen“ ist eine Schaltfläche, die zur Stadt führt (kein Befehl). Das Fenster öffnet sich, wenn feststeht, dass die Dürre kommt (eine Runde vorher).
- **Gewissheit:** eine Runde vor dem Beginn steht fest, ob das Ereignis kommt („Es kommt“ oder „Entwarnung“); davor zeigt der Bericht „hohe Chance“, „gute Chance“ oder „möglich“ statt einer Prozentzahl.
- **Seuche:** Mitte ist die größte Gruppe eigener Landeinheiten (Stadt oder Heer) im Moment des Beginns; Radius 4. Die Heilsperre gilt für alle Einheiten des Spielers außerhalb von Stadtzentren (auch Kasernen heilen dann nicht).
- **Fund und Schwert für die KI:** Funde entstehen auch für die KI (zufälliges Betreten möglich), das Schwert nur für Menschen. Die KI-Schätzung in `tactics.dart` kennt das Schwert nicht. Fundorte sind für den Spieler sichtbar, sobald eine eigene Einheit oder ein Gebäude höchstens 12 Felder entfernt war.
- **Aufzeichnung:** `rulesVersion` bleibt 3, denn ältere Aufzeichnungen enthalten keine Ereignisse und bleiben gültig; Aufzeichnungen mit Ereignissen enthalten Option und Zustand im Startbild.
- **Pakete 3 und 4:** siehe den nächsten Abschnitt (gebaut). „Bauen“ im Bericht öffnet das Bau-Menü nicht selbst. Die Zahlen sind erste Werte.

## Stand der Umsetzung (Pakete 3 und 4)

Gebaut im Zweig `scenarios-impl-2`: **Flut, Wasserrückgang der Dürre, Meteoriten, Nebel**. Dieselbe Option wie zuvor (`GameSetup.events`, Standard **Aus**, mit Aus byte-identisch zu `origin/main`); neu ein eigener Schalter **Himmelsereignisse** (`GameSetup.sky`, Standard **Aus**, wirkt nur bei eingeschalteten Ereignissen). Keine neuen Einheiten und Gebäude: der **Damm** bekommt einen zweiten Effekt. Die Frage 1 (Flüsse) ist seit dem neuen Kartengenerator (PR 97) beantwortet: die Flut folgt den **echten Flüssen** der Karte. Bilder: `docs/pr-screenshots/events2/` (Dateinamen und Zweck dort in der README).

**Flut**
- Quellen sind Flussfelder (`WorldKind.river` einer nur aus dem Seed gebauten Karte, also unabhängig vom Spielverlauf) in 40 Feldern um die Hauptstadt, die an Land grenzen. Bis zu **3 Flussabschnitte** (je 9 Felder nach beiden Seiten, mindestens 14 Felder auseinander) steigen **zugleich**. Das Wasser steigt **einen Ring je Runde** (Vierer-Nachbarschaft über Gras und Wald) auf **2 oder 3 Ringe** (Würfel aus Seed, Runde, Spieler), höchstens **400 Felder** je Spieler, und fällt dann einen Ring je Runde (4 bis 6 Runden). Berge und Stadtzentren bleiben trocken.
- Einheiten auf überflutetem Feld kommen aufs **nächste trockene Feld** (zuerst ein leeres, sonst nur mit Freunden) und verlieren **50 % der maximalen HP, mindestens 1 HP bleibt**. Gebäude im Wasser verlieren 50 % der maximalen HP (mindestens 1), nichts wird zerstört. **Farmen im Wasser liefern nichts**, solange ihr Feld überflutet ist. Boote fahren in die Flut. Auf Flutwasser kann kein Damm gebaut werden.
- **Damm**: Land bis **3 Felder** (|dx| + |dy| ≤ 3) um einen Damm wird nicht überflutet, **gleich wem er gehört**; die Flut läuft nicht hindurch; ein Damm, der während der Flut fertig wird, hält die noch nicht überfluteten Ringe zurück.
- **Schlamm**: nach dem Rückgang **+20 % Nahrung der Farm für 10 Runden**, nur auf Feldern, die Gras ohne Ressource waren, außerhalb jeder Stadtfläche lagen und kein Gebäude oder eine Farm trugen (also wo eine Farm stand oder stehen könnte).
- Freischaltung je Spieler: Runde 60 **oder** Epoche 2 (wie die volle Dürre). Gewicht 2, Chance 45 %, ab Runde 20 im Plan; ein schweres Ereignis (nie zusammen mit Dürre oder Seuche, 10 Runden Abstand).
- **Fair**: wer in 40 Feldern um seine Hauptstadt **keinen Fluss und keine Küste** hat, bekommt keine Flut (der Bericht sagt es: „No river or coast within 40 tiles of your capital“). Hat er nur eine Küste (offenes Meer oder See), gibt es eine **Sturmflut** mit höchstens 2 Ringen. Von 40 Seeds (Fenster 40 um den Ursprung) haben 30 einen Fluss in Reichweite, bei den anderen entscheidet die Küste.
- Das Original jedes Feldes steht in `GameEvents.terrain` (Typ, Ressource); zurückgesetzt wird per neuem Tile auf dem **aktuellen** Feld (`Tile.copyWith` kann `resourceType` nicht auf null setzen: das Wasserfeld wird ganz neu gebaut, die Ressource kommt aus dem gemerkten Original zurück).
- Die Stadtfläche (`CityArea`) rechnet während der Flut mit den **Original-Feldern**, so wandert das Land einer Stadt nicht.

**Dürre, zurückweichendes Wasser**
- Nur die **volle** Dürre (Runde 60 oder Epoche 2): die Wasserfelder an Küsten und Flüssen mit Landnachbar (ein Ring) in 14 Feldern um die Hauptstadt fallen **5 Runden** trocken (höchstens 400 Felder): Landbrücken, Furten. Der Meeresgrund ist ein Grasfeld mit gesetztem `hasBuilding` (so kann nichts darauf gebaut werden) ohne Ressource.
- **Boote darauf sind gestrandet** (`ActionError.stranded`, kein Weg, die KI findet nichts). Kehrt das Wasser zurück, kommen Landeinheiten darauf aufs nächste Land (−50 %, 1 HP bleibt), Boote schwimmen wieder.
- Dürre und Flut schließen sich in einer Region aus (die Flut startet nicht, solange für den Spieler eine Dürre läuft; das Wasser weicht nicht, solange eine Flut läuft).

**Meteoriten (Himmelsereignisse)**
- Eigenes Raster: alle 20 / 10 / 4 Runden eine Gelegenheit (Selten / Normal / Wild), jede mit 50 %: etwa alle 40 / 20 / 8 Runden, ab Runde 20.
- **4 Einschläge**, Radius 1, **2 Runden vorher** als Ringe auf beiden Karten (3D: Punkte für die Restrunden in der Mitte, 2D: Zahl) und im Wetterbericht (sicher, mit dem, was von dir in den Ringen liegt). Jeder Einschlag gehört einem Spieler (reihum ab einem Hash, nur Spieler mit Runde 60 oder Epoche 2; ist dessen Umgebung nur Meer, nimmt der nächste ihn) und fällt 5 bis 18 Felder von dessen Hauptstadt: nie ins Wasser, nie auf ein Gebäude, **nie näher als 3 Felder an einer Hauptstadt**, mindestens 6 Felder von einem anderen Einschlag, **höchstens ein Stadtzentrum** in allen Ringen zusammen.
- Einheiten im Ring (keine Flugzeuge, keine Einheiten im Boot) verlieren **60 % der maximalen HP (1 HP bleibt)**, Gebäude 50 % (1 HP bleibt). Das Stadtzentrum ist nicht reparierbar und seine HP entscheiden nicht über die Eroberung: der Schaden dort hat kaum Folgen. Das Mittelfeld wird ein **Berg mit 500 Eisen** (begehbar, Bergarbeiter können dort eine Mine bauen).
- Gegenmittel: nur ausweichen (der Bericht sagt „Move your units out of the rings“); kein Gebäude hilft.

**Nebel**
- Nur in einem Spiel **mit Fog of war** (ohne ihn wird die Art nicht gewürfelt, die Sicht spielt dort keine Rolle). Gewicht 2, Chance 60 %, ab Runde 10, 3 Runden, **alle Spieler**: Sicht 12 → 6. `Vision.sightOf(state)` ist jetzt eine Funktion des Zustands (leerer Ereigniszustand: Frühausstieg, 12 wie zuvor); die Sicht, in der eine Ruine gesehen wird, folgt ihr.

**KI**: wie die Menschen betroffen. Neu `HazardModule` (Einheiten aus Meteoriten-Ringen und von Land, das die Flut hat oder in der nächsten Runde erreicht, aufs nächste sichere Feld) und `AiView.inDanger` für `MapScan(danger:)`. Keine KI-Abstimmung. Das neuronale Netz bleibt unverändert und spielt nur mit der Option Aus.

**Pfad und Zwischenspeicher**: die Karte ändert sich mit `TileMap.withTiles` (eine neue Karte statt vieler `withTile`; `madeFrom` bleibt `null`, damit die Ein-Feld-Abkürzung des Wegfinders nie greift). Die Kontexte des Wegfinders (`identical(map)`), `CityArea` und der Gelände-Renderer verwerfen bei einer neuen Karte, was sie wissen; die gemerkten Wege eines KI-Zuges werden beim Wechsel des Wassers verworfen (`PathFinder.clearMemo`). Getestet: Weg vor und nach Flut, Furt, Rückgang, Boot, gemerkte Wege.

**Grenzen und offen**: die Flut sieht nur die Flussabschnitte um die Hauptstadt; überlappende Fluten zweier Spieler geben ein Feld dem ersten; ein Boot im Wasser bleibt beim Rückzug liegen (gestrandet); die Zahlen (Chancen, Gewichte, 40 / 14 / 3 Felder, 5 und 10 Runden, 4 Einschläge) sind erste Werte und nicht abgestimmt; die Wiederholungs-Version bleibt 3 (ältere Aufzeichnungen mit Ereignissen sind danach nur Daten); die Karten-Marken (Zähler der Ringe) sind im Test als Punkte gezeichnet, weil der Test Text ohne Schriftart als Quadrate malt.

---

## Wie ich gelesen und was ich angenommen habe

Ich habe den Code unter `packages/game_core/lib/src` und `flutter_app/lib` gelesen, aber **nichts ausgeführt außer** einer kleinen Messung der Kartenerzeugung (4.2). Flutter läuft hier nicht, die Entwürfe sind nicht in der App geprüft. Im Text steht **[gelesen]** mit Datei und Funktion, wenn ich es im Code gesehen habe, und **[Annahme]**, wenn es ein Vorschlag oder eine Vermutung ist. Zahlen sind immer Vorschläge.

---

## 1. Ziele und Leitplanken

Ziel: Das Spiel bekommt Abwechslung durch Ereignisse, ohne dass sie sich unfair anfühlen. Aus den früheren Recherchen (`../DEEP_DIVE.md`, Abschnitt 3): Spieler akzeptieren Ereignisse, wenn sie **angekündigt**, **entscheidbar** und **begrenzt** sind.

Leitplanken (verbindlich, vom Nutzer entschieden):

1. **Keine neuen Einheiten und keine neuen Gebäude.** Gegenmittel sind nur vorhandene Gebäude, Technologien und Regeln. Neu sind nur Datenstrukturen: zeitlich begrenzte Effekte, Geländeänderungen mit gemerktem Original und ein Fundort-Marker auf der Karte.
2. **Das Lager (warehouse) kommt nirgends als Gegenmittel vor.** [gelesen: `STATUS_BUILDING_LEVELS.md`: „The warehouse as a whole does nothing“.]
3. **Gleiches Los für alle** (Fairness-Modus): Spieler und KI bekommen dasselbe Ereignis in gleicher Stärke.
4. **Vorwarnung 3 Runden** (Meteoriten 2), im Wetterbericht mit konkreten Handlungen.
5. **Schäden gedeckelt**, nichts wird zerstört, keine Einheit stirbt durch ein Ereignis. **Aussitzen** geht immer, **kein Zeitdruck**, kein Echtgeld.
6. **Häufigkeit wählbar:** Aus / Selten (~30 Runden) / Normal (~15) / Wild (~6).
7. **Deterministisch** aus (Weltseed, Runde, Spieler, Platz) berechnet, kein verbrauchter Zufallsstrom. Wiederholungen (Replays) und Turniere bleiben gültig.
8. **Standard aus**, als Spieloption wie `fogOfWar`, `cityGap`, `diplomacy`. Mit „Aus“ verläuft das Spiel **byte-identisch** wie heute.
9. **Anfangs-Szenarien:** Dürre, Reiche Ernte, Seuche, Flut, Meteoriten, Nebel, Fund (Technologie), Magisches Schwert. **Später** (nur genannt): Waldbrand, Erdbeben, Winter, Handelskarawane.

Zusätzliche Grundregel, die sich aus dem Code ergibt: Die **Vorhersage ist eine reine Funktion** des Zustands (Weltseed, Runde, Optionen, Städte). Es muss kein Fahrplan gespeichert werden; gespeichert werden nur **laufende** Effekte, Geländeänderungen und Fundorte.

---

## 2. Übersicht aller Szenarien

Alle Zahlen sind Vorschläge für das spätere Abstimmen (Tuning). „R“ steht für Runde.

| Szenario | Auslöser und Freischaltung | Vorwarnung | Gebiet und Dauer | Wirkung auf die Karte | Einheiten | Gebäude und Wirtschaft | Gegenmittel (Verfügbarkeit) | Was die KI tut |
|---|---|---|---|---|---|---|---|---|
| **Dürre** | Natur. Mild ab R10 (−25 %, 4 R, kein Verderben, Wasser bleibt). Voll ab R60. | 3 R, Chance 70 % | Region (Kreis Radius 14 um die Hauptstadt jedes Spielers im Fairness-Modus), 6 R. Selten „große Dürre“ überall. | Ufer-Felder (Wasser mit Landnachbar) werden 5 R lang trockenes Land: Landbrücken, gestrandete Boote. | Boote stranden. Kehrt das Wasser zurück, werden Landeinheiten auf dem Feld aufs nächste Land versetzt. | Nahrungsertrag der Farmen in der Region −40 %. **30 % des Nahrungsvorrats verderben** (einmalig beim Start). | **Speicher** (Wahrzeichen, Stadt Stufe 5, 300 Holz 300 Stein 100 Eisen, Architekt) stoppt das Verderben. **Markt** (Technologie Trade): Nahrung tauschen oder nachkaufen. Ausbildung stoppen. Fischerboote nur mit Technologie Fishing. | Baut Speicher früher, wenn Dürre angekündigt (Paket 1, einfache Regel). |
| **Reiche Ernte** | Chance. Ab R10. | 3 R, Chance 55 % | Region, 5 R | – | – | Nahrungsertrag der Farmen +30 % | Nutzen statt Gegenmittel: Überschuss tauschen (Markt), Einheiten ausbilden. | Nichts Besonderes. |
| **Seuche** | Natur. Ab R30. | 3 R, Chance 35 % | Radius 3 bis 5 (Vorschlag: 4) um eine Stadt oder einen Heerhaufen, 3 R | Markierter Radius. | Einmalig **−20 % der maximalen HP** (mindestens 1 HP bleibt); Medizin senkt auf 15 %, Modern Medicine auf 10 %. Heilen **nur in oder neben einer eigenen Stadt**, in Städten mit Wohnhaus schneller. Außerhalb gar nicht (3 R). | Wachstum der Städte pausiert (3 R). Keine Gebäudeschäden. | Truppen heimführen. Medizin (Technologie, Epoche 1). Wohnhaus bauen. Modern Medicine (Epoche 3) wirkt nur auf die Höhe des Schadens. | Zieht verletzte Einheiten nicht gezielt zurück (Paket 2: einfache Regel optional). |
| **Flut** | Natur. Ab R60. | 3 R, Chance 45 % | Rings um Gewässer im Bereich, **2 bis 3 Ringe**, 4 bis 6 R: wachsen (1 Ring je R), dann zurück. | Land um Gewässer wird Wasser, Original wird gemerkt und danach wiederhergestellt. Boote können hineinfahren. Berge und Stadtzentren bleiben trocken. | Werden aufs nächste trockene Feld versetzt, ertrinken nie. | Gebäude auf Wasserfeldern −50 % HP, nie zerstört. Farmen und Camps dort liefern kein Ergebnis, solange ihr Feld unter Wasser steht (Vorschlag, schaltbar, Frage 2). Danach **Schlamm** (+20 % Nahrung, 10 R) nur auf ehemaligem Farmland. | **Damm** (Technologie Hydraulics, Epoche 2) schützt Felder bis 2 Felder um den Damm. Einheiten wegziehen. Auto-Reparatur. | Zieht Einheiten aus der Warnzone (Paket 3, einfache Regel). |
| **Meteoriten** | Himmel, eigener Schalter, Standard selten. Ab R60. | **2 R**, sicher | 4 Einschläge, Radius 1, Mindestabstand 6. Einschlag in einer Runde. | Krater: Feld mit Eisen (Meteoreisen, +500 Eisen, Bergarbeiter bauen ab). | **−60 % der maximalen HP**, nie Sofort-Tod (mindestens 1 HP). | Gebäude −50 % HP. Nie die Hauptstadt, höchstens ein Stadtzentrum. | Einheiten aus den Ringen ziehen, Auto-Reparatur, Bergarbeiter bereithalten. Kein Gebäude hilft. | Zieht Einheiten aus den Ringen (Paket 4). |
| **Nebel** | Natur. Nur mit Fog of war. Ab R10. | 3 R, Chance 60 % | Alle Spieler, 3 R | – | Sicht aller Einheiten und Gebäude **12 → 6** | – | Keines. Späher (Sicht +2) und Türme am Rand helfen etwas. | Nichts. |
| **Fund (Technologie)** | Chance. Ab R10. Nur für Spieler mit Bibliothek. | 3 R, Chance 40 % | Eine Ruine 14 bis 24 Felder von der Hauptstadt, bleibt liegen. | Fundort-Marker, **sichtbar erst wenn gesehen**. | Jede Einheit kann sie aufnehmen (Späher). | Eine zufällige, noch nicht erforschte, nicht laufende Technologie der **eigenen Epoche**, sofort erforscht. | Späher hinschicken. | Folgt einer Ruine, wenn gesehen (Paket 2, einfach). |
| **Magisches Schwert** | Chance. Ab R25. | 3 R, Chance 30 % | Eine Ruine wie oben | Fundort-Marker | **Nur ein Kommandeur** kann es aufnehmen. | ×2 Angriff für alle eigenen Einheiten im Umkreis 3 (|dx|+|dy| ≤ 3) des Kommandeurs, **15 R** lang. Stirbt er, bleibt das Schwert liegen. | Kommandeur hinschicken und die Truppe um ihn halten. | Paket 2: ignoriert es (Frage 3). |

Später, nur genannt: **Waldbrand** (Wald verbrennt, Holzcamps verlieren Ertrag), **Erdbeben** (Gebäude verlieren Stufen, gedeckelt), **Winter** (Bewegung und Ertrag), **Handelskarawane** (Chance auf Tausch). Sie nutzen dieselben Strukturen und sind nicht Teil der Pakete unten.

### Freischaltung („Du kannst gerade nichts bauen, aber …“)

Gegenmittel kommen spät: Der **Damm** braucht Hydraulics (Epoche 2; Weg: Sawmilling 4 R, Forestry 7 R, Shipbuilding 7 R, Hydraulics 9 R, also ≥ 23 Forschungsrunden mit einer Universität). Der **Markt** braucht Trade (Epoche 2, Mathematics davor). Der **Speicher** braucht eine **Stadt der Stufe 5**. [gelesen: `technology.dart`, `building.dart: buildingRequiresTech`, `rules/city_area.dart: landmarkSlotsFor`.]

Darum:
- **Flut und Meteoriten erst ab Runde 60** (ich schlage 60 statt 50 vor, wegen der ≥ 23 Forschungsrunden; [Annahme], wie schnell Spieler wirklich Stufe 5 und Epoche 2 erreichen, habe ich nicht gemessen).
- **Dürre vor R60 nur mild:** −25 %, 4 Runden, **kein Verderben**, Wasser bleibt.
- Chancen (Reiche Ernte, Fund, Schwert) und Nebel von R10 bis R25 an.
- **Im Wetterbericht steht ehrlich**, was gerade nicht geht, mit Grund („braucht Technologie Hydraulics“, „braucht eine Stadt Stufe 5“) und dem, was trotzdem geht (Bild `sc03`).

---

## 3. Die Szenarien im Einzelnen

### 3.0 Gemeinsamer Ablauf (gilt für alle)

- **Planung:** `EventRules.startingAt(state, runde)` liefert, ob und welches Ereignis in `runde` beginnt. Rein aus (Weltseed, Runde, Optionen, Spieler). Platz-Raster: Alle `Abstand` Runden ein Kandidat (Selten 20, Normal 10, Wild 4; weil die Chance unter 100 % liegt, ergibt das die Zielwerte ~30, ~15, ~6 [Annahme]), mit Versatz aus dem Hash. Eine Art wird nach Gewicht aus den freigeschalteten und eingeschalteten Arten gewählt. Himmel (Meteoriten) hat ein eigenes Raster und eine eigene Häufigkeit (Standard selten).
- **Deckel:** nie mehr als ein schweres Ereignis (Dürre voll, Flut, Meteoriten, Seuche) zugleich aktiv; mindestens 4 Runden Abstand zwischen zwei schweren.
- **Vorhersage:** `EventRules.upcoming(state, horizon: 3)` ruft `startingAt` für die nächsten 3 Runden auf. Die **Chance** im Wetterbericht ist die echte Eintrittswahrscheinlichkeit; eine Runde vorher steht fest „kommt“ oder „Entwarnung“.
- **Region (Fairness-Modus, Standard):** jede Region wird **pro Spieler** um dessen Hauptstadt (bei Seuche um die passende Stadt) gebildet, gleicher Radius, gleiche Stärke. Ohne Fairness: eine Region für die ganze Welt an einer gewürfelten Stelle (kann Spieler ungleich treffen). Liegt in der Region eines Spielers nichts Betroffenes (zum Beispiel kein Gewässer bei Flut), steht im Bericht „nicht betroffen“.
- **Beginn:** beim Übergang in die Beginn-Runde (`finishRound` → `nextTurn`, am Ende der Kette wie `withDiplomacyAged`). Einmalige Wirkungen (Verderben, Seuchenschaden, Einschlag) passieren dort.
- **Ertragseffekte** gelten für die Runden `[start, ende]` beim **Einsammeln** am Rundenende (also eine Dürre R99 bis R104 wirkt auf 6 Einsammlungen).
- **Wetterbericht:** ein neuer Abschnitt im Rundenbericht („Wetter“) mit je einer Karte pro Vorhersage: Chance, Beginn, Dauer, betroffene Städte, Wirkung in Zahlen, darunter **Was du tun kannst** (✓ geht, ! geht mit Bedingung, ✗ geht nicht mit Grund). Jede Handlung hat „Zeigen“ (springt auf Karte oder Gebäudeliste) oder „Bauen“/„Tauschen“ (öffnet den vorhandenen Dialog).
- **Entscheiden:** nur wo es eine echte Wahl mit Kosten gibt (Dürre, Bild `sc06`). Ohne Wahl gilt **Aussitzen**. Es gibt **keine neuen Befehle**: alle Handlungen sind vorhandene (`BuildAt`, `BuildOnWater`, `Exchange`, `TrainUnit`, `MoveUnit`, `SetAutoRepair`).

### 3.1 Dürre

**Ablauf (Beispiel Bilder `sc02`, `sc06`, `sc10`):**

| Runde | Was passiert |
|---|---|
| R96 | Vorhersage im Wetterbericht: Dürre, Chance 70 %, Beginn R99, 6 R, Eichenau und Salzbach. |
| R98 | Gewissheit: „kommt“. Entscheidungsfenster (`sc06`). |
| R99 | Beginn: **30 % des Nahrungsvorrats verderben** (18.400 → 12.880). Ufer-Felder im Radius 14 werden trockenes Land. |
| R99 bis R104 | Farmen in der Region −40 %. Wasser bleibt 5 R trocken (R99 bis R103). |
| R104 | Wasser kehrt zurück: Landeinheiten auf Seegrund werden aufs nächste Land versetzt. Boote schwimmen wieder. |
| R104/R105 | Ertrag wieder normal. |

**Zahlen (Vorschläge):**
- Ertrag: **Faktor 0,6 auf den Endertrag jeder Farm in der Region** (nicht als −0,4 im Multiplikator addiert). Warum: Heute ist der Farmertrag `round(foodPerTurn * (food + Landbonus))`. Zöge man 0,4 vom Multiplikator ab (Beispiel 1,7 → 1,3), wären das nur −24 %, nicht −40 %. Mit dem Faktor am Ende gilt „−40 %“ wirklich. Beispiel: 15 von 22 Farmen in der Region zu je 17 Nahrung → je 10, also −105 pro Runde.
- Verderben: **30 % des Vorrats, einmalig beim Start**, aber so, dass **mindestens 5 Runden Unterhalt übrig bleiben** (Deckel). Das Verderben kann also nie Hunger auslösen.
- Mild (vor R60): −25 %, 4 R, kein Verderben, kein Wasserrückgang.
- „Große Dürre“ (selten, ca. jede sechste): gesamte Welt statt Region.

**Warum 30 % des Vorrats und nicht nur ein Ertragsabzug.** [gelesen: `resource.dart: maxAmount = 999999999`, Farmertrag 10 Nahrung je Farm.] Im Spätspiel liegen Vorräte im Hunderttausender-Bereich, die Erträge pro Runde im Bereich von Hunderten. Ein reiner Ertragsabzug von −40 % für 6 Runden kostet dann nur etwa 600 Nahrung und merkt niemand. Verderben als Anteil des **Vorrats** wächst mit dem Vorrat mit und trifft genau das Horten: im Beispiel −5.520 (rund 20 Runden Überschuss). Es ist zugleich **das, was Speicher und Markt sinnvoll macht** (der Speicher hebt es auf, der Markt wandelt vorher in anderes um). Spürbar ist es dort, wo ein Vorrat eine Rolle spielt (mittleres Spiel mit großem Heer und teuren Einheiten, 100 bis 200 Nahrung je Einheit). Bei Vorräten nahe dem Limit von 999.999.999 ist es nur noch ein Betrag, der nichts mehr kauft; dort wirkt kein Ereignis, das nur Nahrung betrifft. [Annahme: Der Spielverlauf im Spätspiel ist von mir nicht gemessen.]

**Gegenmittel (alles vorhanden):**
- **Speicher bauen:** Wahrzeichen (`BuildingType.granary`), braucht eine Stadt Stufe 5 mit freiem Wahrzeichenplatz, 300 Holz, 300 Stein, 100 Eisen, einen Architekten, einmal je Spieler. Heute senkt er den Unterhalt um 10 % (`ResearchRules.granaryDiscount`). **Neu (zusätzlicher Effekt für ein vorhandenes Gebäude):** wer einen Speicher hat, dessen Vorrat verdirbt nicht. Der Nahrungsvorrat gehört dem Spieler, nicht einer Stadt, also schützt der Speicher den ganzen Vorrat.
- **Markt (Technologie Trade):** `Exchange` 2:1, mit Nachbarbonus (Wohnhaus oder Hafen neben dem Markt: +1 je 10 gekaufte Einheiten und Nachbar). Vor dem Verderben Nahrung in Eisen umwandeln (6.000 Nahrung → 3.000 + 300 Bonus), oder bei Knappheit Holz → Nahrung kaufen.
- **Ausbildung stoppen:** jede Einheit isst 1 bis 5 Nahrung je Runde (`UnitSpec.upkeep`). Nichts neu auszubilden spart Unterhalt (Beispiel 6 geplante Einheiten = 11 Nahrung je Runde).
- **Fischerboote** brauchen Fishing (Epoche 2) und stranden bei Wasserrückgang: im Bericht als „nicht möglich“ mit Grund.

**Sonderfälle:**
- **Einheit steht auf einem Feld, das wieder Wasser wird:** Landeinheiten werden aufs nächste begehbare Feld versetzt (Manhattan-Ringsuche, Gleichstand nach (y, x); kein Feld mit feindlicher Einheit, bevorzugt nicht belegt). Einheiten in einem Boot sind nicht betroffen. Boote auf trockenem Feld bleiben liegen („gestrandet“), können sich nicht bewegen und sind angreifbar wie sonst. [Annahme: Gestrandete Boote dürfen nicht abgezogen werden; dann ist die Wirkung einfach.]
- **Bauen auf Seegrund:** nicht erlaubt (zeitweises Gelände, `cannotBuildHere`).
- **Hafen ohne Wasser:** bildet keine Boote aus, solange kein Wasserfeld daneben liegt. [Annahme, aus `NavalRules`: Boote entstehen auf einem Wasserfeld neben dem Hafen.]
- **Dämme, Seesperren, Minen auf trockenem Feld:** bleiben, wirken nur, wenn das Wasser wieder da ist.
- **Landbrücke:** Eine Meerenge, die ≤ 2 Felder breit ist, wird komplett trocken: Rotland kann zu Fuß herüber (Bild `sc10`). Das ist gewollt (Chance und Risiko).
- **Fog of war:** Wer sieht was? Die Karte (Gelände) war nie versteckt; Einheiten und Gebäude weiter nach `Perception`. Die Dürre-Region des Gegners sieht man nur, wo man hinsieht; der Wetterbericht nennt nur die eigenen Städte.
- **KI-Einheiten:** werden gleich behandelt (Versetzen, stranden).
- **Abbruch und Deckel:** nie Hunger durch Verderben (Rest ≥ 5 Runden Unterhalt); Ertragsabzug nur für Farmen und Fischerboote in der Region; Wasserrückgang nur 1 Ring und nur 5 Runden; endet immer nach `ende`.

### 3.2 Reiche Ernte

Nahrung **+30 %** (Faktor 1,3 auf den Endertrag jeder Farm in der Region) für 5 Runden. Beispiel `sc16`: 9 von 22 Farmen → +45 Nahrung je Runde, +225 insgesamt. Keine Handlung nötig; Nutzen: Einheiten ausbilden (Unterhalt trägt), Überschuss am Markt tauschen. Meldung im Rundenbericht (`sc16`), kein Entscheidungsfenster. Deckel: der Faktor gilt nur für Farmen (nicht für Camps und Minen).

### 3.3 Seuche

Auslöser: eine Stadt (im Fairness-Modus die eigene mit den meisten eigenen Einheiten im Umkreis 8) und die Einheiten im **Radius 4** (Spanne 3 bis 5, Manhattan).

| Runde | Was passiert |
|---|---|
| R98 | Vorhersage (Chance 35 %). |
| R100 | Gewissheit. |
| R101 | Beginn: **einmalig −20 % der maximalen HP** aller Landeinheiten im Radius, mindestens 1 HP bleibt. Mit Medizin 15 %, mit Modern Medicine 10 % (Vorschlag, nach Technologie-IDs `medicine`, `modern_medicine`). Städte-Wachstum pausiert 3 Runden. |
| R101 bis R103 | **Außerhalb von Städten heilt niemand**, auch nicht mit Modern Medicine (`healAnywhere`). In oder neben einer eigenen Stadt heilen Einheiten wie bisher (20 %, mit Medizin 30 %). In einer Stadt **mit Wohnhaus** zusätzlich **+10 Prozentpunkte** (Vorschlag). |
| R104 | Ende. Heilen wie bisher. |

Beispiel (`sc11`): Söldner (90 HP) 90 → 76 (−14), Reiter (50 HP) 50 → 42 (−8); ohne Medizin 90 → 72 (−18). In der Stadt wieder 90 nach 1 Runde (30 %).

- **Gegenmittel:** Truppen heimführen (innerhalb des Radius ist das Heilen in der Stadt weiter normal). Wohnhaus bauen (60 Holz, 40 Stein, in einer eigenen Stadt). Medizin erforschen (Epoche 1, `writing` davor). Modern Medicine senkt nur den Schaden. **Keine neue Einheit (kein Arzt), kein neues Gebäude.**
- **Sonderfälle:** Boote und Flugzeuge sind nicht betroffen (Land-Einheiten). Zivilisten (Bauer, Bergarbeiter, Architekt) sind betroffen. Einheiten in einem Boot nicht. Gebäude nicht. **Deckel:** Der Schaden trifft jede Einheit nur einmal je Seuche, nie unter 1 HP, nie Tod.
- **Fog:** Die Seuche des Gegners siehst du nur, wo du hinsiehst. Die eigene steht im Bericht.
- **KI:** Paket 2 ohne Sonderregel (sie heilt wie bisher in Städten); optional später: Verletzte in die Stadt zurückziehen.

### 3.4 Flut

Besonderheit der Karte: **Der Generator erzeugt heute keine durchgehenden Flüsse** (4.2). Die Flut breitet sich darum rings um **Ufer von Gewässern** aus (Seen, Meerbusen, Küsten). „Mehrere Flüsse gleichzeitig“ heißt dann: mehrere Gewässer im Bereich zugleich. Wenn später echte Flüsse entstehen (Frage 1), nutzt dieselbe Regel sie.

**Ablauf (Beispiel `sc07` bis `sc09`):**

| Runde | Pegel | Was passiert |
|---|---|---|
| R139 | – | Vorhersage (Chance 45 %). |
| R141 | Warnung | Pegel steigt: schraffierter Gefahrenbereich (Ring 3), Pfeile an den Gewässern. Letzte Gelegenheit, Einheiten wegzuziehen. Gewissheit. |
| R142 | Ring 1 | Land neben Gewässern wird Wasser. |
| R143 | Ring 2 | Weiter. Einheiten werden versetzt (siehe unten). Schäden an Gebäuden. |
| R144 | Ring 3 | Höchststand (Deckel: 2 bis 3 Ringe, vor R70 höchstens 2). |
| R145 | Ring 2 | Rückgang, 1 Ring je Runde. |
| R146 | Ring 1 | |
| R147 | Ring 0 | **Originalfelder wiederhergestellt**, Schlamm erscheint. |

**Regeln:**
- **Quellen:** Wasserfelder im Bereich (Kreis Radius 14 um die Stadt) mit Landnachbar, aus Gewässern mit mindestens 6 Feldern (kleine Tümpel nicht). Aus der Karte deterministisch gefunden, Reihenfolge nach Abstand, dann (y, x). **Deckel:** höchstens 400 überflutete Felder je Region.
- **Nicht überflutet:** Berge, Stadtzentren, Felder bis 2 Felder neben einem Damm.
- **Einheiten** auf einem Feld, das Wasser wird, werden aufs **nächste trockene Feld** gesetzt (wie bei der Dürre). Sie **ertrinken nie**. Boote können in die überflutete Fläche fahren (die Felder sind für Boote Wasser).
- **Gebäude** auf einem überfluteten Feld verlieren **einmalig 50 % der maximalen HP**, mindestens 1 HP bleibt, nichts wird zerstört. Stadtzentren stehen auf trockenem Feld und sind nicht betroffen. [Der Wiederaufbau kostet halben Preis: `BuildRules.repairStep`.]
- **Ertragsausfall (Zusatz von mir, schaltbar):** Farmen, Holzcamps und Minen auf einem überfluteten Feld liefern keinen Ertrag, solange das Feld unter Wasser steht. Begründung: Heute liest die Ertragsrechnung die HP **nicht** (`GameState.collectResourcesForPlayer`), ein HP-Verlust allein wäre fast folgenlos. Ohne Ausfall ist die Flut harmlos (Frage 2).
- **Damm (Hydraulics, Epoche 2):** Heute ist der Damm eine **Brücke über Wasser** (`dam.dart`, `GameState.hasDamAt`, Land-Einheiten gehen darüber, Boote nicht). **Neu (zusätzlicher Effekt für ein vorhandenes Gebäude):** Land bis 2 Felder (Manhattan) neben einem Damm wird nicht überflutet; die Flut läuft nicht durch geschützte Felder. Er schützt unabhängig vom Besitzer (einfach, deterministisch). Auf einem überfluteten Feld darf **kein neuer Damm** gebaut werden (sonst Notbau gegen die Regel).
- **Schlamm:** nach dem Rückgang **+20 % Nahrung 10 Runden**, **nur auf Feldern, auf denen eine Farm stand oder hätte stehen können**: ursprüngliches Gras (`Tile.canBuildFarm`), nicht auf einer Stadtfläche (Farmen sind `CityArea.outsideOnly`) und im Umland einer Stadt (`CityArea.countrysideCityOf`). In den Bildern ist das vereinfacht als „Gras bis 5 Felder neben einem Stadtzentrum“ gezeichnet. Nicht auf Wald, Berg, Gras fern der Städte. Der Faktor 1,2 gilt für die Farm auf diesem Feld.

**Sonderfälle:**
- **Gebäude auf überflutetem Feld:** bleibt in `state.buildings`, Tile-Typ Wasser, `hasBuilding` bleibt wahr. Wird das Gebäude während der Flut zerstört, setzt das Zurücknehmen `type` zurück und lässt `hasBuilding` wie aktuell (nicht aus dem gemerkten Original).
- **Spieler mit Damm:** siehe oben; im Bericht „Damm hält 3 Farmen“ (`sc08`).
- **Fog of war:** das Gelände ist sichtbar wie bisher; wer wessen Schäden sieht, entscheidet die Sicht. Der Rundenbericht nennt nur Schäden an eigenen Dingen.
- **KI-Einheiten:** werden versetzt, nie vernichtet. Die KI weicht in der Warnphase aus (4.8).
- **Abbruch/Deckel:** Höchststand 3 Ringe, Dauer 6 Runden, am Ende werden **alle** gemerkten Felder zurückgesetzt, auch wenn Befehle oder Eroberungen dazwischen lagen.

### 3.5 Meteoriten

| Runde | Was passiert |
|---|---|
| R101 | **Warnung (2 Runden vorher, sicher):** vier Ringe (Radius 1, Manhattan) sichtbar mit Zähler „Einschlag in 2 R“ (`sc12`). Ringe sind sichtbar, wo man hinsieht (Sicht). Im Bericht steht, was im eigenen Gebiet liegt. |
| R102 | Zähler „in 1 R“. |
| R103 | **Einschlag.** Einheiten im Ring: −60 % der maximalen HP, mindestens 1 HP. Gebäude: −50 % der maximalen HP, mindestens 1 HP. Krater: das Feld wird **Berg mit Eisen** (`type: mountain`, `resourceType: iron`, `resourceAmount: 500`). Das ist begehbar (`Tile.isWalkable` erlaubt Berg mit Eisen), und Bergarbeiter können es abbauen (`HarvestRules.harvest`, Mine baubar). |

- **Auswahl der Ringe:** deterministisch aus (Seed, Runde, Platz). Mindestabstand 6 Felder zwischen Einschlägen. **Nie die Hauptstadt** (keine Mitte näher als 2 an der Hauptstadt), höchstens **ein Stadtzentrum** insgesamt im Ring. Im Fairness-Modus gleich viele Ringe bei jedem Spieler (2 bei 2 Spielern, je ein Ring auf dessen Gebiet und je einer auf freiem Land).
- **Stadtzentrum:** −50 % HP. [gelesen: `BuildRules.repairable` schließt Stadtzentren aus, und die HP eines Stadtzentrums entscheiden nicht über die Eroberung, `build_rules.dart` Kommentar.] Der Schaden hat also kaum Folgen; keine zusätzliche Regel nötig.
- **Gegenmittel:** Einheiten aus den Ringen ziehen (Karte zeigt sie), Auto-Reparatur, Bergarbeiter bereitstellen. **Kein Gebäude und keine Technologie hilft** (ehrlich im Bericht: „Nur ausweichen“).
- **Sonderfälle:** Krater auf einem Feld mit Gebäude: Gebäude bleibt (−50 %), Feld wird Eisenfeld (Gebäude steht darauf, Abbau nicht möglich, bis es weg ist). Krater im Wasser: Feld bleibt Wasser (Ring nur auf Land und Ufer). Krater auf Wald oder Gras: Berg mit Eisen. Fog: Ringe sichtbar wie Sicht; Krater sind dauerhaft sichtbar. KI-Einheiten gleich behandelt.
- **Deckel:** 4 Einschläge, kein Tod, kein Zerstören, Hauptstadt nie.

### 3.6 Nebel

Nur wenn **Fog of war** an ist (sonst hätte er keine Wirkung, [gelesen: `Perception.of` gibt ohne Fog den Zustand zurück]). **Sicht 12 → 6 Felder** für **alle** Spieler, 3 Runden. Türme und Reichweiten bleiben, Späher-Sicht (`UnitSpec.vision`) bleibt als Zuschlag (12/2 + Zuschlag). Meldung (`sc16`). Kein Gegenmittel; ehrlich im Bericht („trifft alle gleich“). Sonderfall: Das Auslaufen am Ende lässt alles wieder sichtbar werden (Sicht ist nur eine Abfrage, keine gespeicherte Änderung).

### 3.7 Fund (Technologie)

**Ablauf:** Eine **Ruine** entsteht als `FindSite` auf einem begehbaren Feld **14 bis 24 Felder von der Hauptstadt** und **mindestens 13 Felder von jeder eigenen Stadt und Einheit** (also nicht in der Sicht), im Fairness-Modus je Spieler eine, sonst eine für die Welt. Der Fundort ist für einen Spieler erst **sichtbar, wenn ihn eine eigene Einheit gesehen hat** (`seenBy`, unabhängig vom Fog-Modus gerechnet, sonst gäbe es ohne Fog kein „unerkundet“). Eine **beliebige Einheit** (typisch der Späher) nimmt sie auf, indem sie dort endet.

**Welche Technologie** (Funktion `EventRules.pickFind`, deterministisch aus Seed und Fundort-Id und dem Zustand beim Aufnehmen):
1. Eigene Epoche = höchste Epoche, aus der der Spieler schon etwas erforscht hat, mindestens 1.
2. Kandidaten: `t.implemented == true`, `t.era == eigeneEpoche`, nicht in `PlayerResearch.completed`, nicht in `active`.
3. Gleichverteilt. Gibt es keinen Kandidaten, aus niedrigeren Epochen. Sonst gibt es Ressourcen statt Technologie.
4. **Voraussetzungen müssen nicht erfüllt sein.** Die **Lücke im Baum ist erlaubt und gewollt** (`sc14`): man bekommt etwas, das sonst noch weit weg wäre, aber nie aus einer höheren Epoche.

**Wie es erscheint:** Dialog „Du hast gefunden: *Artillery (Epoche 2)*“ mit Baumausschnitt: erforschte Voraussetzungen grün, fehlende gestrichelt, die gefundene Technologie gold, die Folge-Technologien grau mit dem, was noch fehlt (`sc14`). Dazu der Satz, was sie freischaltet. Im Technologiebaum (`tech_tree_3d.dart`) trägt sie das Abzeichen „Fund“; im Rundenbericht und in der Statistik (`sc18`) steht eine Zeile. Das Abzeichen wird aus dem Ereignisverlauf gelesen, nicht in `PlayerResearch` gespeichert. [gelesen: `PlayerResearch` kennt nur `completed` und `active`.]

**Besonderheiten aus dem Code:**
- **Bibliothek:** Ohne Bibliothek vergisst der Spieler am Rundenende alles (`ResearchRules.advance`: `PlayerResearch.none`). Darum wird ein Fund nur für Spieler mit Bibliothek ausgewürfelt; fehlt sie bei Aufnahme, warnt der Dialog.
- **Gesundheitsboni:** `ResearchRules.advance` wendet beim Fertigwerden `_upgradeUnits` an. Ein Fund muss denselben Weg nehmen; dafür wird dieser Teil zu einer öffentlichen Hilfe `ResearchRules.grant(state, player, techId)` herausgezogen.
- **Cache:** `_done0` merkt sich die erforschten Technologien **je Mengen-Objekt**; ein Fund muss ein **neues** Set anlegen (`{...completed, id}`), wie es `advance` tut.

### 3.8 Magisches Schwert

**Ablauf:** Fundort wie 3.7, aber nur ein **Kommandeur** (`UnitType.commander`) kann es aufnehmen (`sc15`). Ein anderer Einheitentyp, der darauf zieht, bekommt „braucht einen Kommandeur“; die Ruine bleibt.

**Wirkung:** **×2 Angriff** für **alle eigenen Einheiten im Umkreis 3** (|dx|+|dy| ≤ 3) des Kommandeurs, **15 Runden** ab Aufnehmen. Der Kommandeur selbst zählt mit (Abstand 0). Türme (`virtualTower`) zählen nicht.

- **Stirbt der Kommandeur,** bleibt das Schwert an seinem Ort **liegen**; die **Restzeit bleibt** („noch 9 Runden“). Jeder Kommandeur (auch ein feindlicher) kann es aufnehmen. Der Gegner sieht es erst, wenn er es sieht.
- **Wo wirkt es?** An den Stellen, wo der Schaden berechnet wird (4.6): `CombatSystem.performAttack`, `CombatRules._damageWall` (Ramme gegen Mauer und Gebäude) und die Schätzung der KI in `tactics.dart`.
- **Sonderfälle:** Der Kommandeur steigt in ein Boot: weiter im Umkreis, solange die Position stimmt (Fracht liegt im Boot, `GameState.cargo`: die Position des Kommandeurs ist die des Boots [Annahme]). Der Kommandeur wird gefangen oder wechselt den Besitzer: das Schwert bleibt am Ort liegen. Ablauf nach 15 Runden: Schwert verschwindet.
- **Deckel:** ×2 gilt nur für den Angriff (kein ×2 auf Verteidigung), nur für 15 Runden, nur ein Schwert je Spieler zugleich.

---

## 4. Datenmodell und Andockpunkte im Code

Alle Dateien liegen unter `packages/game_core/lib/src/`, sofern nicht anders angegeben.

### 4.1 Neue Datenstrukturen (Vorschlag)

```
GameState.eventSettings   // EventSettings: Häufigkeit, Arten, Fairness, Vorwarnung. Standard: aus
GameState.events          // GameEvents, Standard leer
  active:   List<ActiveEffect>     // Art, startRound, endRound, Regionen (Mitte, Radius, Spieler), Parameter
  terrain:  List<TerrainChange>    // Position, Original-Typ, restoreRound, Art (flood | dry | mud)
  sites:    List<FindSite>         // Id, Position, Art (knowledge | sword), seenBy, Träger, Restzeit
  log:      List<EventLogEntry>    // Verlauf für Statistik (nur mit withView, nicht in der Prüfsumme)
```

- **JSON:** Schlüssel `eventSettings` und `events` werden **nur geschrieben, wenn sie nicht dem Standard entsprechen**, genau wie `capitals`, `fogOfWar`, `cityGap` in `GameState.toJson` [gelesen: `game_state.dart` ab Zeile 1168]. Beim Laden fehlen sie, also Standard.
- **Option:** `GameSetup.events` (neues Feld mit Standard aus). `GameSetup.toJson` lässt Standardwerte weg und `fromJson` hat `orElse` (so heute bei `fogOfWar`, `citySpacing`) [gelesen: `game_setup.dart`]. Weitergabe in `InitGameForGuiService` wie `setFogOfWar` und `setCityGap` (Zeilen 73 und 74) und `GameStateNotifier` (Zeilen 95 bis 104). `SettingsService` speichert die Wahl (`settings_service.dart`).
- **Ids:** Fundorte bekommen eine **Hash-Id** (Seed, Runde, Art), **nicht** `GameRng.nextId()`. Sonst verschiebt ein Ereignis den Id-Strom und verändert alles danach. [gelesen: `GameRng.nextId`, Recorder speichert `idCalls`.]

### 4.2 Gelände mit gemerktem Original: `TileMap`

**Was ich gelesen habe** (`models/map/tile_map.dart`):
- Das Gelände ist eine **reine Funktion von Seed und Position** (`_generateTile`), die Karte ist unendlich. Was sich im Spiel ändert, steht als **Überschreibung** (`_overrides`, Schlüssel „x,y“).
- `withTile(Tile)` (Zeile 119) liefert eine **neue** Karte; intern hängt es nur die Änderung an (`_IntTiles`, nach vier Änderungen wird die Tabelle zusammengeführt, `_Overrides` merkt eine Kette von Änderungen). Es gibt **keine Rücknahme** (`withoutTile` fehlt). `toJson` schreibt nur `overrides`.
- `Tile.copyWith` kann `resourceType` nicht auf `null` setzen (`resourceType ?? this.resourceType`). `Tile.isWalkable` wird im Konstruktor aus `type` und `resourceType` berechnet.
- `_TileGrid` (gemeinsam für alle Kopien mit gleichem Seed) markiert veränderte Felder (`markOverridden`): ein Feld, das irgendeine Kopie je geändert hat, wird bei **jeder** Kopie in den Überschreibungen nachgesehen und fällt, wenn dort nichts steht, auf das erzeugte Feld zurück. Eine Rücknahme durch einfaches Löschen der Überschreibung wäre also korrekt, nur nicht schnell.

**Vorschlag:**
1. **Wo das Original liegt:** nicht in der Karte, sondern in `GameEvents.terrain` (`TerrainChange(pos, originalType, restoreRound, kind)`). So bleibt `TileMap` unverändert unveränderlich, und Speichern/Laden folgen dem Zustand.
2. **Anwenden:** neue Methode `TileMap.withTiles(Iterable<Tile>)`, die **einmal** eine neue Karte baut (statt N verketteter `withTile`). Grund: Eine Flut ändert bis zu 400 Felder; mit `withTile` wäre das 400-mal `_IntTiles.withTile`, davon 100-mal ein Tabellen-Kopieren. [Annahme: nicht gemessen.]
3. **Zurücknehmen:** nicht das Original-Tile zurückschreiben, sondern **`current.copyWith(type: original)`** auf dem *aktuellen* Feld. Das Feld kann sich inzwischen geändert haben (Gebäude zerstört, `hasBuilding` falsch geworden, Ressource abgebaut). Ein Zurückschreiben des alten Tiles würde das verlieren.
4. **Kleine Speicherstände:** Optional `TileMap.withoutOverride(Position)`, wenn das zurückgesetzte Feld wieder dem erzeugten entspricht (Equatable-Vergleich). Sonst bleiben alle je berührten Felder als Überschreibung in der JSON-Datei (harmlos, nur größer).
5. **Krater** (`type: mountain`, Eisen, 500) ist eine **dauerhafte** Änderung ohne Rücknahme (nur `withTiles`).

**Wie finde ich Flussfelder deterministisch?** [gelesen: `tile_map.dart` Zeilen 186 bis 221.] Der Generator macht drei Arten Wasser: (a) **Seen** (15 % je 15 x 15-Block, rund, Radius 3 bis 7), (b) **„Flüsse“** (Zeilen 201 bis 221): nur auf Linien `x % 50 == 0` oder `y % 40 == 0`, nur wenn `x*y % 100 < 3`, und dann nur jedes dritte Feld mit Schlängelung, also **Punkte, keine durchgehenden Flüsse**, und (c) **Meer und Küste** über Rauschen (`perlin < 0.25`). Ich habe es nachgemessen (Seeds 1, 42, 777, Fenster 121 x 121 um den Ursprung, ein Wegwerf-Skript, nicht im Repository): 15 bis 19 % Wasser, 104 bis 114 Gewässer, **76 bis 81 davon einzelne Felder**, nur 7 bis 8 Gewässer über 100 Felder, das größte 377 bis 494. **Durchgehende Flüsse gibt es nicht.**

Folge für die Flut: Quellen sind **Ufer-Wasserfelder** von Gewässern mit mindestens 6 Feldern im Bereich (Kreis Radius 14 um die Stadt). Für die Suche reicht eine begrenzte Breitensuche (Fenster 40 x 40, Deckel 800 Felder je Gewässer), die Karte wird nur im Fenster abgefragt (`getTileAt`). Das ist unabhängig von Spielerbewegungen und deterministisch. Echte Flüsse wären eine Änderung des Kartengenerators (alte Karten ändern sich dann; Frage 1).

### 4.3 Wegfinder, Zwischenspeicher und Karte

**Gelesen:**
- `rules/path_finder.dart`: Der Kontext je Spieler und Schicht (`_Context.of`, Zeile ~447) wird **nur wiederverwendet, wenn `identical(hit.state.map, state.map)`** (neben Einheiten, Gebäuden, Diplomatie). Das Gelände liest `_enterAt` über `state.map.getTileAt`. Eine **neue Karte (anderes Objekt) macht den Zwischenspeicher ungültig**: gut, kein Stale-Fehler.
- Die Abkürzung `_baseFor` (Zeilen ~670 bis 690) nutzt eine Eltern-Beziehung (`TileMap.madeFrom`), die **nur für genau ein Feld und ein neues Gebäude** gilt (`now.length == before.length + 1`). Bei mehreren geänderten Feldern oder `withTiles` greift sie nicht, der Kontext wird neu aufgebaut. Das ist **korrekt**, nur nicht schnell: einmal je Runde nach einem Ereignis. **Heikel ist nur, dass `madeFrom` bei `withTiles` auf `null` oder auf die vorige Karte zeigen muss**, nicht auf eine Zwischenkarte; sonst könnte die Abkürzung falsche Antworten geben. Test nötig (7).
- `hasDamAt` (`game_state.dart` Zeile 230) ist `buildings.any(...)`, also O(Gebäude) je Aufruf; Wegfinder nutzen stattdessen `_BuildingTiles` mit Dam-Marke (Zeile 555). Ein Ereignis darf `hasDamAt` nicht zur Schutzprüfung für jedes Feld aufrufen; besser einmal die Dämme sammeln.
- `rules/city_area.dart`: `CityArea.of(state)` wird je **Gebäudeliste und Karte** gemerkt und erkennt eine neue Karte (`identical(_keptMap[...], state.map)`), baut also neu (Gelände zählt für Stadtfelder: `_site` = Gras ohne Ressource). Einmal je Rundenänderung, vertretbar. [gelesen.]
- `agents/rule_based/map_scan.dart`: liest `state.map.getTile`, hält nur die Tabelle der **feindlichen Einheiten** je Einheitenliste und Diplomatie (`_hostileTiles`), nichts zum Gelände. Kein Zwischenspeicher zu leeren. `MapScan(danger:)` ist ein Prädikat „Felder, auf denen man nicht endet“ (4.8).
- `flutter_app/lib/ui3d/render/terrain_renderer.dart`: prüft bei geänderter Karte (`mapVersion`) je sichtbarem Chunk die Signatur (`TerrainChunk.signature`) und zeichnet nur bei Änderung neu. Die Flut erscheint also automatisch auf der Karte, ohne neuen Code im Gelände. Überlagerungen (Warnzone, Ringe, Pegelpfeile, Krater-Zähler) gehören in einen eigenen Painter-Teil neben `ScenePainter.defense` und `zones`.
- Boote: `MovementRules.moveUnit` und `PathFinder._enterAt` lassen Boote nur auf `tile.type == water` ohne Dam fahren. Ein überflutetes Feld ist also für Boote befahrbar, ohne dass dafür Code geändert wird.
- Land-Einheiten: `Tile.isWalkable` ist aus `type` abgeleitet; mit Typ Wasser ist das Feld gesperrt (außer mit Dam).
- **Zu prüfen:** `BuildRules`/`EngineeringRules.buildOnWater` fragen `tile.type == water`: auf einem überfluteten Feld könnte sonst ein Damm gebaut werden (3.4).

### 4.4 Erträge, Unterhalt, Verderben

- **Zwei Stellen** rechnen den Farmertrag: `GameState.collectResourcesForPlayer` (Zeile 945) und `UpkeepRules.foodIncome` (Zeile 31; wird von der KI und der Anzeige benutzt). Beide brauchen denselben neuen Faktor. Vorschlag: eine Hilfe `EventRules.foodFactorAt(state, playerId, position)`, die beide aufrufen; Test: beide Rechnungen liefern dieselbe Zahl.
- `UpkeepRules.foodIncome` hält einen **Zwischenspeicher je Gebäudeliste** (`_incomes`, Schlüssel Gebäudeliste, Spieler und Multiplikator). Ein Ereignisfaktor, der sich mit der Runde ändert (Dürre beginnt und endet), ohne dass sich die Gebäudeliste ändert, würde **veraltete** Werte liefern. Der Schlüssel muss den Faktor (zum Beispiel einen Zähler `events.version`) einschließen.
- **Verderben:** in `UpkeepRules.apply` oder als eigener Schritt in `EventRules.endOfRound` beim Beginn. Der Vorrat ist `GameState.getPlayerResources(player).getAmount(ResourceType.food)`; Abzug mit `subtract`. Deckel: Rest ≥ 5 × `upkeepOf`. Speicher: `ResearchRules.hasLandmark(state, player, BuildingType.granary)` (vorhanden).
- **Heilung:** `rules/healing_rules.dart`: `HealingRules.heal(units, buildings, {fractionFor, healsAnywhere})` kennt nur Einheiten und Gebäude, nicht den Zustand. `_healed` heilt in oder neben einer eigenen Stadt (Stadtzentrum ≤ 1 Feld, Kasernen nur für Kampfeinheiten) mit `ResearchRules.healFraction` (heute 0,2, mit Medizin 0,3) und außerhalb nur mit `healsAnywhere` (Modern Medicine) mit einem Viertel (5 %). Für die Seuche: zwei neue optionale Rückrufe `blocked(unit)` (außerhalb der Stadt in der Seuche) und `bonusFor(unit)` (Wohnhaus in der Stadt, +0,10). Der Aufruf steht in `GameState.nextTurn` (Zeile ~923).
- **Angriff:** `models/combat/combat_system.dart` Zeile 24: `attack = 1 + ResearchRules.attackBonus(...)`; `rules/combat_rules.dart` Zeile 333 (Rammen); die KI schätzt in `agents/rule_based/tactics.dart` Zeile 116. `ResearchRules.attackBonus` hält einen Zwischenspeicher je Technologieliste (`_bonusesOf`); der Schwert-Faktor darf **nicht** dort eingebaut werden, sondern als eigener `EventRules.attackFactor(state, attacker)`, der den Schaden multipliziert (`damage = raw * attack * kind / defence * schwert`).
- **Sicht:** `rules/fog_of_war.dart` Zeile 14: `Vision.sight` ist eine **Konstante** (12), benutzt in `Vision.of` (Fern-Augen `sight + u.spec.vision`), `Vision.sees` (Zeile 77), `FogRules._reachAt` (Zeilen 376 bis 379) und der Inkrementalpflege (Zeile 273). Für den Nebel muss die Sicht eine **Funktion des Zustands** werden (`Vision.sightOf(state)`: 12, im Nebel 6). Die 12 als Zellgröße des Rasters (`_cell`) darf bleiben, die Prüfung `<= sight` nimmt den Wert. Gewöhnlich ändert sich die Sicht nur an Rundengrenzen, und `FogRules` verwirft Zwischenspeicher bei neuer Runde (`before.turn != real.turn`, Zeile 220); das ist zu bestätigen.
- **Unterhalt/Hunger:** Verderben mit Deckel kann `_starve` nicht auslösen.

### 4.5 Rundenende

`services/game/turn_service.dart: TurnService.finishRound` (Zeile 69) ist **pur**: Türme feuern, `cleanedCargo`, `next.nextTurn()`, `withoutEliminatedAssets`, `FogRules.endOfRound`, `withRoundStats`. `GameState.nextTurn` (Zeile 907) sammelt Erträge, `UpkeepRules.apply`, `ResearchRules.advance`, `HealingRules.heal`, erhöht `turn`, dann `autoRepairAll`, `cleanedCargo`, `withHomelessTracked`, `withDiplomacyAged` (letzte Zeile der Kette).

**Einhängen:** `EventRules.endOfRound(state)` **am Ende dieser Kette**, direkt nach `withDiplomacyAged()`, mit **Frühausstieg**, wenn `eventSettings` aus ist und `events` leer ist (genau wie `DiplomacyRules.endOfRound`, das bei leeren Beziehungen `state` unverändert zurückgibt). Dann ist mit der Option „Aus“ nichts anders: derselbe Zustand, dieselbe JSON, dieselbe Prüfsumme. Zu diesem Zeitpunkt ist `state.turn` die **neue** Runde; Anfang und Ende von Effekten werden dagegen geprüft.

Reihenfolge in `EventRules.endOfRound`: (1) abgelaufene Effekte beenden (Gelände zurück, Einheiten versetzen), (2) neue Ereignisse mit `startRound == turn` beginnen (einmalige Wirkungen, Gelände, Fundorte), (3) Wachstum laufender Ereignisse (Flut-Ringe), (4) Fundorte aufnehmen, (5) Verlauf eintragen. Fundorte werden außerdem **nach jedem `MoveUnit`** geprüft (Aufnehmen sofort, nicht erst am Rundenende), im Ausführer der Bewegung (`MovementRules.moveUnit`).

### 4.6 Technologie-Auswahl beim Fund

`models/research/technology.dart`: `Technology.era` (1 Antike, 2 Entdeckung, 3 Neuzeit), `Technology.implemented`, `TechTree.standard`, `TechTree.eraKeys = {1: 'ironworking', 2: 'engineering'}`, `TechTree.eraProgress = 0.6`. `PlayerResearch.completed` (Menge), `PlayerResearch.active` (Universität → laufende Forschung). `ResearchRules.available` fordert zusätzlich `eraUnlocked` und erfüllte `requires`; **der Fund umgeht beides absichtlich** (3.7). Epoche des Spielers: `max(era)` über `completed`, mindestens 1. `ResearchRules.canBuild` und `canTrain` lesen `completed`, ein gefundener Eintrag schaltet Gebäude und Einheiten also sofort frei (Beispiel: Artillery schaltet die Kanone frei).

### 4.7 Wo man Speicher, Markt, Damm, Wohnhaus bauen darf

| Was | Voraussetzung (gelesen) | Quelle |
|---|---|---|
| **Speicher** (granary) | Wahrzeichen: eigene Stadt **Stufe ≥ 5** (`landmarkSlotsFor`: Stufe 5 bis 7: 1 Platz, ab 8: 2), Platz in der Stadt frei, einmal je Spieler (`alreadyBuilt`), 300 Holz, 300 Stein, 100 Eisen, Architekt; keine Technologie | `building.dart: landmarkTypes, _landmarkCost`; `build_rules.dart: zoneError` (cityTooSmall, cityLimit, alreadyBuilt); `city_area.dart: landmarkSlotsFor` |
| **Markt** (market) | Technologie **Trade** (Epoche 2, `mathematics` davor), 120 Holz, 60 Stein, Architekt, in einer eigenen Stadt | `buildingRequiresTech`, `baseBuildingCosts`, `CityArea.cityOnly` |
| **Damm** (dam) | Technologie **Hydraulics** (Epoche 2: `shipbuilding`, `masonry` davor), 80 Holz, 150 Stein, **Architekt am Ufer** auf einem **Wasserfeld**, `BuildOnWater`, 2 Aktionen | `engineering_rules.dart: buildOnWater` |
| **Wohnhaus** (housing) | 60 Holz, 40 Stein, Architekt, in einer eigenen Stadt (`CityBuilding`), drei Stufen | `baseBuildingCosts`, `maxBuildingLevels` |
| **Lager** (warehouse) | **nicht verwendet** (hat keine Wirkung) | `STATUS_BUILDING_LEVELS.md` |

### 4.8 Spielstand, Wiederholung, Aufzeichnung

- **Spielstand:** siehe 4.1 (nur bei Nicht-Standard geschrieben, alte Spielstände laden weiter).
- **Wiederholung:** `commands/game_recorder.dart`: `rulesVersion = 3` (Zeile 18); Wiederholungen mit anderer Version werden nur als Daten gelesen. Ereignisse hängen **nur am Zustand und am Rundenende**, nicht an Befehlen; die Wiederholung spielt dieselben Befehle ab, das Rundenende (`finishRound`) rechnet die Ereignisse neu und bekommt dasselbe Ergebnis. Das Startbild der Aufzeichnung ist `state.toJson()` und enthält `eventSettings` und `events`. Die Prüfsumme (`GameRecorder.checksum`) nimmt `toJson(withMap: false, withView: false, …)`: **die Karte ist nicht in der Prüfsumme**, `events` (mit `terrain`) **schon**. Damit prüft die Summe Gelände-Änderungen mittelbar über `terrain`. **Entscheidung:** `rulesVersion` auf 4 beim ersten Ereignis-Paket und bei jeder späteren Änderung der Ereigniszahlen; ältere Aufzeichnungen bleiben „nur Daten“. [gelesen; Entscheidung von mir.]
- **Rekorder:** Fundorte und Einheiten im Boot bringen keine neuen Befehle; `CommandCodec` bleibt unverändert.
- **Determinismus:** keine `Random()`-Aufrufe aus `GameRng.misc` (der verbrauchte Strom). Würfeln mit `Random(seed)` aus einem Hash (Weltseed `map.seed`, Runde, Spieler, Platz), wie `TileMap._cellSeed` es schon tut. Der Hash muss mit kleinen Faktoren und `& 0x7fffffff` auskommen (Multiplikationen unter 2^53), weil das Spiel auch im Web läuft (Hinweis im Code: „Plain arithmetic keeps the key exact on the web too“, `tile_map.dart`). [Annahme: `Random(seed)` ist auf allen Plattformen gleich, wie es das Gelände schon voraussetzt.]

### 4.9 Spielregeln, die sich ändern (ein Blick)

| Datei | Funktion | Änderung | Risiko |
|---|---|---|---|
| `models/game/game_state.dart` | Felder, `copyWith`, `toJson`, `fromJson`, `nextTurn`, `collectResourcesForPlayer` | `eventSettings`, `events`; Ertragsfaktor | mittel (zentrale Datei) |
| `rules/upkeep_rules.dart` | `foodIncome`, `apply` | Faktor, Zwischenspeicher-Schlüssel, Verderben | **hoch** (Zwischenspeicher) |
| `rules/healing_rules.dart` | `heal`, `_healed` | zwei Rückrufe | niedrig |
| `models/combat/combat_system.dart`, `rules/combat_rules.dart`, `agents/rule_based/tactics.dart` | Schaden | `attackFactor` | niedrig |
| `rules/fog_of_war.dart` | `Vision.sight` | Funktion statt Konstante | mittel |
| `rules/research_rules.dart` | `advance` | `grant` herausziehen | niedrig |
| `models/map/tile_map.dart` | `withTiles` (neu), optional `withoutOverride` | neue Methode | **mittel** (viele Zwischenspeicher hängen an der Karte) |
| `rules/build_rules.dart`, `rules/engineering_rules.dart` | `zoneError`, `buildOnWater`, `cityUpgradeError` | auf zeitweisem Gelände nicht bauen, Dämme nicht im Hochwasser, Stadtwachstum in Seuche | niedrig |
| `rules/action_result.dart` | `ActionError` | neue Fehler **am Ende** der Aufzählung (Fehler werden nach Namen übergeben) | niedrig |
| `services/game/turn_service.dart` / `game_state.dart: nextTurn` | Rundenende | `EventRules.endOfRound` | mittel |
| neu `rules/event_rules.dart`, `models/game/game_events.dart` | – | Hauptteil | – |

---

## 5. KI

[gelesen: `agents/rule_based/map_scan.dart`, `ai_view.dart`, `military_module.dart`.]

- **Gefahrenzonen:** `MapScan(state, danger: …)` nimmt ein Prädikat „Felder, auf denen man nicht endet“; es wird heute mit `v.inTowerRange` (`ai_view.dart` Zeile 1377) gefüllt (`military_module.dart` Zeilen 342, 497, 728). Man bleibt in einer Gefahrenzone stehen, wenn man schon darin steht, und geht nicht neu hinein.
- **Minimal nötig:** ein neues Prädikat `AiView.inEventZone(p)` (Meteoriten-Ringe, Flut-Gefahrenbereich in der Warnphase), **mit** `inTowerRange` zusammengeführt (`p => inTowerRange(p) || inEventZone(p)`), und ein kleiner Schritt in der Rundenplanung (`EventModule`, neue Datei `agents/rule_based/event_module.dart`): Einheiten, die in einer Zone stehen, gehen zum nächsten sicheren Feld (`MapScan.nearest`/`stepToward`). Mehr nicht.
- **Dürre:** die KI baut Wahrzeichen schon (`research_module.dart` zählt `landmarkTypes`); eine Dürre-Vorhersage hebt den **Speicher** in der Reihenfolge nach vorn. Marktnutzung bleibt unverändert (`trade_module.dart`).
- **Fund, Schwert:** Paket 2: sieht die KI einen Fundort, schickt sie die nächste Einheit (Kommandeur für das Schwert), wenn es sicher ist. Das Schwert nützt der KI wenig, weil ihre Kommandeure Bauer sind (`front_builder.dart`) und ihr Heer nicht an einem Kommandeur hängt; das ist ein Vorteil für Menschen, der später durch „Heer folgt Kommandeur“ ausgeglichen werden könnte (Frage 3).
- **Neuronale KI bleibt unverändert** (`agents/neural/*`, `tool/train_es.dart`): sie kennt keine Ereignisse und spielt nur mit der Option „Aus“. Die Turniere und das Training laufen mit dem Standard.

---

## 6. Oberfläche

Dateien in `flutter_app/lib/` (gelesen, soweit angegeben):

- `ui3d/hud/round_report.dart`: `ReportSection` (`underAttack`, `needsYou`, `done`) und `RoundReport.between(before, after, me)`, der aus dem Vergleich zweier Zustände Zeilen macht. **Neu:** Abschnitt `weather` und Karten mit „Was du tun kannst“. Die Vorhersage kommt aus `EventRules.upcoming(state)`, nicht aus dem Vergleich. Bilder `sc01` bis `sc05`.
- `ui3d/hud/game_hud_3d.dart` (1364 Zeilen): Chip „☀ Dürre · noch 4 Runden“ oben (`sc10`), Wetter-Knopf mit Zahl, Meldungen (`sc16`).
- Die 3D-Karte `ui3d/render/`: `terrain_renderer.dart` zeichnet geänderte Gelände von selbst (4.3). Neu: ein Überlagerungsteil (Warnzone schraffiert, Flutringe, Pegelpfeile, Krater-Zähler, Fundort-Raute, Schwert-Aura) neben `ScenePainter.defense` und `zones` (`scene_painter.dart`); Wasserrückgang als Sandton über `water_fx.dart`.
- `ui3d/hud/stats_3d.dart`: `StatsTab` (`overview`, `economy`, `military`, `buildings`, `research`, `timeline`). **Neu:** Reiter `events` (`sc18`).
- `screens/start/new_game_screen.dart` (Abschnitt Fog of war ab Zeile ~140): neuer Abschnitt „Ereignisse“ (`sc17`) mit Häufigkeit, Arten (Chancen, Natur, Himmel), Fairness „Gleiches Los für alle“, Vorwarnung, Vorschau „So fühlt sich Normal an“ (aus derselben Planungsfunktion für 75 Runden berechnet, mit einem festen Beispiel-Seed).
- `ui3d/hud/tech_tree_3d.dart`: Abzeichen „Fund“; Dialog aus `sc14`.
- Handy: Das Wetter ist ein Bottom-Sheet (`sc04`, `sc05`); die Knöpfe sind dieselben.

---

## 7. Tests

Nach dem Muster der vorhandenen Tests (`packages/game_core/test`, zum Beispiel `fog_of_war_test.dart`, `diplomacy_test.dart`, `recording_test.dart`, `tile_map_test.dart`):

1. **Je Ereignis ein Szenario-Test** mit festem Seed: Dürre (Ertrag −40 %, Verderben, Speicher hebt es auf, Rest ≥ 5 Runden Unterhalt), Reiche Ernte, Seuche (HP, mindestens 1, kein Heilen außerhalb, Wohnhaus, Medizin senkt), Flut (Ringe wachsen und gehen zurück, Original zurück, Einheiten versetzt, Damm schützt, Schlamm nur auf Farmland), Meteoriten (Ringe, Mindestabstand, nie Hauptstadt, Krater mit 500 Eisen), Nebel (Sicht 6), Fund (Epoche, nicht erforscht, `implemented`, Lücke erlaubt), Schwert (nur Kommandeur, ×2 im Umkreis 3, bleibt liegen).
2. **Determinismus:** zweimal dasselbe Spiel mit demselben Seed ergibt dieselben Ereignisse und dieselbe Prüfsumme; Wiederholung (`GameRecorder.replay`) stimmt in jeder Runde.
3. **Option aus = byte-identisch:** dieselbe Partie mit `EventSettings.off` ergibt dieselbe JSON und Prüfsumme wie auf dem heutigen Stand (Vergleich wie `tool/determinism_check.dart`).
4. **JSON-Rundlauf:** `GameState.fromJson(toJson())` mit laufender Flut, Dürre, Fundort; ein alter Spielstand ohne die Schlüssel lädt.
5. **Zwischenspeicher:** `UpkeepRules.foodIncome` und `collectResourcesForPlayer` stimmen überein, auch beim Wechsel Dürre → normal ohne neue Gebäudeliste.
6. **Kartenänderung:** nach `withTiles` und Zurücknahme gleicht `getTile` dem Original; `TileMap.madeFrom` stimmt; ein Wegfinder-Lauf vor und nach der Flut sieht die neuen Felder (Einheit findet keinen Weg durch Wasser, Boot findet ihn).
7. **KI:** eine KI-Partie mit Ereignissen „Wild“ läuft 200 Runden ohne Fehler; Einheiten in Meteoriten-Ringen ziehen ab.
8. **Fairness:** im Fairness-Modus bekommen alle Spieler dasselbe Ereignis in gleicher Stärke (gleiche Radien, gleiche Ringzahl).

---

## 8. Umsetzungsreihenfolge

| Paket | Inhalt | Aufwand | Wichtigste Risiken |
|---|---|---|---|
| **1** | Rahmen: `EventSettings`, `GameEvents`, JSON, Hash und Planung, `EventRules.upcoming`, Hook am Rundenende, Ertragsfaktor an den **zwei** Stellen, Zwischenspeicher-Schlüssel, Verderben, Wetterbericht (Bilder `sc01` bis `sc06`), Spieloption (`sc17`), Statistik (`sc18`); **Reiche Ernte** und **Dürre** (ohne Wasserrückgang) | **L** | Zwischenspeicher von `foodIncome`; `rulesVersion`; byte-identisch mit „Aus“; Zahlen abstimmen |
| **2** | **Seuche** (Heil-Rückrufe, Wachstumssperre), **Fund** (Fundorte, Technologie, Dialog), **Schwert** (Kommandeur, Aura, ×2) | **M bis L** | `grant` aus `advance` herausziehen; Fundort-Sicht ohne Fog; Schwert für die KI wenig nützlich |
| **3** | **Flut** (`TileMap.withTiles`, Rücknahme, Versetzen, Ringe, Damm-Schutz, Schlamm, Überlagerung; **Dürre-Wasserrückgang** gleich mit, gleiche Mechanik) | **L** | Wegfinder und `CityArea` bei Kartenänderung; Dämme im Wasser; Leistung bei 400 Feldern; „keine Flüsse“ (Frage 1) |
| **4** | **Meteoriten** (Ringe, Krater, Warnung), **Nebel** (`Vision.sightOf`) | **M** | Sicht als Funktion (Zwischenspeicher in `FogRules`); Stadtzentrum nicht reparierbar |

Reihenfolge begründet: Paket 1 liefert den Rahmen und die zwei Szenarien **ohne Geländeänderung**; Paket 3 trägt das größte Risiko und wird darum nach den leichteren gebaut, wenn Rahmen und Wetterbericht schon stehen.

---

## 9. Offene Fragen an den Nutzer (nur echte)

1. **Flüsse:** Der Kartengenerator erzeugt **keine durchgehenden Flüsse** (nur Seen, Meer und einzelne Punkte, 4.2). Soll die Flut rings um **Ufer von Gewässern** ausgehen (mein Vorschlag, keine Kartenänderung), oder sollen **echte Flüsse** als neues Geländemerkmal entstehen (verändert alle neuen Karten, alte Spielstände bleiben, braucht eine Generatorversion)?
2. **Ertragsausfall bei Flut:** Heute liest die Ertragsrechnung die HP nicht; ein reiner HP-Verlust wäre fast folgenlos. Soll eine Farm im Wasser **keinen Ertrag** liefern, solange ihr Feld unter Wasser steht (mein Vorschlag, schaltbar)?
3. **Schwert und KI:** Soll die KI das Schwert **nicht** nutzen (Vorteil für Menschen, einfach), oder soll später das Heer dem Kommandeur folgen, damit es der KI ebenfalls hilft?
4. **Damm-Schutz:** Soll der Damm (heute eine Brücke) zusätzlich **Land bis 2 Felder daneben vor der Flut schützen**, und zwar unabhängig vom Besitzer (mein Vorschlag)?
5. **Freischaltung:** Flut, Meteoriten und volle Dürre ab **Runde 60** (ich habe die ≥ 23 Forschungsrunden bis Hydraulics zugrunde gelegt, nicht gemessen). Passt das, oder soll es von der Epoche des Spielers abhängen?
6. **Chance unter 100 %:** Im Wetterbericht steht „Chance 70 %“, und eine Runde vorher gilt „kommt“ oder „Entwarnung“. Gewünscht, oder soll jede Vorhersage sicher eintreten?

Alles Weitere (Radien, Zahlen, Texte) habe ich entschieden und oben als Vorschlag gekennzeichnet; es wird beim Tuning angepasst.
