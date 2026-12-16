# Verwalter: das Spiel spielt sich auf Wunsch fast von selbst

Konzept, kein Code. Ziel: Mikromanagement (Analyse-Thema 10) für Spielerinnen und Spieler so weit abnehmen, dass man bis hin zu „nur noch Strategie“ oder „nur noch zuschauen“ spielen kann. Alles ist **freiwillig und pro Bereich einstellbar**. Es ändert keine Spielregel, nur wer die Befehle gibt.

Stand der Untersuchung: `main` vom 16.12. Grundlage ist der Code, nicht ein neues Spiel. Zahlen zur Entlastung sind Schätzungen, gemessen ist nichts.

## 1. Was man heute jede Runde von Hand tut

Aus `commands.dart` (27 Befehle) und den Bildschirmen. Spalte „Heute“ sagt, was schon abgenommen wird.

| Aufgabe | Befehle | Heute |
|---|---|---|
| Rohstoffe ernten | `Harvest`, `MoveUnit` | **Auto-Ernte** je Einheit (app-only) |
| Erkunden | `MoveUnit` | **Auto-Erkunden** (3 Modi) |
| Weite Wege, Märsche | `MoveUnit` | **Auto-Reise**, Marsch-Gruppen, „Reise und baue“ |
| Farmen, Minen, Holzlager verbessern | `UpgradeBuilding` | **Auto-Verbessern** (Amortisation, Obergrenze je Runde) |
| Mauern reparieren | `RepairWall` | `SetAutoRepair`, Wall-Plan |
| Einheiten ausbilden | `TrainUnit` | **von Hand**, jede Runde, jedes Gebäude |
| Gebäude bauen, Bauplatz suchen | `BuildWithUnit`, `BuildAt` | von Hand (Baumeister läuft und baut einzeln) |
| Städte gründen | `FoundCity` | von Hand (Gründungsring und „zum nächsten Platz“ helfen) |
| Forschung wählen | `StartResearch` | von Hand, empfohlene Technologie ist markiert |
| Meisterschaft kaufen, Zeitalter-Geschenk wählen | `BuyMastery`, `ChooseEraGift` | von Hand |
| Rohstoffe tauschen | `Exchange` | von Hand |
| Heer bewegen, angreifen | `MoveUnit`, `Attack` | von Hand, Einheit für Einheit (Marsch hilft nur beim Gehen) |
| Heilen, Rückzug | `MoveUnit` | von Hand |
| Türme, Mauerringe, Kasernen | `BuildWithUnit` | von Hand |
| Gefahren (Flut, Meteoriten) | `MoveUnit`, Bau | von Hand |
| Diplomatie, Angebote, Ereignis-Wahl | `Propose`, `Respond`, `ChooseEventOption` | von Hand, mit Prognose |

Drei Beobachtungen:

1. **Die Abnahme ist bisher je Einheit oder je Gebäude.** Das sind Daueraufträge („dieser Bauer erntet Holz“). Es fehlt die Ebene darüber: Ziele je Stadt, je Bereich, je Partie.
2. **Es gibt keinen Weg „mach, bis etwas passiert“.** Eine Runde ohne Aufgabe kostet trotzdem einen Klick und einen Blick auf alles.
3. **Das Wichtigste liegt schon im Kern.** Die Computerspieler erledigen genau diese Liste jede Runde mit kleinen Modulen (`EconomyModule`, `TrainingModule`, `ResearchModule`, `ExpansionModule`, `UpgradeModule`, `FrontBuilder`, `DefenceModule`, `HazardModule`, `TradeModule` u. a.). Der Terminal-Client `tool/play.dart --assist` übergibt die Wirtschaft schon heute einem Modul-Satz, und der Mensch führt nur noch Strategie und Heer. Das Vorbild ist also erprobt.

## 2. Leitidee

Drei Ebenen, die man je Bereich frei mischt:

