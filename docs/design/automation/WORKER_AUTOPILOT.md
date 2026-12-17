# Handwerker-Autopilot: verteilen statt Haufen

<<<<<<< HEAD
=======
**Gebaut** (Branch `autopilot-workers`): Abstimmung beim Ernten und Autopilot je Typ mit „Ernten“ und „Bauen“ für Bauer, Holzfäller und Bergmann gleich. Entschieden: standardmäßig aus, keine Obergrenze je Stadt (es gilt: so lange es freie Plätze gibt und man zahlen kann). Die Zuweisung ist ein Greedy in Einheiten-ID-Reihenfolge, nicht die Sortierung aller Paare aus Abschnitt 2.

>>>>>>> origin/main
Konzept, kein Code. Erster kleiner Schritt aus `CONCEPT.md`: Bauern, Holzfäller und Bergleute sollen sich ohne Klicks sinnvoll verteilen, auch wenn man beliebig viele ausbildet.

## 1. Das Problem, gemessen

Beobachtung aus dem Spiel: 20 Bauern am selben Punkt laufen alle zum selben Feld, und nur zwei bekommen etwas.

Nachgestellt mit einem Wegwerf-Test (nicht eingecheckt): 20 Bauern an einem Punkt, 10 Nahrungsfelder mit je 90 Nahrung in 4 bis 12 Feldern Entfernung, Auto-Ernte an.

| Runde | Nahrung dazu | Einheiten, die etwas taten | belegte Felder | größter Haufen |
|---|---|---|---|---|
| 1 | 0 | 20 von 20 | 3 | 20 |
| 2 | 90 | 20 von 20 | 4 | 18 |
| 3 | 90 | 20 von 20 | 5 | 15 |
| 4 | 90 | 20 von 20 | 6 | 9 |
| 5 | 45 | 20 von 20 | 6 | 9 |
| 6 | 135 | 20 von 20 | 7 | 9 |

In sechs Runden kamen 450 Nahrung zusammen. Ein Bauer erntet bis zu 15 je Aktion bei 3 Aktionen je Runde, 20 Bauern könnten also rund 900 je Runde holen, solange es Felder gibt. Die Zahlen sind ein Beispiel, kein Spielwert.

**Ursache** (`auto_harvest_service.dart`, `_target`): Jede Einheit wählt das nächste Feld mit Vorrat. Einheiten, die nur unterwegs sind, haben nichts geerntet, das Feld sieht also noch voll aus, und die nächste Einheit wählt es ebenfalls. Das Feld enthält 60 bis 120, ein Besuch erntet 15 je Aktion. Zwei bis drei Bauern leeren es, alle anderen stehen dann herum und wählen in der Folgerunde das nächste, das sie ebenfalls alle zugleich wählen. Einheiten dürfen sich beliebig stapeln (nur feindliche blockieren), nichts bremst den Haufen.

Das Ergebnis: ein Haufen wandert über die Karte, statt dass sich die Gruppe verteilt.

## 2. Abstimmung der Einheiten (Voraussetzung für alles andere)

Eine **Belegung** (Claims) pro Planungslauf, im Dienst `AutoHarvestService` und im Läufer gemerkt:

1. **Kapazität eines Feldes**: wie viele Einheiten es in dieser Runde sinnvoll bedienen kann, `ceil(Vorrat / Ertrag je Besuch)`, mindestens 1. Ein Feld mit 90 Nahrung bedient bei 15 je Ernte sechs Ernten, bei 3 Aktionen also zwei Bauern.
2. **Zuweisung statt „nächstes Feld“**: alle Einheiten des Auftrags werden gemeinsam geplant. Aus allen Paaren (Einheit, Feld) in Reichweite werden die Kosten (Weglänge, Entfernung vom Zuhause wie heute) sortiert und der Reihe nach vergeben, solange das Feld Kapazität hat. Das ist eine einfache, deterministische Näherung der besten Verteilung. Gleichstand: Kosten, dann Feld (y, x), dann Einheiten-ID.
3. **Merken**: eine Einheit behält ihr Feld über die Runden, bis es leer ist, statt jede Runde neu zu wählen. Das verhindert Zickzack und lässt die Belegung stabil bleiben (so wie `ExploreMemory` es für Späher macht).
4. **Ohne Platz**: Einheiten ohne freie Kapazität in Reichweite warten und melden es („kein freies Feld in Reichweite“). Die Reichweite von 12 Feldern bleibt, nur wenn für ein großes Gefolge Platz fehlt, wächst sie schrittweise.
5. **Leistung**: Einheiten am selben Startpunkt teilen den Wege-Zwischenspeicher (`PathFinder.reachable` ist nach Start und Budget gespeichert). Die Zuweisung selbst ist ein Sortieren, das bei 500 Einheiten und wenigen Feldern in Millisekunden liegt.

