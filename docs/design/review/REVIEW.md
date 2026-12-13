# Strategy Town im Spiegel von Civ, Siedler, SimCity und Age of Empires

Stand: main (a8beff32). Alle Entwürfe liegen als Bilder `s01.png` bis `s10b.png` in diesem Ordner, die Quelle ist `screens.html`.

## 0. Wie belastbar ist das?

- **Recherche:** zwei Agenten haben das Web durchsucht. Reddit lieferte praktisch nichts. Die Basis sind Steam-/Metacritic-Nutzerstimmen, Fachtests und Foren (CivFanatics, EA, AoE). Vieles sind Suchausschnitte, keine Umfragen. Ich nenne nur Muster, die in mehreren Spielen wiederkehren.
- **Nicht gefunden:** Siedler 3/4 (kaum Daten), Siedler-Handyableger, Competitive-Stimmen zu AoE2, Steam-Wertung zu Neue Allianzen.
- **Dein Spiel:** Flutter ist in dieser Umgebung nicht installiert, ich konnte die App also nicht starten und keine echten Screenshots machen. Ich habe das Spiel mit dem Terminal-Client (`tool/play.dart`, 260 Runden, Medium-Gegner, Nebel an) gespielt und den UI-Code gelesen. Urteile über das Aussehen der App stützen sich auf Code und dein Start-Flow-Design, nicht auf eigenes Ansehen.
- **Die zehn Bilder sind Entwürfe**, keine Screenshots einer fertigen Funktion. Zahlen darin sind Beispiele.

## 1. Die Liste: was Spieler und Kritiker loben und kritisieren

### Civilization V / VI / VII
Lob: Hex-Kampf ohne Stapeln (V). Mehrere Siegwege (V). Distrikte und Stadtplanung (VI). Kommandeure und Kampfanimationen (VII). Diplomatie, bei der man Gründe sieht (V, einzelne Stimmen).
Kritik:
- KI-Schwierigkeit läuft über Boni statt Verstand (V, VI, VII, Humankind).
- Mikromanagement: Arbeiter, Spione, Bürgerkarten (VI).
- Mittel- und Endspiel zäh, „Routinearbeit“ (VI, VII).
- Siegweg wird früh gewählt und dann abgespult (V).
- UI sagt nicht, woher Erträge kommen (VII, Steam „Mostly Negative“ zum Start).
- Diplomatie schwer lesbar oder erratisch (V, VI, VII).
- Tech-Baum und Abhängigkeiten unübersichtlich (VII).
- Zeitalter-Übergänge brechen das Tempo (VII).

### Civ Revolution 1/2, Polytopia, Rise of Kingdoms, Humankind
Lob: Zugänglichkeit und kurze Spiele (CivRev, Polytopia). Faire Monetarisierung, Einmalkauf, keine Werbung (Polytopia). Kulturwechsel gegen Mittelspiel-Längen (Humankind).
Kritik: zu vereinfacht und KI zu leicht (CivRev, Polytopia). Pay-to-win, Beschleuniger, Verbindungsfehler (Rise of Kingdoms). KI-Boni „ruinös für die Immersion“, Diplomatie halbgar, zu wenig Erklärung bei Zorn und Forderungen (Humankind). Karten-Balance und wenig Wiederspielwert (Polytopia).

### Siedler (7, 2 Anniversary, Neue Allianzen), Anno 1800
Lob: Wirtschaft ist der Hauptreiz, tiefe Warenketten (Siedler 7, Anno). Wuselfaktor (Neue Allianzen). Saubere UI (Anno, Teilmeinung).
Kritik: Wirtschaft „unverzeihlich“, ein Fehler kippt alles (Siedler 7, Anno). Reboot kürzt Ketten auf ein Minimum, „kein Druck“ (Neue Allianzen). KI schwach (Siedler 7, 2). Steile Lernkurve, schwaches Tutorial (Siedler 7, Anno). Wichtige Infos schlecht sichtbar (Anno). KI schummelt (Anno).

