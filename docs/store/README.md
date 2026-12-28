# Store-Auftritt

| Was | Wo |
|---|---|
| Namen (10 Vorschläge, Empfehlung) | [names.md](names.md) |
| Texte Deutsch / Englisch | [listing/de.md](listing/de.md), [listing/en.md](listing/en.md) |
| Monetarisierung: Plan und Einrichtung in den Stores | [monetarisierung.md](monetarisierung.md) |
| App-Icon (gewählt: **A1 Nachtblau**) | [icons/a1-night-1024.png](icons/a1-night-1024.png), Ordner [icons/](icons/) |
| Screenshots und Feature-Grafik | [screenshots/](screenshots/) |
| Play-Console-Angaben (Datensicherheit, Konto) | [play-store.md](play-store.md) |
| Altersabfrage beim Start (Kalifornien, Texas): was die App tut, was du tun musst | [altersabfrage.md](altersabfrage.md) |
| App Bundle bauen und zu Play hochladen | [play-upload.md](play-upload.md) |
| iOS-Build bauen und nach TestFlight bringen | [ios-upload.md](ios-upload.md) |

## Icons

| | Entwurf | Dateien |
|---|---|---|
| A1 | Ein Kartenfeld mit Turm, zwei Häusern und Wimpel aus dem Modell-Baukasten des Spiels, auf Nachtblau | `a1-night-*` |
| A2 | dasselbe auf Wasserblau | `a2-water-*` |
| B | Die Karte von oben (2×2) mit einem großen Haus | `b-map-*` |

Je Entwurf: `-1024` (App Store, ohne Transparenz), `-512` (Google Play), `-android-foreground` und `-background`
(adaptives Icon), `-preview` (Masken, 96 und 48 px, hell und dunkel). Neu erzeugen:
`node docs/store/icons/src/icons.mjs`; für A vorher `render_tile.py` (Anleitung im Kopf der Datei). Die 3D-Teile und
Texturen stammen aus den eigenen Skripten in `tools/models/`.

## Screenshots

Echte Bilder aus dem Web-Build mit Bildzeile, als JPEG ohne Transparenz, je Ordner `de/` und `en/` mit der
Oberfläche in dieser Sprache. Sieben Motive: Reich, Angriff, Europa um 1300, Diplomatie, Karteneditor, Kampagne (Kapitelkarte), Schlacht (Cannae). Europa, Diplomatie (drei andere Länder, kostenlos ist nur ein Gegner), Karteneditor, Kampagne und Schlacht zeigen etwas aus der Vollversion und tragen darum die zweite Zeile „Vollversion“ (Apple-Richtlinie 2.3.2); Reich und Angriff zeigen, was es auch kostenlos gibt, sie haben keine.
Reich, Europa und Schlacht zeigen die realistische 3D-Karte (im Spiel „Beta“).

| Ordner | Größe | wofür |
|---|---|---|
| `screenshots/apple/iphone-6.9` | 1320×2868 | App Store, iPhone |
| `screenshots/apple/ipad-13` | 2064×2752 | App Store, iPad (die App läuft auf iPad, daher Pflicht) |
| `screenshots/play/phone` | 1080×1920 | Google Play, Telefon |
| `screenshots/play/tablet` | 1600×2560 | Google Play, 7" und 10" |
| `screenshots/play/feature-graphic-*.jpg` | 1024×500 | Funktionsgrafik |

Alles neu: `. tool/sdk_env.sh && docs/store/screenshots/src/capture.sh`. Neuer Name oder andere Zeilen: nur
`src/captions.json` ändern und `node docs/store/screenshots/src/compose.mjs` (braucht die Rohbilder aus einem
`capture.sh`-Lauf in `screenshots/raw/`, nicht eingecheckt). Größen nach Apples
[Screenshot-Angaben](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
und Googles Hilfe (nur über die Suche gelesen).

## Store-Regeln, die die Texte einhalten

- Google Play: Name 30, kurz 80, lang 4000 Zeichen; keine Preis-, Rang- oder „kostenlos“-Aussagen im Titel
  ([Metadaten-Regeln](https://support.google.com/googleplay/android-developer/answer/9898842), nur über die Suche
  gelesen).
- Apple: Name und Untertitel 30, Werbetext 170, Keywords 100 Byte, Beschreibung 4000
  ([Versionsangaben](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information));
  keine anderen Plattformen, keine Preise, keine fremden Marken
  ([Review-Richtlinien 2.3](https://developer.apple.com/app-store/review/guidelines/)).