1. **Handbetrieb** wie heute.
2. **Berater**: der Verwalter plant, zeigt den Plan („Das würde ich jetzt tun“) und führt ihn mit einem Tipp aus oder lässt Einzelnes weg.
3. **Automatik**: der Verwalter führt aus und meldet im Rundenbericht, was er getan hat und warum. Er hält an, wenn er dich braucht.

Dazu kommen **Ziele statt Befehle**. Man sagt nicht „bilde heute einen Speerträger aus“, sondern „halte 8 Speerträger in dieser Stadt“, „erreiche das Gunpowder-Zeitalter“, „6 Städte bis Runde 120“.

Und ein **Spielstil als Auftrag** (Warlord, Bastion, Pioneer, Admiral, Raider, Strategist, die es als Doktrinen schon gibt): ein Tipp stellt alle Verwalter auf einen Stil ein; jede Einzelregel bleibt änderbar.

## 3. Die Verwalter

Jeder Verwalter hat einen **Rang** (Hand, Berater, Automatik), eine **Reserve** (Anteil jedes Rohstoffs, der nie ausgegeben wird, Vorbild: 25 % der Auto-Verbesserung) und eine **Liste von Regeln**.

### 3.1 Produktion (die „Warteschlange pro Stadt“)

Das ist die Antwort auf die ursprüngliche Frage, aber größer gedacht. Pro Stadt und Gebäude (Kaserne, Stall, Werft, Flughafen, Universität, Baumeister-Werkstatt) gibt es einen **Plan** aus drei Arten von Zeilen:

- **Warteschlange**: „3× Bogenschütze, dann 2× Katapult“. Wird der Reihe nach abgearbeitet.
- **Bestandsziel**: „halte 8 Speerträger in der Stadt“. Verluste werden ersetzt. Das ist die wichtigste Zeile für wenig Klicks.
- **Wiederholung**: „jede Runde einen Siedler, bis 6 Städte“.

Pro Zeile: **wann** (sofort / wenn bezahlbar / wenn Reserve bleibt / in Kriegszeiten), **was bei Mangel** (warten, überspringen, Ersatz) und **Priorität**. Bei Bestandszielen zählen auch Einheiten, die gerade unterwegs sind, mit.

Wer nichts einstellen will, wählt **„Auto-Zusammenstellung“**: der Verwalter nimmt den Bedarfs-Zettel des `TrainingModule` (Verhältnis Nahkampf, Fernkampf, Belagerung, Baumeister, Siedler; Truppenstärke nach Bedrohung).

Kern: keine neue Spielregel. Der Plan ist Daten der App. Das Ausführen sind ordinäre `TrainUnit`-Befehle zu Rundenbeginn (Reihenfolge fest, deterministisch, wie der `AutoUpgradeRunner`).

### 3.2 Bau und Städte

- **Baumeister-Verwalter**: freie Baumeister und Bergleute suchen sich selbst Aufträge nach Zielen („je Stadt 4 Farmen, 2 Minen, Holz“, „Unterkünfte bei Überfüllung“, „Hafen an der Küste“). Das ist `EconomyModule` + `FrontBuilder`, also schon geschrieben.
- **Wehr-Verwalter**: Türme an gefährdeten Stadträndern, zwei Mauerringe mit Türmen dazwischen (die „Schildkröte“), Reparatur. Stufen: nichts / bei Bedrohung / immer. Nimmt `DefenceModule`, `SetAutoRepair` und die Turmzahlen aus den Messungen.
- **Siedler-Verwalter**: wenn ein Siedler fertig ist, sucht er den besten Platz nach Stadtabstand, Küste, Fluss und Entfernung zu Rivalen und gründet. Das wichtigste Ziel ist „N Städte“. **Immer nachfragen** bei Gründung über Wasser oder weit weg (große Ausgabe, schwer rückgängig).
- **Hauptstadt wechseln, abreißen** bleiben immer von Hand.

### 3.3 Forschung und Entwicklung