### SimCity 2013 / 4 / BuildIt
Lob: Sims beim Leben zusehen, Tiefe als Tabelle (SC4), Mods und Community (SC4).
Kritik: Always-online und Serverprobleme (2013). Kleine „Fischglas“-Städte (2013). Verkehr als Dauerthema (alle). Wartezeiten, Gacha-Kisten, „Shrinkflation“, Zwangs-Updates (BuildIt).

### Age of Empires II / IV / Mobile
Lob: viel Inhalt zum kleinen Preis, starke Extrem-KI (II). Kampagne und Zivilisationsdesign (IV). Gute Wirtschaft-Krieg-Balance (IV).
Kritik: KI „dumm und sehr gut“ ohne Mittelfeld (II). KI vorhersehbar, Singleplayer vernachlässigt (IV). KI ignoriert Diplomatie (II). Pop-Cap 200 (IV). Mobile: Idle-Stadtbau, Gacha, Zeit- und Geldschranken, PvP „Klick und Stufenvorteil“.

## 2. Meine Beobachtungen zu Strategy Town

Gespielt: Seed 3, Medium-Gegner, Nebel an, Assist-Modus (Wirtschaft hilft die Medium-Logik, ich entscheide die Strategie).

| Beobachtung | Zahlen aus dem Spiel |
|---|---|
| Die Wirtschaft schießt davon | Runde 41: 3.030 Nahrung. Runde 101: 321.881. Runde 201: 153 Mio. Runde 261: am Deckel 999.999.999 (Commit cf437d54) |
| Spätes Geld hat keine Verwendung außer Türmen | STATUS.md: „towers are the only place a late surplus does anything“ |
| Armeen wachsen nicht mit der Wirtschaft | Ausbildung 10 Einheiten pro Runde, Armee bei R101: 26 Bogenschützen, 43 Soldaten, 15 Musketiere, bei R261 nahezu gleich |
| Es gibt nur einen Sieg: alle Gegner ausschalten | `GameOverText`: „All opponents are eliminated“ |
| Viele Spiele werden nie entschieden | Auswertung in STATUS.md (Turniere Medium gegen Medium): zeitweise Fernstart-Spiele 24/24 ohne Sieger nach 1000 Runden, etwa 90 % der offenen Spiele enden als Dauerkrieg zweier Medium-KIs. Seither besser (erste Fernsiege), aber viele Spiele bleiben offen |
| Kein Spielstress im Frieden | Mit Frieden war bis R200 nichts Gegnerisches in Sicht, ich habe in 260 Runden fast nur auf „Runde beenden“ gedrückt |
| Nebel ist neu und im Aufbau | Commits „Fog of war: …“ zeigen Suche entlang des Startkreises und Wachposten, ein Erkunden-Spielmodus für Menschen scheint erst teilweise da zu sein |
| Gute Grundlagen sind schon da | Rundenbericht (Unter Angriff / Braucht dich / Erledigt), Heer-Übersicht mit Erinnerungen, Kampf-Chancen (`CombatOdds`), Turm-Feuerkraft, Diplomatie-Prognose („Pakt: wahrscheinlich ja, weil …“), Statistik mit 6 Tabs, Start-Flow mit ehrlicher Bonus-Anzeige, Auto-Ernte, Auto-Reise, 3D-Karte, Wall-Plan |

Was Civ-/Siedler-Spieler hier wohl sagen würden:

- **Loben:** ehrliche Bonus-Anzeige bei den Schwierigkeiten (genau das, was in Civ V bis VII fehlt), Rundenbericht, Auto-Ernte gegen Mikromanagement, Vorhersage in der Diplomatie, keine Monetarisierung, Spiel läuft offline.
- **Kritisieren:** „nach Runde 100 passiert nichts mehr“, „Geld ohne Zweck“, „ich weiß nicht, wie ich gewinne“, „Gegner wirkt wie ein Zahlenhaufen, keine Persönlichkeit zu spüren“, „Siege ziehen sich ewig“, „Einstieg: wo fange ich an?“.

## 3. Die Top 30 Themen