Gilt für alle drei Handwerker und für Auto-Reise-Ziele mit Bau (dort wählt der Spieler das Ziel selbst, die Belegung verhindert nur doppelte Bauplätze).

## 3. Autopilot je Einheitentyp

Ein Schalter je Typ in der Verwaltung („Handwerker“). Er gilt für alle vorhandenen und alle neuen Einheiten des Typs. Eine von Hand angefasste Einheit oder ein von Hand ausgeschalteter Auftrag bleibt aus (Handsperre), bis man ihn für diese Einheit wieder einschaltet. Eine Meldung je Runde: „4 neue Holzfäller im Autopilot“.

Mögliche Werte je Typ:

| Typ | Aus | A: Ernten | B: Hütte bauen |
|---|---|---|---|
| Bauer | ja | Nahrung | Farm (auf freiem Gras) |
| Holzfäller | ja | Holz | Holzhütte (im Wald) |
| Bergmann | ja | **nur Stein** (Eisen gibt es keinen Autopiloten) | Mine auf einem Steinfeld |

Die Wahl „Bergmann erntet Eisen“ bleibt von Hand.

### A: neue Einheit erntet sofort

Ohne weiteres Bauen: neue Einheit bekommt den Auftrag `AutoOrder(resource)` am Rundenbeginn, und sofort nach der Ausbildung, solange sie noch Aktionen hat. Mit der Abstimmung aus Abschnitt 2 verteilen sich 20 neue Bauern über die Felder.

### B: neue Einheit baut die nächste sinnvolle Hütte

Beachte: **Bauen verbraucht die Einheit.** `BuildRules` setzt `consumesUnit: true` für Farm, Holzhütte und Mine. Der Holzfäller wird zur Hütte. Daher ist B kein Dauerjob, sondern „Einheit gegen Gebäude“, und die Holzhütte liefert danach Holz von selbst (12 je Runde, verbesserbar), unabhängig davon, wie viel Holz im Wald liegt.

Ablauf einer Einheit im Modus B:

1. **Standplatz suchen**: das nächste Waldfeld nach Weglänge von der nächsten eigenen Stadt aus (wie `EconomyModule._findSite`), mit `canBuildLumberCamp()`, ohne Gebäude, ohne feindliche Einheit, im erlaubten Gebiet (`BuildRules.zoneError`), nicht in einer Flut (`EventResponse.floodSite`).
2. **Belegen**: der Standplatz wird für diese Einheit reserviert (Menge „gewählte Plätze“ im Läufer, wie `mem.buildSites` bei den Computerspielern). Eine zweite Einheit nimmt den nächsten freien Platz. So wollen nicht alle auf dasselbe Feld.
3. **Gehen und bauen**: das ist die vorhandene Reise mit Bau (`AutoOrder.travel(dest, build: lumberCamp)`), die bei Ankunft baut oder wartet, bis man es bezahlen kann.
4. **Solange das Geld fehlt**: die Einheit erntet unterwegs oder am Standplatz, statt zu warten (Option „erst ernten, dann bauen“), sodass das Warten nicht kostet.
5. **Budget**: bei vielen neuen Einheiten gleichzeitig würden mehr Hütten geplant, als das Geld reicht. Der Läufer rechnet die geplanten Kosten mit (Summe der reservierten Hütten gegen den Vorrat nach Reserve), der Rest erntet.

