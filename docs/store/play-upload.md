# App Bundle zu Google Play hochladen

`release-android.yml` baut das signierte App Bundle (AAB) für Google Play, wenn der Lauf **von Hand gestartet** wird
oder ein Tag `v*` entsteht. Mit dem Secret `PLAY_SERVICE_ACCOUNT_JSON` lädt er es als **Entwurf** in die Testspur
**Interner Test** hoch; ohne das Secret hängt das AAB nur als Artefakt am Lauf, und der Lauf ist trotzdem grün.
Veröffentlicht wird nie automatisch.

| | |
|---|---|
| Paketname | `de.scheub.rivalburg` |
| versionCode | Laufnummer des Workflows: steigt mit jedem neuen Lauf |
| versionName | Tag ohne `v`, sonst `version` aus `flutter_app/pubspec.yaml` |
| Signatur | Release-Keystore aus den GitHub-Secrets `ANDROID_KEYSTORE_*`, `ANDROID_KEY_*`; fehlt eines, bricht der Lauf ab |

**Vorhandene Keystore-Secrets nicht ersetzen oder neu anlegen.** Der Keystore ist der Upload-Schlüssel der App; bei neuen
Apps hält Google den eigentlichen Signaturschlüssel
([Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756)). Keinen Schlüssel und
kein JSON in dieses Repository, in ein Issue oder in einen Chat kopieren.

## Einmalig einrichten

Gebraucht wird ein Browser mit Zugang zum Google-Konto des Entwicklerkontos und zum GitHub-Repository.

### 0. Prüfen, ob der Release-Keystore in GitHub liegt

GitHub → Repository → **Settings → Secrets and variables → Actions**: Es braucht `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` und `ANDROID_KEY_PASSWORD`.

**Stand 26.12.2026: `ANDROID_KEYSTORE_BASE64` ist in den Läufen leer.** Die APKs sind deshalb mit einem
Debug-Schlüssel signiert, und der AAB-Job bricht ab. Zuerst den Inhaber des Projekts fragen, ob es schon einen
Release-Keystore gibt, und genau diesen eintragen (`base64 -w0 release.jks`). Gibt es keinen, entscheidet der Inhaber,
ob einer angelegt wird; der Keystore und seine Passwörter müssen dann außerhalb von GitHub sicher aufbewahrt werden,
denn GitHub gibt Secrets nicht wieder heraus.

### 1. Die App in der Play Console anlegen und das erste AAB von Hand hochladen

Die Schnittstelle kann keine App anlegen, und der Paketname muss in der Console schon bekannt sein.

1. [Play Console](https://play.google.com/console) → **App erstellen** (Name und Angaben: [play-store.md](play-store.md);
   vorher dort den Abschnitt zum Preis lesen).
2. Auf GitHub: **Actions** → **Android APK** → **Run workflow** (Branch `main`). Nach dem Lauf das Artefakt
   `StrategyTown-…-aab` herunterladen und entpacken.
3. In der Play Console: **Testen und veröffentlichen → Tests → Interner Test** → **Neuen Release erstellen** → die
   `.aab` hochladen → speichern.

### 2. Dienstkonto anlegen

1. In der [Google Cloud Console](https://console.cloud.google.com) ein Projekt wählen oder anlegen.
2. Die [Google Play Android Developer API](https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com)
   für das Projekt **aktivieren**.
3. **IAM & Verwaltung → Dienstkonten → Dienstkonto erstellen** (z. B. `play-upload`). Im Projekt **keine** Rolle geben.
4. Beim neuen Konto: **Schlüssel → Schlüssel hinzufügen → Neuen Schlüssel erstellen → JSON**. Die Datei wird
   heruntergeladen. Verbietet die Organisation Schlüssel für Dienstkonten, muss das deren Verwaltung erlauben.

### 3. Das Dienstkonto in die Play Console einladen

1. Play Console → **Nutzer und Berechtigungen → Neue Nutzer einladen**.
2. E-Mail-Adresse: die des Dienstkontos (`…@….iam.gserviceaccount.com`).
3. Unter **App-Berechtigungen** nur diese App wählen und nur **Apps in Testtracks veröffentlichen** erlauben
   ([Berechtigungen](https://support.google.com/googleplay/android-developer/answer/9844686); das erlaubt keine
   Veröffentlichung in der Produktion). Einladen.

### 4. Das GitHub-Secret setzen

GitHub → Repository → **Settings → Secrets and variables → Actions → New repository secret**:
Name `PLAY_SERVICE_ACCOUNT_JSON`, Wert: der ganze Inhalt der JSON-Datei. Danach die heruntergeladene Datei löschen.

## Ein Release hochladen

- Von Hand: **Actions → Android APK → Run workflow** (Branch wählen), oder
- per Tag: `git tag v1.2.0 && git push origin v1.2.0`.

Im Lauf unter **Summary** stehen Dateiname, versionCode und der Fingerabdruck des Zertifikats. Danach in der Play
Console unter **Interner Test** den Entwurf öffnen, prüfen und dort selbst veröffentlichen.

## Wenn der Upload scheitert

| Meldung | Ursache und Abhilfe |
|---|---|
| `Package not found: de.scheub.rivalburg` | App noch nicht angelegt oder noch nie ein AAB von Hand hochgeladen (Schritt 1) |
| `The caller does not have permission` | Einladung oder Berechtigung fehlt (Schritt 3); neue Rechte können eine Weile brauchen |
| `Version code … has already been used` | Denselben Lauf nicht noch einmal ausführen, sondern einen neuen starten |
| `Google Play Android Developer API has not been used …` | API im Projekt nicht aktiviert (Schritt 2) |

## Stand der Angaben

Berechtigungen und Signatur sind an Googles Hilfeseiten geprüft. Die Schritte zum Dienstkonto und dass das erste AAB
von Hand hochgeladen werden muss, stammen aus der Anleitung der verwendeten Aktion
[r0adkll/upload-google-play](https://github.com/r0adkll/upload-google-play); Googles Entwicklerseite dazu
(<https://developers.google.com/android-publisher/getting_started>) war beim Schreiben nicht erreichbar. Die
Menünamen der Console ändern sich gelegentlich.