Spalten: Stärke der Evidenz (●●● mehrere Spiele und Quellen), Zustand bei dir (✔ gut, ◐ teilweise, ✖ fehlt, ? nicht geprüft), Aufwand (S klein, M mittel, L groß), Bild.

| # | Thema | Evidenz | Strategy Town | Vorschlag | Aufw. | Bild |
|---|---|---|---|---|---|---|
| 1 | KI-Stufen über Boni statt Verstand | ●●● Civ V–VII, Humankind, Anno | ◐ Medium hat Bonus, ehrlich angezeigt | Ehrlichkeit beibehalten, Bonus je Stufe erklären, „Adaptive AI“ ohne Bonus als Premium-Stufe herausstellen | S | – |
| 2 | Endspiel zäh | ●●● Civ VI, VII | ✖ Wirtschaft am Deckel, Armee stagniert | Epochen mit Zielen, Spielende per Siegpunkten, siehe 3, 4, 9 | M | s03 |
| 3 | Nur ein Siegweg | ●●● Civ V (Lob für Vielfalt), Humankind | ✖ nur Eroberung | Siegwege: Eroberung %, Wunderbau, Wohlstand, Bündnis | M | s03 |
| 4 | Spiele ohne Ende | ●● Civ VI/VII, AoE | ✖ 1000 Runden ohne Sieger | Spiellänge beim Start (150/300/600/endlos), Siegpunkte am Limit | S | s03 |
| 5 | Überschuss ohne Verwendung | ●● Anno-Fragilität als Gegenstück, Civ „Beschäftigung“ | ✖ 1e8 Rohstoffe | Stadtprojekte und Weltwunder (Rohstoffe → Boni), Unterhalt wächst mit Größe | M | s02 |
| 6 | Wirtschaft fragil oder zu flach | ●●● Siedler 7 vs. Neue Allianzen | ◐ 4 Rohstoffe, Märkte | Mittelweg: kurze Ketten (Brot braucht Farm+Mühle), Schwund nur sanft, nie „kein Zurück“ | L | s02 |
| 7 | Erträge nicht nachvollziehbar | ●●● Civ VII, Anno | ◐ Statistik-Tab Wirtschaft | Netto/Runde in der Kopfzeile und Quellentabelle je Stadt | S | s01, s02 |
| 8 | Bürgerzufriedenheit und Druck | ●● SimCity, Siedler, Neue Allianzen („kein Druck“) | ✖ nicht im Kern (keine Treffer) | Zufriedenheit pro Stadt mit Ursachen (Überfüllung, Krieg, Märkte) | L | s01, s02 |
| 9 | Zufallsereignisse | ●● SimCity, Anno, Civ | ✖ | Wenige, entscheidbare Ereignisse (Dürre, Plünderer) mit Wahl und Kosten | M | s09 |
| 10 | Mikromanagement | ●●● Civ VI | ✔ Auto-Ernte, Auto-Reise, Wall-Plan | Produktionswarteschlange pro Stadt, Verwalter „Auto“ | M | s02 |
| 11 | Was braucht mich jetzt? | ●●● Civ VI, Anno | ◐ Rundenbericht zeigt, was passiert ist | „Berater“-Liste mit sofortiger Sprungfunktion und Zähler am Rundenknopf | S | s01, s10a |
| 12 | Einstieg und Tutorial | ●●● Siedler, Anno, AoE Mobile | ◐ nur Textseite „How to play“ | Ziele der ersten 10 Minuten, Hinweis mit „Zeig mir“, abschaltbar | M | s04 |
| 13 | Informationsflut | ●● Civ VI, VII | ? UI sehr umfangreich (1.200+ Zeilen pro Panel) | Dichte pro Bildschirm prüfen, Standard schlank, Details auf Tipp | M | s01 |
| 14 | KI wirkt vorhersehbar | ●● AoE IV, Civ | ✔ Spielstile (Warlord, Bastion …) angelegt | Spielstil in der Diplomatie sichtbar machen, Persönlichkeit durch Sprüche und Verhalten | S | s07 |
| 15 | Diplomatie unlesbar/ erratisch | ●●● Civ V–VII, Humankind | ◐ Prognose vorhanden | „Warum denkt sie das“-Tabelle mit Pluspunkten/Minuspunkten, Angebote zusammenstellen | M | s07 |
| 16 | KI ignoriert Diplomatie | ●● AoE II, Civ VII (Kriege → Allianzen) | ✔ Pakte, Allianzen | Verlauf-Liste (wer hat wann was gebrochen) | S | s07 |
| 17 | Kampfvorhersage | ●● Civ V (Lob), Civ VII | ◐ `CombatOdds` für einen Angriff | Ausbau: ganze Gruppe, Turmschaden, Risikoeinstufung | S | s05 |
| 18 | Heer wächst nicht mit der Wirtschaft | ●● Civ VII (Kommandeure „Pflicht“), STATUS | ✖ feste Einheitenwerte | Wiederholbare Militärforschung, Veteranenränge | M | s06 |
| 19 | Zeitvorsprung entscheidet Kriege | ●● Civ VI | ? | Gegenmittel: Verteidigungsbonus, Veteranen, Türme (vorhanden), Forschung nicht allein entscheidend | M | s06 |
| 20 | Tech-Baum unübersichtlich | ●● Civ VII | ◐ 59 Technologien, 825 Zeilen Baum-Widget | Nach Ästen gruppieren, Voraussetzungen anzeigen, Vorschlag „empfohlen“ | S | s06 |
| 21 | Erkunden und Nebel | ●● Civ, AoE | ◐ im Aufbau | Auto-Erkunden, „zuletzt gesehen“, Funde (Ruinen) | M | s08 |
| 22 | Mobil: Bedienung | ●●● Civ Rev, Rise of Kingdoms | ✔ Bottom-Sheets im Start-Flow | Eine-Hand-Layout, Rundenknopf unten, Hinweise als Karte | M | s10a, s10b |
| 23 | Mobil: Monetarisierung | ●●● SimCity BuildIt, AoE Mobile, RoK | ✔ keine | Als Versprechen im Store-Text: keine Timer, keine Kisten, Einmalkauf | S | s10b |
| 24 | Online-Zwang | ●● SimCity 2013 | ✔ offline | Beibehalten und werben | – | – |
| 25 | Kein echter Mittelweg bei KI-Stärke | ●● AoE II „dumm und sehr gut“ | ✔ Stufenleiter vorhanden (Very easy bis Adaptive AI) | Stufenleiter per Turnier prüfen (vorgesehen), Mittelstufe mit Fehlern „menschlich“ | S | – |
| 26 | KI-Städte zu nah, Karten-Fairness | ● Civ VII | ? | Startabstand ist Option (near/medium/far), Fair-Start-Prüfung vorhanden? klären | S | – |
| 27 | Wiederspielwert | ●● Polytopia, Civ Rev | ◐ Spielstile, Karten | Szenarien („Überleben“, „Wettlauf“) und Täglich-Seed | M | s03 |
| 28 | Pacing der Epochen | ●● Civ VII | ✖ keine Epochen | Epochen als Etappenziele (siehe docs/tech-tree-proposal.md, Era I–III) | M | s03, s06 |
| 29 | Zugänglichkeit/ Farbenblindheit/ Textgröße | ● Civ VII-UI-Debatte | ✔ teils (Textskalierung in Statistik) | Prüfen: Kontraste, Symbole zusätzlich zur Farbe | S | – |
| 30 | Erfolgserlebnis am Ende | ● Siedler/Civ „gewonnen, und dann?“ | ✔ Sieges-/Niederlagenbildschirm | Zusammenfassung der Partie (Zeitleiste, Höhepunkte) | S | s03 |

