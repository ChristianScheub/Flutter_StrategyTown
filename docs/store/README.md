# Store-Auftritt

| Was | Wo |
|---|---|
| Namen (10 Vorschläge, Empfehlung) | [names.md](names.md) |
| Texte Deutsch / Englisch | [listing/de.md](listing/de.md), [listing/en.md](listing/en.md) |
| App-Icon (3 Entwürfe) | [icons/compare.png](icons/compare.png), Ordner [icons/](icons/) |
| Play-Console-Angaben (Datensicherheit, Konto) | [play-store.md](play-store.md) |

## Icons

| | Entwurf | Dateien |
|---|---|---|
| A | Ein Kartenfeld mit dem Stadtzentrum aus den 3D-Modellen des Spiels | `a-tile-*` |
| B | Die Karte von oben, das eigene Feld in Gold | `b-map-*` |
| C | Drei Zeitalter: Haus, Steinturm, Hochhaus | `c-ages-*` |

Je Entwurf: `-1024` (App Store, ohne Transparenz), `-512` (Google Play), `-android-foreground` und `-background`
(adaptives Icon), `-preview` (Masken und 48 px). Neu erzeugen: `node docs/store/icons/src/icons.mjs`; für A vorher
`render_tile.py` (Anleitung im Kopf der Datei).

## Store-Regeln, die die Texte einhalten

- Google Play: Name 30, kurz 80, lang 4000 Zeichen; keine Preis-, Rang- oder „kostenlos“-Aussagen im Titel
  ([Metadaten-Regeln](https://support.google.com/googleplay/android-developer/answer/9898842), nur über die Suche
  gelesen).
- Apple: Name und Untertitel 30, Werbetext 170, Keywords 100 Byte, Beschreibung 4000
  ([Versionsangaben](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information));
  keine anderen Plattformen, keine Preise, keine fremden Marken
  ([Review-Richtlinien 2.3](https://developer.apple.com/app-store/review/guidelines/)).
