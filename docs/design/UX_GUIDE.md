# UX- und Design-Leitfaden für Rivalburg

Stand: 26.12.2026. Rundenbasiertes Strategiespiel fürs Handy, hochkant und quer, Deutsch und Englisch.

Diese Datei sagt, **wie gebaut wird**. Die einzelnen Freigaben mit Datum stehen weiter im Claude Doc
„StrategyTown UX-Leitfaden“ (Entscheidungsprotokoll). Marktvergleich und Plan: Claude Doc „Rivalburg:
Tiefenanalyse Handy und PC“. Vor jeder Änderung an einem Screen gilt die Freigabe aus `CLAUDE.md`.

Zahlen und Vorgaben ohne Quelle sind unsere eigene Festlegung.

## 1. Leitgedanken

1. **Die Karte ist das Spiel.** Bedienung nimmt ihr so wenig Platz wie möglich weg.
2. **Folgen vor dem Ausführen zeigen.** Wer angreift, baut oder zieht, sieht vorher, was passiert. Kämpfe haben
   keinen Würfel.
3. **Nichts passiert stillschweigend.** Jeder Tipp hat eine sichtbare Wirkung oder eine Begründung.
4. **Komplexität nach und nach.** Ein System erscheint erst, wenn man es nutzen kann.
5. **Fair und ruhig.** Keine Werbung, keine Timer, keine Kisten, keine Aufforderung zum Kauf mitten im Zug.

## 2. Entscheidungen des Besitzers

- **Ausgeführte Züge sind nicht rücknehmbar.** Sonst kann man ausspähen, was die KI tut, und das Spiel
  manipulieren. Entwürfe, bei denen noch nichts geschehen ist (z. B. Bauplan), dürfen „Rückgängig“ haben.
- **Nichts taucht aus dem Nichts auf.** Wer später eingreift, kommt vom Kartenrand oder über Wasser und ist
  2 Runden vorher angekündigt. Alle anderen stehen ab Runde 1 da.
- Gratis mit den ersten Inhalten, ein Einmalkauf schaltet alles frei. Die Web-Version bleibt frei.

## 3. Prüfsätze (mit Ja oder Nein beantwortbar)

| Nr. | Thema | Prüfsatz |
|---|---|---|
| P1 | Hoch und quer | Jede Aktion ist in beiden Formaten erreichbar, mit Safe Areas, nichts läuft über. |
| P2 | Nächste Aktion | Nach dem Antippen ist die erste Aktion mit Name und Kosten ohne Scrollen ganz zu sehen. |
| P3 | Karte zuerst | Ein Auswahlblatt nimmt höchstens 45 % der Höhe (quer: Breite oder Höhe). Das gewählte Feld bleibt sichtbar. |
| P4 | Nichts übereinander | Höchstens ein Blatt und ein Hinweis. Kein Hinweis verdeckt Knöpfe, Rohstoffe oder Minikarte. |
| P5 | Trefferfläche | Jedes Ziel ist mindestens 48 × 48 dp, Abstand mindestens 8 dp. |
| P6 | Lesbar | Text mindestens 12 sp, Spielzahlen 14 sp. Kontrast 4,5 : 1 für Text, 3 : 1 für Symbole. |
| P7 | Große Schrift | Bei 1,3 und 2,0 wird nichts abgeschnitten oder mitten im Wort umbrochen. Was scrollt, zeigt das an. |
| P8 | Nicht nur Farbe | Besitzer, Krieg, Sperre und Warnung sind auch ohne Farbe zu unterscheiden. |
| P9 | Symbole | Jeder Knopf hat ein Wort oder wird beim ersten Auftreten benannt; Halten zeigt den Namen. |
| P10 | Was braucht mich? | Vor dem Rundenende ist sichtbar, was offen ist, und ein Tipp springt hin. |
| P11 | Unumkehrbares | Folgen vorher sichtbar. Dialog nur bei schweren Folgen, mit Verb auf dem Knopf. |
| P12 | Gesperrt heißt erklärt | Jede gesperrte Aktion nennt den Grund und möglichst den Weg dorthin. |
| P13 | Schrittweise | Tipps hängen an der nächsten Handlung, sind kurz und überspringbar. |
| P14 | Ein Ort je Funktion | Neues kommt in Leiste, „Mehr“ oder Auswahlblatt. Keine neuen schwebenden Knöpfe. |
| P15 | Rückmeldung | Jede Aktion zeigt sofort etwas. Ton und Haptik ergänzen die Anzeige, ersetzen sie nie. |
| P16 | Texte | Jeder sichtbare Text steht in `translations.json` und verträgt 35 % mehr Länge. |
| P17 | Orte finden | Jeder in Ziel oder Hinweis genannte Ort ist auf der Karte zu erkennen. |
| P18 | Kein stiller Tipp | Ein Tipp ohne Wirkung sagt, warum. |
| P19 | Grund nennen | „Geht nicht“ nennt den Grund aus der Regel, ungekürzt. |
| P20 | Zielmarken | Sie unterscheiden sich in Form und Farbe von Landesrändern und Auswahl. |
| P21 | Angekündigt | Verstärkung kommt wie in Abschnitt 2; alte Spielstände werden nicht schwerer. |
| P22 | Zahlen stimmen | Zähler und Knöpfe zeigen, was wirklich passiert. |
| P23 | Kartenstile | Klassisch und realistisch sind geprüft. |
| P24 | Gekauftes | Was einen Kauf braucht, ist auch in Store-Bildern erkennbar. |
| P25 | Zuordnung | Punkte, Plaketten und Schilder gehören eindeutig zu einer Einheit oder einem Feld. |

## 4. Aufbau und Bedienung am Handy