- **Forschungspfad**: man wählt ein Ziel („Zeitalter III“, „Funk“, „Belagerung“), der Verwalter füllt jede Universität mit der nächsten sinnvollen Technologie (Voraussetzungen, Zeit, Aufhol-Rabatt). Er baut bei Bedarf Universitäten und Bibliotheken (`ResearchModule` kann das).
- **Meisterschaft und Zeitalter-Geschenk**: eine Zeile je Linie („Verteidigung zuerst“, „ausgewogen“). Beim Geschenk fragt er nach, wenn es keine klare Wahl gibt.
- **Verbessern**: Auto-Verbessern wächst von Farm, Mine, Holz auf alle Gebäude mit Amortisationsanzeige, dazu Türme und Kasernen im Krieg. Die Einstellungen sind schon da (Amortisation, Obergrenze je Runde).

### 3.4 Wirtschaft und Überschuss

- **Markt**: „verkaufe über 5000, kaufe unter 500“, je Rohstoff. Löst Mangel und verhindert, dass ein Rohstoff am Deckel klebt.
- **Überschuss-Regel**: die Reihenfolge, wohin Reichtum fließt (Verbessern, Türme, Forschung, Heer). Das beantwortet „Geld ohne Zweck“, ohne dass es dafür neue Spielregeln braucht.
- **Auto-Ernte** wird zur Stadt-Regel: „alle freien Bauern ernten, was knapp ist“ (heute je Einheit).

### 3.5 Heer

Die größte Hebelwirkung. Statt Einheit für Einheit:

- **Verbände** (Gruppe aus Einheiten, wie die Marsch-Gruppen) mit einem **Auftrag**: Besatzung (Stadt halten), Front (an einen Ort stellen und verteidigen), Streife, Angriff auf Ziel (Stadt/Turm, mit Belagerung), Rückzug.
- **Einsatzregeln** pro Verband: nur angreifen, wenn die Kampfvorschau (`CombatOdds`, `buildingAttackPreview`) über X % liegt; zurückziehen und heilen unter 35 % Leben; Türme nur mit Belagerung; nicht über die Grenze eines Verbündeten.
- Der Verwalter nimmt `MilitaryModule`, `Tactics`, `SiegeModule` und `FleetModule`/`AirModule`. Das ist in den Simulationen am besten getestet und bereits gemessen.
- **Verbände bilden sich selbst**: neue Einheiten aus dem Plan gehen in den Verband ihrer Stadt (Bestandsziel).

Was der Mensch behält: wohin gezogen wird, und wann ein Krieg beginnt.

### 3.6 Diplomatie und Ereignisse (nur als Regeln, nie stumm)

- **Antwort-Regeln**: „Frieden immer annehmen“, „Handel annehmen, wenn Meinung ≥ 20 und der Gegenwert stimmt“, „Tributforderungen ablehnen“, „Bündnisse nur nach Rückfrage“. Die Prognose und der Wert eines Angebots sind schon berechnet (`diplomacy_forecast`, `DealWeights`).
- **Ereignis-Standards**: Dürre: Nahrung kaufen, wenn Markt da ist. Flut: Einheiten wegführen, Damm bauen, wenn die Forschung da ist. Meteoriten: Einheiten aus den Ringen. Das macht `HazardModule` und `EventResponse` für die Computerspieler schon.
- **Kriegserklärung, Bündnisbruch, Hauptstadt abgeben** sind nie Teil der Automatik.

## 4. Die Bedienung

Die Automatik ist wertlos, wenn man ihr nicht traut. Deshalb vier feste Bausteine:

1. **Plan vor der Runde („Heute geplant“).** Da der Spielzustand unveränderlich ist (`AgentSession` arbeitet auf einer Kopie), kostet ein Probelauf nichts: die Verwalter spielen die Runde auf der Kopie durch, die App zeigt den Unterschied (Kasse, neue Einheiten, Bauten, Märsche, Forschung). Im Berater-Rang tippt man „Ausführen“, im Automatik-Rang läuft es ohne Rückfrage, und man sieht es hinterher im Bericht.
2. **Rundenbericht mit Begründung.** Im Teil „Erledigt“ steht jede Verwalter-Aktion mit einem Satz Grund und „Zeig mir“. Nichts passiert unsichtbar. Der Bericht ist schon als Seite da (`round_report.dart`: Unter Angriff / Braucht dich / Erledigt).
3. **„Weiter, bis etwas passiert“.** Der Rundenknopf bekommt „Auto-Runde“ und „Weiter bis …“ (nächste Aufgabe, Rival in Sicht, Stadt angegriffen, Forschung fertig, Ereignis, Geld unter Reserve, N Runden). Anhalten tut die Liste „Braucht dich“. Wer will, schaut Partien so fast ohne Eingriff zu.
4. **Sperre und Notbremse.** Fasst man eine Einheit oder ein Gebäude von Hand an, gilt für sie die Handsperre für diese Runde, der Verwalter lässt sie in Ruhe. „Alles anhalten“ ist ein Knopf. Wird eine Stadt angegriffen, pausiert die Wirtschaftsautomatik nur dort und der Wehr-Verwalter schaltet hoch, die Spielerin wird gerufen.

Bildschirme:
- **Verwaltung** (Menü): Tabelle der sieben Verwalter mit Rang-Schalter, Reserve und Stil. Das ersetzt das heutige Blatt „Auto-Verbessern“ als Unterseite.
- **Stadt-Blatt**: der Produktionsplan der Stadt (Warteschlange, Bestandsziele) und Sperren.
- **Heer-Blatt**: Verbände, Aufträge, Einsatzregeln.
- **Start-Flow**: bei „Neues Spiel“ eine Frage „Wie viel willst du selbst machen?“ mit drei Antworten (Alles selbst / Strategie selbst, Wirtschaft automatisch / Nur zuschauen und eingreifen) als Voreinstellung. Das passt zum Start-Flow-Design (ehrliche Anzeige, Bottom-Sheets).

## 5. Technik

**Ort der Logik.** Neues Verzeichnis `packages/game_core/lib/src/assist/` (nicht in `agents/neural`, das Netz bleibt unberührt). Eine reine Funktion `Steward.plan(state, player, settings, memory) -> List<GameCommand>`. Sie führt die Module auf einer `AgentSession`-Kopie aus und liefert die **Befehle**, nicht den Zustand. Die App gibt sie über denselben `dispatch` wie die Knöpfe. So sehen Regeln, Kosten, Aufzeichnung und Wiederholung genau das, was ein Klick gäbe (das ist der Grundsatz der heutigen Läufer, und `determinism_check` bleibt gültig).

**Wiederverwendung statt Neuschreiben.** Die Verwalter sind **Fassaden** über die Module der Computerspieler, mit einem **Profil** (`AssistProfile`), das nur die Stellschrauben setzt (Reserve, Doktrin, erlaubte Aktionen). Vorteil: schnell, getestet, im Training und in Turnieren gemessen. Nachteil: die KI-Arbeit ändert die Module weiter, das Verhalten der Verwalter driftet mit. Gegenmittel: ein Vertragstest je Verwalter („auf Karte X, Seed Y tut der Verwalter dasselbe“) und eine kleine Schicht mit eigenem Namen zwischen KI und Verwalter. Das ist mit der KI-Session abzustimmen.

**Wahrnehmung.** `AgentSession` kennt den Nebel (`PerceptionTracker`). Die Verwalter sehen nur, was der Spieler sieht: keine Mogelei.

**Daten.** Pläne, Verbände, Regeln und Ränge leben **in der App** (wie `AutoHarvestSave`), nicht im Spielzustand. Dann ändern sich Prüfsumme, Aufzeichnung und alte Spielstände nicht. Mit `GameRecorder` bleiben Partien wiederholbar, weil es nur gewöhnliche Befehle sind. Nachteil: ein Spielstand, in einem anderen Gerät geöffnet, kennt die Pläne nicht. Das lässt sich später lösen (Plan in der Speicherdatei neben dem Spielstand).

