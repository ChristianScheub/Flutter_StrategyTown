# Verwaltung: Bildschirm-Entwürfe zum Abnicken

Neun Bilder `m00.png` bis `m08.png` in diesem Ordner, Quelle `screens.html` (Bilder neu erzeugen mit `node shot.js <Ordner>`). Das sind **Entwürfe**, keine Screenshots einer fertigen Funktion. Zahlen darin sind Beispiele. Die Texte sind englisch, so wie sie in der App stehen würden.

Was heute schon gebaut ist: der Worker-Autopilot (PR 161) mit Menüeintrag „Worker autopilot“, und das Auto-Verbessern mit Menüeintrag „Auto-upgrade“. Alles andere auf den Bildern ist neu.

| Bild | Zeigt | Ort in der App | Neu oder schon da |
|---|---|---|---|
| `m00` | Übersicht: wo alles wohnt | – | – |
| `m01` | **Verwaltung** (Management): eine Zeile je Bereich, Schalter, „Stop all“ | Spielmenü, ersetzt „Auto-upgrade“ und „Worker autopilot“ | neu, die zwei Blätter dahinter existieren |
| `m02` | **Workers**: je Typ Aus / Ernten / Bauen, Live-Zahlen, „Give back“ | Zeile „Workers“ in der Verwaltung | Auswahl gebaut; Live-Zahlen und „Give back“ neu |
| `m03` | **Builders**: Architekten bauen nach Zielen (Unterkünfte, Türme, Mauerringe, Forschung, Reparatur), Reserve | Zeile „Builders“ | neu |
| `m04` | **Plan** einer Stadt: Bestandsziele, Warteschlange, Wiederholung, Regeln | Neuer Reiter „Plan“ im Stadtfenster | neu |
| `m05` | Karte mit gewählten Feldern und Bauplätzen, Einheitenkarte mit Autopilot-Chip, Hinweis am Rundenknopf | Karte, Einheiten-Panel, „End turn“ | neu (Marker, Chip, Badge) |
| `m06` | Rundenbericht mit vier neuen Zeilenarten | bestehender Rundenbericht | eine Zeile (Autopilot) gebaut, der Rest neu |
| `m07` | „Planned for this round“: Plan zum Bestätigen (Rang „Advisor“) | Tipp auf das Badge am Rundenknopf | neu |
| `m08` | Neues Spiel: „How much do you want to do yourself?“ | Neues-Spiel-Ablauf | neu |

## Entscheidungen, die ich von dir brauche

1. **Ein Menüeintrag „Management“** statt zwei einzelner (`m01`). Ja oder die zwei bleiben?
2. **Rang „Advisor“** (zeigt den Plan, du bestätigst, `m07`) zusätzlich zu Aus und Auto, oder nur Aus und Auto? Ich würde ihn für Builders und Production anbieten und beim Worker-Autopilot weglassen.
3. **Plan-Reiter im Stadtfenster** (`m04`): Bestandsziele („halte 8 Speerträger“) vor der Warteschlange. Und die Zeile „Fill like a computer player“ (Auto-Zusammenstellung)? Ja oder nein?
4. **Builders-Ziele** (`m03`): reicht die Liste (Unterkünfte, Türme im Krieg, Mauerringe, Forschungsgebäude, Reparatur), oder fehlt etwas? Standard der Reserve: 25 %.
5. **Neues-Spiel-Frage** (`m08`): als eigener Schritt oder gar nicht (dann nur über die Verwaltung)? Voreinstellung ist immer „Everything myself“.
6. **Karten-Marker** (`m05`): Felder mit Zahl der Arbeiter, Bauplätze gestrichelt. Nur beim ausgewählten Arbeiter oder immer?

## Was ich bei Zustimmung baue, in dieser Reihenfolge

1. Verwaltung als Sammelblatt (`m01`), Live-Zahlen und „Give back“ (`m02`), Marker und Chip (`m05`), Bericht (`m06`). Rein App.
2. Builders (`m03`) als Verwalter auf den vorhandenen Modulen (Wirtschaft, Wehr, Forschungsgebäude), mit Vorschau (`m07`).
3. Plan je Stadt (`m04`).
4. Neues-Spiel-Frage (`m08`).

Alles bleibt App-seitig: gewöhnliche Befehle, kein neuer Eintrag im Spielzustand, das Netz bleibt unberührt.