- Hauptaktion („Weiter“) unten in Daumennähe. Zerstörerisches nicht direkt daneben.
- Hochkant: Auswahl als Blatt oder Leiste unten. Quer: Seitenspalte oder einzeilige Leiste, Aktionen zuerst.
- Häufiges in höchstens zwei Tipps. Kein zusätzlicher Schritt für häufige Aktionen ohne Grund.
- Jede Ziehgeste hat einen Ersatz durch Tippen.
- Meldungen bleiben stehen, bis man sie lesen konnte; Wichtiges bis zum Wegtippen.
- Gefahr sichtbar machen: wo der Gegner treffen kann, nicht erst, wenn er getroffen hat.
- Etwas Neues wird beim ersten Vorkommen kurz erklärt und bleibt im Lexikon nachlesbar.
- Animationen lassen sich überspringen und achten auf „Bewegung reduzieren“.

## 5. Texte

- Deutsch in Du-Form, ganze Sätze, keine Himmelsrichtungen, Zahlen wie im Code.
- Gleiches heißt überall gleich (Einheiten, Gebäude, Seiten).
- Höchstlängen Kampagne: Briefing 280 (de) / 240 (en), Ziel 55, Sternziel 50, Hinweis 120, Karte 110,
  Epilog 140, Titel 22, Geschichte 280.
- Fehlermeldungen: was nicht geht, warum, und wenn möglich was hilft.

## 6. Prüfgrößen

390×844, 844×390, 360×640, 800×330; Schrift 1,0 / 1,3 / 2,0; Deutsch zuerst (längere Wörter).
Bei Layout-Änderungen zusätzlich faltbar innen 673×841 und 841×673 sowie Tablet 800×1280 und 1280×800.

## 7. Freigabe

Anfrage an die UX-Sitzung mit: **Was, Warum, betroffene Screens, Entwurf hoch und quer, kleine Größe und große
Schrift, Texte (de/en), Alternativen, was nicht dazugehört.** Antwort ist genau eines: zugestimmt, zugestimmt
mit Auflagen, abgelehnt. Schweigen ist keine Zustimmung. Gebaut wird mit Vorher-/Nachher-Bildern in
`docs/pr-screenshots/`, und erst nach dem Urteil zum Stand wird zusammengeführt.

## 8. Was andere Strategiespiele lehren

Aus Store-Bewertungen, Tests und Foren, nicht selbst gespielt; als Hinweis lesen, nicht als Messung.

| Übernehmen | Vermeiden |
|---|---|
| Kurze Partien, flotte Computerzüge (Polytopia) | Lange Computerzüge und viele Pop-ups (Polytopia) |
| Rundenende-Knopf zeigt, was offen ist (Polytopia) | Unübersichtlich und wenig erklärt (Unciv) |
| Folgen vor dem Zug zeigen (Into the Breach) | Würfelglück (Wesnoth, häufigste Kritik) |
| Viel Stoff: Kampagne, Szenarien, Editor | Kleine Schrift, fummelige Knöpfe (mehrere Spiele) |
| Einmal zahlen, offline, keine Werbung | Werbung, Bezahlschranken, mogelnder Computer |
| Wünsche der Spieler schnell umsetzen | Abstürze und verlorene Spielstände (häufigste Kritik) |

Quellen: [Polytopia-Forum](https://polytopia.fandom.com/f/p/2773044812578984074),
[Civilization VI mobil](https://explorminate.org/mobile-experience-civilization-vi/),
[Into the Breach](https://blog.prototypr.io/into-the-breachs-ux-makes-you-feel-smart-a9cb03210757).

## 9. Store-Auftritt

- Icon: ein Motiv, bei 48 px erkennbar, keine Schrift, nah an Grafik und Farben des Spiels.
- Screenshots nur aus dem echten Spiel, ohne Testreste; die ersten drei zeigen ausgebaute Stadt, eine
  Entscheidung und einen Konflikt. Je Bild eine Aussage mit 2 bis 5 Wörtern.
- Keine Ränge, Preise oder Auszeichnungen in Bildern; nichts versprechen, was das Spiel nicht kann.
- Apple 2.3.2: Beschreibung, Bilder und Videos zeigen, was zusätzlich gekauft werden muss
  ([Richtlinien](https://developer.apple.com/app-store/review/guidelines/)).

## 10. Vorgaben und Fristen der Plattformen

- **Android:** Ziele ab 48 dp, Schrift in sp, Kontrast 4,5 : 1 und 3 : 1, Ränder für Systemleisten und
  Kameraausschnitt ([Barrierefreiheit](https://developer.android.com/design/ui/mobile/guides/foundations/accessibility)).
- **iOS:** Ziele ab 44 pt, Safe Areas, Home-Anzeige freihalten (Apple Human Interface Guidelines).
- **Google Play ab April 2027:** neue Apps und Updates eines Spiels brauchen mindestens 3 Screenshots für
  faltbare Geräte
  ([Android-Blog](https://developer.android.com/blog/posts/elevating-game-quality-foldables-large-screens-google-play)).
- **Google Play ab August 2027:** neue Versionen brauchen mindestens „Tier 3“ für große Bildschirme: füllt den
  Bildschirm, beachtet sichere Bereiche, behält den Zustand beim Falten und Drehen, Tipps treffen
  ([Anleitung](https://developer.android.com/games/large-screen/build-large-screen-games)).
  Auf faltbaren Größen bei uns noch nicht getestet.

## 11. Offen (Stand oben)

- Gefahrenanzeige: nur für feindliche Türme vorhanden.
- Erprobung auf echten Geräten (Stabilität, 3D-Karte, Wartezeit) und mit Testspielern.
- Geräusche (Musik ist da).
- Screenshots für faltbare Geräte und Test auf großen Bildschirmen.
