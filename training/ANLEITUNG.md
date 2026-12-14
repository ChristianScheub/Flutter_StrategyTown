# Die Adaptive AI auf deinem Mac trainieren

Du brauchst kein Terminal. Alles geht per Doppelklick im Finder.

## Vorher

1. Mac ans **Netzteil**.
2. Deckel **offen** lassen.
3. Diesen Ordner `training` im Finder öffnen.

## Die vier Dateien

| Doppelklick auf | Was passiert | Wie lange |
|---|---|---|
| `1-training-starten.command` | Das Netz trainiert | läuft, bis du es anhältst |
| `2-stand-ansehen.command` | Zeigt, wie weit es ist | sofort |
| `3-netz-pruefen.command` | Testpartien: neues Netz gegen alle Gegner | 1 bis viele Stunden |
| `4-netz-einbauen.command` | Neues Netz kommt ins Spiel | sofort |

Falls macOS beim ersten Mal meckert: Rechtsklick auf die Datei → **Öffnen** → **Öffnen**.

## Schritt für Schritt

### 1. Training starten
Doppelklick auf `1-training-starten.command`. Ein schwarzes Fenster geht auf und zeigt Zeilen wie
`40 von 285 Partien`. Das ist richtig so. **Fenster offen lassen.**

- **Anhalten:** Fenster schließen.
- **Weitermachen:** einfach wieder doppelklicken. Fertige Generationen bleiben erhalten,
  nur die angefangene geht verloren.

Ganz am Anfang werden erst die Ausgangswerte gemessen. Danach kommt eine "Generation" nach der anderen.
Wie lange eine Generation dauert, ist noch nicht gemessen. Rechne mit **mehreren Stunden**.
Datei 2 zeigt dir die echte Dauer. Bis man Fortschritt sieht, können viele Tage vergehen.

### 2. Nachschauen
Doppelklick auf `2-stand-ansehen.command`, geht auch während das Training läuft.
Unter "Veränderung" steht:

- **unklar** – noch kein Unterschied (am Anfang normal)
- **besser** – gut
- **schlechter** – wenn das mehrmals hintereinander steht, Bescheid sagen

### 3. Richtig prüfen
**Erst das Training anhalten** (Fenster schließen), dann Doppelklick auf `3-netz-pruefen.command`.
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