## 4. Vorschläge, nach Wirkung sortiert (Empfehlung)

1. **Siegwege und Spiellänge (3, 4, 2, 27, 30):** größte Wirkung, weil sie das größte Problem lösen (Spiele ohne Ende) und der Kern schon eine Siegbedingung abfragt. Neu: mehrere Bedingungen und Siegpunkte am Rundenlimit.
2. **Rohstoffe haben einen Zweck (5, 6, 7):** Stadtprojekte und Wunder als Senke, Netto-Einkommen sichtbar. Löst „1e8 Rohstoffe“.
3. **Berater und Ziele der ersten 10 Minuten (11, 12):** klein und sofort spürbar, sichtbar für Neulinge und Mobilspieler.
4. **Wiederholbare Militärforschung und Veteranen (18, 19):** steht schon als Idee in STATUS.md, löst „Armee wächst nicht“. Trainings- und Balance-Folgen beachten (Netz trainiert gegen Medium).
5. **Diplomatie lesbar machen (15, 16):** die Prognose existiert, es fehlen die Gründe als Tabelle und der Verlauf.
6. **Zufriedenheit und Ereignisse (8, 9):** größte Systemänderung, bringt „Druck“ gegen das Zurücklehnen. Danach erst, weil es Balance verschiebt.
7. **Nebel als Erkundungsmodus (21):** Basis ist da, fehlen Auto-Erkunden und „zuletzt gesehen“.