<<<<<<< HEAD
**Obergrenze**: je Stadt höchstens N Hütten (Standard: so viele, wie es für die Stadt Platz im Umkreis gibt, einstellbar, z. B. 4, 6, 8, „alle“). Ist die Grenze erreicht, wechseln weitere Einheiten auf A (ernten) oder bleiben in Bereitschaft. Eine nützliche Mischung ist „bis N Hütten bauen, der Rest erntet“.
=======
**Keine Obergrenze** (entschieden): Es wird gebaut, solange es freie Plätze im Umkreis gibt und das Geld reicht. Wer nichts mehr bauen kann, erntet.
>>>>>>> origin/main

**Verteilung der Hütten**: gleichmäßig auf Städte (die Stadt mit den wenigsten zuerst, so wie die Computerspieler es tun), innerhalb der Stadt nächstes Feld zuerst, damit die Hütten nicht an der Grenze verstreut stehen.

## 4. Bedienung

- **Verwaltung → Handwerker**: je Typ drei Wahlfelder (Aus, Ernten, Bauen) und bei Bauen die Obergrenze je Stadt. Neues Blatt, im Muster von „Auto-Verbessern“.
- **Neue Partie**: Voreinstellung wählbar, Standard Aus.
- **Rundenbericht**, Teil „Erledigt“: „6 Holzfäller bauen Holzhütten (2 warten auf Holz)“, „4 Bauern ernten Nahrung“. Teil „Braucht dich“: „Kein Platz mehr für Holzhütten“, „Keine Felder in Reichweite“.
- **Karte**: die reservierten Standplätze als kleine Markierung (wie die Ziele der Späher), damit man sieht, wohin die Gruppe läuft.

## 5. Technik

- **Ort**: nur App (`services/auto_harvest`). Der Kern ändert sich nicht, es gibt keine neue Regel, Prüfsumme und Aufzeichnung bleiben gleich. Das Netz (`agents/neural`) bleibt unberührt.
- **Daten**: Einstellungen und Belegung im Läufer und in `AutoHarvestSave` (neues Feld, alte Speicherstände laden weiter).
- **Reihenfolge am Rundenbeginn**: neue Einheiten übernehmen → Belegung rechnen → Bau-Einheiten losschicken → Ernter planen. Alles über die gewöhnlichen Befehle (`MoveUnit`, `Harvest`, `BuildWithUnit`), also wie ein Klick.
- **Was die Auto-Verbessern-Reserve schon macht**: ein Viertel jedes Rohstoffs bleibt im Lager. Für den Bau-Modus dieselbe Reserve verwenden.

## 6. Tests

- Verteilung: 20 Bauern an einem Punkt, 10 Felder: mindestens 8 verschiedene Felder in Runde 2, nie mehr als ⌈Vorrat/Ertrag⌉ Einheiten je Feld, Nahrung in Runde 2 deutlich über den 90 des heutigen Verhaltens.
- Bau: 12 Holzfäller, 6 Waldfelder, Budget für 4 Hütten: genau 4 Hütten auf 4 verschiedenen Feldern, die anderen 8 ernten.
- Obergrenze, Handsperre, Wiederaufnahme nach Laden, Bergmann nur Stein.
- Determinismus: gleicher Zustand, gleiche Einstellungen, gleicher Plan (Gleichstände nach (y, x), dann ID).
- Mit Fog, Feinden in der Nähe und Flut-Ringen: Einheiten ziehen nicht in Gefahr.

## 7. Offen

1. Soll der Autopilot beim Neuen Spiel an oder aus sein? Vorschlag: aus, mit einem Hinweis im Start-Flow.
2. Standard-Obergrenze der Hütten je Stadt. Vorschlag: 6.
3. Soll Modus B auch Farmen und Minen bauen (Verbrauch der Einheit ist derselbe) oder zuerst nur Holzhütten?
4. Ob die Bauern am Anfang mehr Felder brauchen: die Karte erzeugt Nahrungsfelder mit 60 bis 120. Wenn viele Bauern das Gebiet leer ernten, folgt „Bauen statt Ernten“ (Farm) von selbst als Ausweg.