**Läufer.** Ein `StewardRunner` im Muster von `AutoUpgradeRunner` und `AutoHarvestRunner` (Rundenbeginn, `_done`-Menge je (Runde, Spieler), eine Meldung je Runde, Obergrenze Einheiten je Runde). Die beiden bestehenden Läufer wandern schrittweise unter den Verwalter, ohne dass die Spielerin etwas merkt (gleiche Schalter, gleiche Standardwerte).

**Reihenfolge innerhalb einer Runde** (fest und getestet): Gefahren → Forschung → Wehr → Produktion → Expansion → Wirtschaft → Verbessern → Heer. Das ist die Reihenfolge, die die Computerspieler schon einhalten.

**Leistung.** Wie bisher: begrenzte Einheiten je Runde, Zwischenspeicher für Wege, der Probelauf nur beim Öffnen des Plans.

## 6. Messung (später, nicht jetzt)

- **Klicks je Runde**: von Hand vs. mit Verwalter. Dazu zählen die Befehle, die ein Mensch gegeben hätte. Ziel: im Automatik-Rang unter 1 Eingriff je 5 Runden.
- **Qualität**: Verwalter-Wirtschaft gegen Medium-Wirtschaft im Turnier (`--assist-level`), gleiche Seeds. Zeigt, ob ein Verwalter schlechter spielt als ein Mensch oder als die KI.
- **Vertrauen**: wie oft hebt man eine Verwalter-Aktion auf (Handsperre). Hohe Quote = Verwalter trifft nicht, was man will.

Nach der Regel „große Messreihen später“ wird nur ein kurzer Test gemacht, bis die KI-Session ihre Reihen beendet hat.

## 7. Reihenfolge der Pakete

| Paket | Inhalt | Wirkung | Aufwand |
|---|---|---|---|
| 1 | Produktionsplan je Stadt (Warteschlange, Bestandsziel, Auto-Zusammenstellung) + Forschungspfad + Markt-Regeln | größte Entlastung je Aufwand, rein App | M |
| 2 | Baumeister- und Siedler-Verwalter, Auto-Verbessern auf alle Gebäude, Überschuss-Regel | Wirtschaft läuft allein | M |
| 3 | Verbände, Aufträge und Einsatzregeln, Wehr-Verwalter | das Heer wird bedienbar | L |
| 4 | „Heute geplant“, Rundenbericht mit Begründungen, „Weiter, bis etwas passiert“, Notbremse | macht es vertrauenswürdig und schnell | M |
| 5 | Diplomatie- und Ereignis-Regeln, Stil-Voreinstellungen, Frage im Start-Flow | Fernbedienung der Partie | M |

Paket 4 steht in der Liste hinten, muss aber **spätestens mit Paket 2** da sein, sonst vertraut niemand der Automatik.

## 8. Risiken und offene Fragen

- **Spielspaß:** Ein Spiel, das sich selbst spielt, kann flach werden. Gegenmittel: Verwalter sind aus, bis man sie einschaltet; der Start-Flow fragt; Strategie (Krieg, Diplomatie, Zeitalter-Wahl) bleibt beim Menschen.
- **Drift mit der KI:** s. Abschnitt 5. Eine Absprache mit der KI-Session braucht es vor Paket 1.
- **Unterschätzte Einheiten:** Der Verwalter spielt so stark wie die Module, die er nutzt (Medium-Niveau mit Anpassung). Wer ihm das Heer gibt, spielt dann auf diesem Niveau. Gut sichtbar machen, damit es keine Überraschung gibt.
- **Anhalte-Regeln:** zu viele Unterbrechungen machen „Weiter“ wertlos, zu wenige verpassen Bedrohungen. Die ersten Werte sind Schätzungen.
- **Spielstände zwischen Geräten:** Pläne leben in der App (s. Technik).
- **Offen für dich:**
  1. Reicht dir „Berater“ und „Automatik“ je Bereich, oder willst du zusätzlich einen Gesamtschalter „Autopilot“ in einem Tipp?
  2. Soll die Automatik beim Heer auch **Angriffe** auslösen dürfen (Einsatzregeln), oder nur verteidigen?
  3. Soll der Plan im Spielstand liegen (Geräte-Wechsel) oder in der App?