## 5. Die zehn Entwürfe

| Bild | Zeigt | Verbessert Themen |
|---|---|---|
| `s01.png` | Hauptbildschirm: Berater-Liste, Netto-Einkommen, Zufriedenheit, Hinweiszähler am Rundenknopf | 7, 8, 11, 13 |
| `s02.png` | Stadtansicht: Warteschlange, Zufriedenheit mit Ursachen, Ertragstabelle, Stadtprojekt | 5, 6, 7, 8, 10 |
| `s03.png` | Siegwege, Spiellänge, Rangliste mit Siegpunkten | 2, 3, 4, 27, 28 |
| `s04.png` | Erste 10 Minuten: Ziel-Liste, Tipp mit „Zeig mir“ | 12 |
| `s05.png` | Kampfvorschau für eine Gruppe (Ausbau von `CombatOdds`) | 17 |
| `s06.png` | Militärforschung mit wiederholbaren Stufen und Veteranen | 18, 19, 20 |
| `s07.png` | Diplomatie mit Begründung, Angebotsbau, Verlauf | 14, 15, 16 |
| `s08.png` | Nebel-Modus: Spähtrupp, Auto-Erkunden, „zuletzt gesehen“ | 21 |
| `s09.png` | Ereignis mit drei Antworten | 9 |
| `s10a.png`, `s10b.png` | Handy: Karte mit Hinweisen und Rundenknopf, Stadt als Bottom-Sheet | 22, 23 |

### Wie ich es einbauen würde

- **Kern (`packages/game_core`):** neue Regeln in kleinen Dateien neben `rules/` (Siegbedingungen, Zufriedenheit, Ereignisse, Stadtprojekte). Jede Regel hinter einer Spieloption, Standard aus, damit Training und Turniere unverändert bleiben (so wie bei den KI-Schaltern).
- **Spieloptionen:** im Neues-Spiel-Bildschirm (`screens/start/new_game_screen.dart`) Spiellänge und Siegwege. Gespeichert im bestehenden `GameSetup`, alte Spielstände laden weiter.
- **UI (`flutter_app/lib/ui3d/hud/`):** Berater als Erweiterung von `round_report.dart` (die Daten sind dort schon), Netto-Einkommen in `game_hud_3d.dart`, Siegwege als neuer Tab in `stats_3d.dart`, Diplomatie-Gründe in `diplomacy_3d.dart` aus `diplomacy_forecast.dart`.
- **KI:** die Regel-KI braucht für neue Siegwege je eine Zielfunktion (z. B. Wunder bauen). Das Netz müsste für neue Optionen neu trainiert werden, bis dahin laufen die Optionen für das Netz auf „aus“.

## 6. Was ich nicht weiß

- Wie die echte App heute aussieht (kein Flutter hier), ob Bedienelemente auf dem Handy bequem sind.
- Ob Zufriedenheit oder Ereignisse zu deinem Spielgefühl passen: sie nehmen den „ruhigen Aufbau“ und bringen Druck. Das ist eine Geschmacksfrage, kein Fehler.
- Wie stark einzelne Meinungen Mehrheiten sind: Foren und Suchausschnitte, keine Umfragen.
