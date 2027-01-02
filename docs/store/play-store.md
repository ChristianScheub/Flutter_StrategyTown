# Rivalburg im Google Play Store

Stand: Dezember 2026. Googles Regeln ändern sich: vor dem Veröffentlichen die verlinkten Seiten ansehen.

## Eckdaten

| | |
|---|---|
| Paketname | `de.scheub.rivalburg` |
| Preis | kostenlos, mit einmaligem Kauf „Vollversion“ (`full_version`) für 2,99 € ([monetarisierung.md](monetarisierung.md)) |
| Werbung | keine („Enthält Werbung“: **Nein**) |
| Datenschutzerklärung (URL) | `https://christianscheub.github.io/Flutter_StrategyTown/privacy.html` |

Die Seite liegt in `flutter_app/web/privacy.html` und wird vom Pages-Deploy (`deploy-pages.yml`) mit ausgeliefert, also
erst nach dem Merge auf `main`. Vor dem Eintragen einmal ohne Anmeldung im Browser öffnen. Dieselben Angaben stehen in
der App unter ⓘ auf dem Startbildschirm; ändert sich eine Aussage, beide Stellen ändern.

## Datensicherheit (Play Console: App-Inhalte → Datensicherheit)

Google zählt als „Erhebung“ nur, was das Gerät verlässt; rein lokale Verarbeitung muss nicht angegeben werden
([Hilfe](https://support.google.com/googleplay/android-developer/answer/10787469)).

| Frage | Antwort | Warum |
|---|---|---|
| Erhebt oder teilt die App Nutzerdaten der abgefragten Typen? | **Nein** | Keine Werbe- oder Analyse-Bibliothek, kein eigener Server. Den Kauf wickelt Google Play ab; was der Zahlungsdienst selbst erhebt, muss die App nicht angeben, solange sie nicht darauf zugreift ([Hilfe](https://support.google.com/googleplay/android-developer/answer/10787469)). Der Kaufstatus bleibt auf dem Gerät. Die Altersgruppe ([altersabfrage.md](altersabfrage.md)) wird verworfen und verlässt das Gerät nicht. |
| Datenschutzerklärung | die URL oben | Pflicht, auch ohne Datenerhebung. |

Bei „Nein“ entfallen die Folgefragen (Verschlüsselung bei der Übertragung, Löschung).

Was auf dem Gerät liegt: Spielstände und Einstellungen. Androids eigene Sicherung kann sie in das Google-Konto des
Nutzers kopieren, wenn er sie eingeschaltet hat; das macht das System, nicht die App. Wer das nicht will, setzt
`android:allowBackup="false"` im Manifest (dann sind Spielstände nach einem Gerätewechsel weg).

**Berechtigungen.** Die Kaufbibliothek (`in_app_purchase`, Play Billing) bringt `com.android.vending.BILLING` mit,
und über ihre Abhängigkeit `transport-backend-cct` auch `INTERNET` und `ACCESS_NETWORK_STATE`. Das eigene Manifest
verlangt weiter nichts, und der Code der App öffnet keine Verbindung. Vor dem Eintragen die Berechtigungen im
hochgeladenen App Bundle ansehen (Play Console → App Bundle Explorer). Was die Bibliothek selbst überträgt, ist auf
keiner offiziellen Seite beschrieben, die beim Schreiben erreichbar war: offen.

**Diese Antworten gelten nur, solange das so bleibt.** Kommt Online-Mehrspieler, Absturzberichte, Analyse oder ein
weiteres SDK dazu, sind Formular und Datenschutzerklärung neu zu prüfen.

Die Web-Version auf GitHub Pages ist nicht Teil des Formulars, steht aber in der Datenschutzerklärung: GitHub
protokolliert IP-Adressen, und das Spiel lädt fehlende Symbol- und Emoji-Schriften von `fonts.gstatic.com` (Google).

## Weitere Angaben unter „App-Inhalte“

- Werbung: Nein.
- App-Zugriff: alle Funktionen ohne Anmeldung, keine Zugangsdaten nötig. Was die Vollversion braucht, öffnet der
  In-App-Kauf (Lizenztester kaufen ohne Abbuchung).
- Inhaltseinstufung: Fragebogen ausfüllen (Strategiespiel mit Kriegsdarstellung ohne Blut, auch Atomraketen).
- Zielgruppe: selbst festlegen. Sind Kinder unter 13 ausgewählt, gelten zusätzlich die Familienrichtlinien.
- Behörden-App, Finanzfunktionen, Gesundheit, Nachrichten: Nein.

## Was du selbst tun musst

1. **Die App als kostenlos anlegen.** Aus kostenlos wird nie kostenpflichtig, nur unter neuem Paketnamen
   ([Hilfe](https://support.google.com/googleplay/android-developer/answer/6334373)).
2. Händlerkonto (Zahlungsprofil) in der Play Console anlegen, Steuerangaben ausfüllen, die App als kostenlos anlegen, den
   einmaligen Kauf `full_version` („Vollversion“, 2,99 €) einrichten und die Länder wählen. Schritt für
   Schritt: [monetarisierung.md](monetarisierung.md).
3. **Händlerstatus (EU, Digital Services Act): erledigt** (Stand 2.1.2027). Das Konto ist als Händler erklärt, Rivalburg
   übernimmt das. Was Google deshalb öffentlich anzeigt, steht unten.
4. Bei einem **persönlichen** Entwicklerkonto, das nach dem 13.11.2023 angelegt wurde: geschlossener Test mit
   mindestens 12 Testern, 14 Tage ununterbrochen, dann Produktionszugriff beantragen
   ([Hilfe](https://support.google.com/googleplay/android-developer/answer/14151465)).
5. Release-Keystore als Secret hinterlegen (vorher [play-upload.md](play-upload.md), Schritt 0) und sicher aufbewahren. Ohne ihn signiert `android/app/build.gradle.kts` mit dem
   Debug-Schlüssel, den Play nicht annimmt. Play verlangt ein App Bundle; das baut und lädt `release-android.yml`
   ([play-upload.md](play-upload.md)).
6. Store-Eintrag: Name, Kurz- und Langbeschreibung ([listing/](listing/)), Symbol 512×512 ([icons/](icons/)),
   Funktionsgrafik 1024×500 und Screenshots ([screenshots/](screenshots/)).
7. Die Datenschutzerklärung lesen und bestätigen. Sie beschreibt, was der Code tut; sie ist keine Rechtsberatung.

## Was Google öffentlich anzeigt (App mit Kauf)

Google hat die Regeln im November 2026 angekündigt bzw. geändert und prüft laut Berichten noch, weniger anzuzeigen.
Vor dem Anlegen in der Play Console nachsehen.

- Entwicklername und eine Entwickler-E-Mail-Adresse stehen bei jeder App.
- Wer als **Händler** eingestuft ist: zusätzlich **Anschrift und Telefonnummer**. Die Anschrift kommt aus dem
  Zahlungsprofil; ein Postfach wird nach Googles Hilfe nicht anerkannt.
- Die Angabe des Händlerstatus (Frist 1. Februar 2027) ist gemacht. Ab **1. März 2027** werden die Kontaktdaten
  weltweit angezeigt.

Quellen: [Play-Console-Hilfe zum Händlerstatus](https://support.google.com/googleplay/android-developer/answer/17594752),
[9to5Google, 27.11.2026](https://9to5google.com/2026/11/27/android-app-developers-will-have-to-publicly-post-address-phone-number-in-2027/),
[Kontoinformationen](https://support.google.com/googleplay/android-developer/answer/13628312). Die Hilfeseiten ließen
sich beim Schreiben nur über die Suche auslesen, nicht direkt öffnen.
