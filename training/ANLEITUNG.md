# Die Adaptive AI auf deinem Mac trainieren

Du brauchst kein Terminal. Alles geht per Doppelklick im Finder.

## Vorher

1. Mac ans **Netzteil**.
2. Deckel **offen** lassen.
3. Diesen Ordner `training` im Finder öffnen.

## Die fünf Dateien

| Doppelklick auf | Was passiert | Wie lange |
|---|---|---|
| `1-training-starten.command` | Das Netz trainiert im Hintergrund | läuft, bis du es anhältst |
| `2-stand-ansehen.command` | Läuft es? Wie weit ist es? | sofort |
| `3-netz-pruefen.command` | Testpartien: neues Netz gegen alle Gegner | 1 bis viele Stunden |
| `4-netz-einbauen.command` | Neues Netz kommt ins Spiel | sofort |
| `5-training-anhalten.command` | Das Training stoppt | sofort |

Falls macOS beim ersten Mal meckert: Rechtsklick auf die Datei → **Öffnen** → **Öffnen**.

## Schritt für Schritt

### 1. Training starten
Doppelklick auf `1-training-starten.command`. Warte, bis "läuft jetzt im Hintergrund" erscheint.
**Danach kannst du das Fenster schließen.** Das Training läuft weiter.

- **Anhalten:** `5-training-anhalten.command`.
- **Weitermachen:** `1-training-starten.command`. Schon gespielte Partien bleiben erhalten.
- **Mac neu gestartet oder Akku leer gewesen:** `1-training-starten.command` noch einmal doppelklicken.

Stürzt das Training ab, startet es sich selbst neu. Solange es läuft, geht der Mac nicht von allein
in den Ruhezustand.

Ganz am Anfang werden erst die Ausgangswerte gemessen. Danach kommt eine "Generation" nach der anderen.
Eine Generation dauert lange (eher Stunden als Minuten), Datei 2 zeigt dir die echte Dauer.
Bis man Fortschritt sieht, können viele Tage vergehen.

### 2. Nachschauen
Doppelklick auf `2-stand-ansehen.command`, geht auch während das Training läuft.
Dort steht, ob es läuft und wie viele Partien schon gespielt sind. Unter "Veränderung" steht:

- **unklar** – noch kein Unterschied (am Anfang normal)
- **besser** – gut
- **schlechter** – wenn das mehrmals hintereinander steht, Bescheid sagen

### 3. Richtig prüfen
**Erst das Training anhalten** (Datei 5), dann Doppelklick auf `3-netz-pruefen.command`.
Wähle 1, 2 oder 3. Am Ende kommt eine Tabelle: für jeden Gegner die Siegquote vom **neuen** und vom
**alten** Netz, darunter ein **URTEIL**. Das Ergebnis wird auch als Textdatei gespeichert.
Danach kannst du das Training wieder starten.

### 4. Einbauen
Nur wenn das Urteil **"klar besser"** war: Doppelklick auf `4-netz-einbauen.command` und mit `j`
bestätigen. Das ändert das Spiel nur in diesem Ordner. Damit es veröffentlicht wird, muss die Änderung
noch als Pull Request nach GitHub. Das alte Netz bleibt gespeichert
(`packages/game_core/tool/saves/adaptive_gen100.json`).

## Wo liegen die Ergebnisse?

Neben dem Projektordner im Ordner `nn-training`. Diesen Ordner nicht löschen, darin steckt der
Trainingsstand.

## Wichtig zu wissen

- Trainiert wird im Moment das **heutige Netz** (gleiche Eingaben und Ausgaben) auf den **neuen
  Spielregeln**. Die großen neuen Eingaben und die Entscheidungen je Gegner sind noch nicht
  angeschlossen.
- Während des Trainings ist der Mac langsam. Das ist normal.

## Phase 1: erst ein fester Gegner

Das Training spielt zurzeit nur zu zweit auf kleiner Karte gegen Hard und Very hard (Charakter
"balanced"), in `nn-training/lauf2`. So sieht man klarer, ob sich etwas verbessert. Der alte Lauf in
`lauf1` bleibt liegen.

Seit Generation 31: der Gegner ist zu 60 % Hard mit doppelten Start-Ressourcen, zu 40 % Very hard,
mit größeren Probeänderungen. Läuft in `nn-training/lauf3`; `lauf2` bleibt liegen.

## Phase 2: wieder der bunte Mix

Ab Generation 46 von `lauf3` (die Kontrollen bei 35, 40 und 45 waren gleich gut): `lauf4` startet mit
den Gewichten aus `lauf3/state.json` (Option `--from`) und spielt wieder den vollen Mix mit allen
Gegnern, Spielerzahlen und Karten. `lauf3` bleibt liegen. Die Zählung der Generationen beginnt in
`lauf4` bei 1.
