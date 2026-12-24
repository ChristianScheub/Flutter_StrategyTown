# Bauwarteschlange für den Architekten: 3 Screenflow-Entwürfe

Nur Entwurf, nichts davon ist gebaut. Die Bilder sind das laufende Spiel (390×800) mit darübergelegten
Mock-Widgets (`mock/`). Texte im Spiel bleiben Englisch.

## Ist-Zustand (`now-*.png`)

- **Mauerplan**: je Architekt, stirbt mit ihm; im Code wird er nicht mit dem Spielstand gespeichert.
- **Bauplan** (`Plan · <Stadt>`): je Stadt, die Architekten-Automatik arbeitet ihn ab, Platz automatisch oder gewählt.
- **Send to…**: ein einzelner Auftrag „geh dorthin und baue“.

## Regeln, die alle drei Flows teilen

- Ein Auftrag ist ein Gebäude (1 Feld) oder eine Mauergruppe (mehrere Felder, ein Eintrag mit Fortschritt).
- Geld fehlt: der Architekt wartet an diesem Auftrag. Forschung fehlt oder Feld belegt: der nächste Auftrag kommt zuerst.
- Kaserne baut nur ein Commander: nicht wählbar (ausgegraut mit Begründung).
- Noch nicht Erforschtes darf vorgemerkt werden.
- Die Warteschlange gehört in den Spielstand.
- Sie ist ein Spielerbefehl: startet sofort, läuft in „Manual“, „Stop all“ pausiert sie sichtbar.
- Für den nächsten Auftrag wird Geld zurückgelegt; die Autopilot-Bereiche geben es nicht aus.
- Die Stadt-Automatik sieht Felder und Limits der Schlangen als vergeben.

## Beim Bau von A mitnehmen (aus der Nachprüfung)

- „Discard“ der verwaisten Schlange fragt nach oder bietet Undo.
- „Undo“ beim Setzen nimmt nur Ungebautes zurück, sonst ist es ausgegraut.

## A – „Build queue“: Liste beim Architekten (`a1`–`a14`, empfohlen)

Knopf am Architekten → Liste → „+ Building“ (Liste mit Preis und Grund, dann Feld für Feld antippen) oder „+ Walls“
(heutiger Mauerplaner, unverändert, liefert einen Eintrag). Reihenfolge per Ziehgriff.

- Stadt-Bauplan: **daneben**. Er bleibt die Automatik und zeigt die Schlangen nur lesend; ein Architekt mit Schlange nimmt keine Stadtaufträge.
- Automatik: überspringt Architekten mit Schlange, gilt sonst wie heute.
- Send to…: bleibt; läuft eine Schlange, wird bei Send to… und bei den Sofort-Bauknöpfen gefragt „erst das, dann weiter“.
- Architekt stirbt: übergeben, für einen neuen behalten oder verwerfen; bis dahin „Needs you“ und graue Felder.
- Mauerplaner: wird Teil der Schlange (recycelt).

## B – „Blueprint“: auf der Karte zeichnen (`b1`–`b9`)

Eigener Kartenmodus: Pinsel wählen (Mauer: zeichnen/tippen/Ring/Tor, oder ein Gebäude), auf die Karte setzen.
Die Reihenfolge ist eine Leiste nummerierter Kacheln.

- Stadt-Bauplan: im Modus gestrichelt sichtbar, Aufträge übernehmbar; bleibt nur für die Automatik.
- Automatik: wie A.
- Send to…: „dorthin und bauen“ wird Schritt 1 der Blaupause.
- Mauerplaner: das eigene Blatt entfällt, Mauer ist ein Pinsel.

## C – „Ein Plan, benannte Bauleute“ (`c1`–`c10`)

Der Stadt-Bauplan wird der eine Bauplan. Jede Zeile hat einen Erbauer: „Anyone“ (Automatik) oder einen
bestimmten Architekten. Am Architekten sieht man seinen Ausschnitt.

- Stadt-Bauplan: **zusammengelegt**.
- Automatik: arbeitet „Anyone“-Zeilen; reservierte Zeilen laufen auch bei ausgeschalteter Automatik.
- Send to…: bleibt ein Sofort-Auftrag und unterbricht die reservierten Zeilen.
- Mauerplaner: liefert eine Planzeile und bekommt die Wahl „Builder“.
