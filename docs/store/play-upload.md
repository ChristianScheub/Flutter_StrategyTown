# App Bundle zu Google Play hochladen

`release-android.yml` baut das signierte App Bundle (AAB) für Google Play **nur bei einem Tag `v*`**. Mit dem Secret
`PLAY_SERVICE_ACCOUNT_JSON` gibt er es in der Testspur **Interner Test** frei: Die dort eingetragenen Tester bekommen
es **ohne weiteren Klick** (lehnt Google das ab, liegt es als Entwurf dort, siehe [unten](#wenn-der-upload-scheitert)). Ohne das Secret hängt das AAB nur als Artefakt am Lauf, und der Lauf ist trotzdem grün.
Derselbe Tag bringt iOS nach TestFlight, sobald die iOS-Secrets gesetzt sind ([ios-upload.md](ios-upload.md)), und legt
das GitHub-Release an. Merges und
Läufe von Hand schicken nichts zu Google Play; in die Produktion geht nie etwas automatisch.

| | |
|---|---|
| Paketname | `de.scheub.rivalburg` |
| versionCode | Laufnummer des Workflows: steigt mit jedem neuen Lauf |
| versionName | Tag ohne `v` |
| Signatur | Release-Keystore aus den GitHub-Secrets `ANDROID_KEYSTORE_*`, `ANDROID_KEY_*`; fehlt eines, bricht der Lauf ab |

**Vorhandene Keystore-Secrets nicht ersetzen oder neu anlegen.** Der Keystore ist der Upload-Schlüssel der App; bei neuen
Apps hält Google den eigentlichen Signaturschlüssel
([Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756)). Keinen Schlüssel und
kein JSON in dieses Repository, in ein Issue oder in einen Chat kopieren.

## Einmalig einrichten

Gebraucht wird ein Browser mit Zugang zum Google-Konto des Entwicklerkontos und zum GitHub-Repository.

### 0. Die Secrets prüfen oder anlegen

GitHub → Repository → **Settings → Secrets and variables → Actions → New repository secret**.

| Secret | Inhalt | wofür |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | die Keystore-Datei, base64-kodiert, in einer Zeile | AAB und signierte APK |
| `ANDROID_KEYSTORE_PASSWORD` | Passwort des Keystores | |
| `ANDROID_KEY_ALIAS` | Name des Schlüssels im Keystore | |
| `ANDROID_KEY_PASSWORD` | Passwort des Schlüssels | |
| `PLAY_SERVICE_ACCOUNT_JSON` | Schritte 2 bis 4 | nur der Upload |

**Stand 26.12.2026:** Die vier Keystore-Secrets (ein Lauf von Hand hat ein signiertes AAB gebaut) und
`PLAY_SERVICE_ACCOUNT_JSON` sind gesetzt, dann ist hier nichts zu tun. (Die iOS-Secrets fehlen noch; welche das sind,
steht oben in `.github/workflows/release-ios.yml`.)

Fehlen die Keystore-Secrets (in einer Kopie des Repositories, oder weil sie gelöscht wurden):

1. Zuerst klären, ob der Inhaber schon einen Release-Keystore hat. Dann genau diesen eintragen.
2. Gibt es keinen und soll einer angelegt werden, auf dem eigenen Rechner (braucht ein JDK):

   ```
   keytool -genkeypair -v -keystore release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   openssl base64 -A -in release.jks
   ```

   Die erste Zeile fragt nach den Passwörtern, die zweite gibt den Wert für `ANDROID_KEYSTORE_BASE64` aus.
3. Keystore und Passwörter **außerhalb von GitHub sicher aufbewahren** (Passwortmanager und eine zweite Kopie): GitHub
   gibt Secrets nicht wieder heraus. Nie in einen Chat, ein Issue oder das Repository kopieren.

### Vor dem ersten Release: welcher Schlüssel signiert, was Play ausliefert?

Android aktualisiert eine installierte App nur mit einer Datei, die **dieselbe Signatur** trägt. Bei
[Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756) signiert Google die
Auslieferung; dafür gibt es zwei Wege:

| Weg | Folge für von Hand installierte APKs |
|---|---|
| **Google erzeugt den App-Signaturschlüssel** (Voreinstellung, von Google empfohlen; der Keystore aus GitHub ist nur Upload-Schlüssel) | Eine APK aus GitHub lässt sich **nicht** auf die Play-Version aktualisieren. Man muss sie deinstallieren, der Spielstand geht dabei verloren. |
| **Den eigenen Keystore als App-Signaturschlüssel hinterlegen** | APKs, die mit diesem Keystore signiert sind, und die Play-Version lassen sich gegenseitig aktualisieren. Google hat dann eine Kopie des Schlüssels; Google rät, Upload- und Signaturschlüssel zu trennen. |

APKs aus Läufen ohne Keystore-Secrets (bis zum 26.12.2026) sind mit einem Debug-Schlüssel signiert. Sie lassen sich
in keinem der beiden Wege auf die Play-Version aktualisieren, und in der Regel nicht einmal auf den nächsten APK-Lauf.
APKs danach tragen die Signatur des Keystores; für sie gilt die Tabelle. Aktualisiert wird nur auf einen höheren
versionCode.

Eigenen Schlüssel hinterlegen: nur möglich, **bevor** ein Release in den offenen Test oder die Produktion geht. In der
Play Console zur Seite **Play-App-Signatur** der App, **Schlüssel ändern** wählen, dann eine Kopie des eigenen
Schlüssels bereitstellen und den dort angezeigten Schritten folgen (Google nennt für vorhandene Schlüssel das Werkzeug
PEPK). Der Schlüssel muss RSA mit mindestens 2048 Bit sein und länger als bis zum 22.10.2033 gelten. Danach lässt
sich der Schlüssel kaum mehr ändern.

### 1. Die App in der Play Console anlegen und das erste AAB von Hand hochladen

Die Schnittstelle kann keine App anlegen, und der Paketname muss in der Console schon bekannt sein.

1. [Play Console](https://play.google.com/console) → **App erstellen** (Name und Angaben: [play-store.md](play-store.md);
   vorher dort den Abschnitt zum Preis lesen).
2. Einen Tag `v*` setzen (siehe [unten](#ein-release-hochladen)). Nach dem Lauf das Artefakt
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

Nur ein Tag `v*` baut das AAB und lädt es hoch; gesetzt wird er auf den Stand, der getestet werden soll:

- `git tag v1.2.0 && git push origin v1.2.0`

Im Lauf unter **Summary** stehen Dateiname, versionCode und der Fingerabdruck des Zertifikats. Der Stand liegt danach
bei den internen Testern (bis das Handy ihn anbietet, kann es dauern). Jeder `v*`-Tag erreicht sie direkt, auch auf
einem anderen Branch als main: nur taggen, was getestet werden soll.

## Wenn der Upload scheitert

| Meldung | Ursache und Abhilfe |
|---|---|
| `Package not found: de.scheub.rivalburg` | App noch nicht angelegt oder noch nie ein AAB von Hand hochgeladen (Schritt 1) |
| `The caller does not have permission` | Einladung oder Berechtigung fehlt (Schritt 3); neue Rechte können eine Weile brauchen |
| `Only releases with status draft may be created on draft app` | Die App steht in der Play Console noch auf „Entwurf“. Der Workflow lädt dann selbst als Entwurf hoch und warnt im Lauf: den Entwurf unter **Interner Test** öffnen und freigeben. Nach Berichten anderer endet der Zustand mit der ersten von Google geprüften Version, etwa im geschlossenen Test |
| `Version code … has already been used` | Denselben Lauf nicht noch einmal ausführen, sondern einen neuen Tag setzen |
| `Google Play Android Developer API has not been used …` | API im Projekt nicht aktiviert (Schritt 2) |

## Stand der Angaben

Berechtigungen und Signatur sind an Googles Hilfeseiten geprüft (auch
<https://developer.android.com/studio/publish/app-signing>); die Menüwege zum eigenen Signaturschlüssel wurden nicht in
der Console selbst ausprobiert. Die Schritte zum Dienstkonto und dass das erste AAB
von Hand hochgeladen werden muss, stammen aus der Anleitung der verwendeten Aktion
[r0adkll/upload-google-play](https://github.com/r0adkll/upload-google-play); Googles Entwicklerseite dazu
(<https://developers.google.com/android-publisher/getting_started>) war beim Schreiben nicht erreichbar. Die
Menünamen der Console ändern sich gelegentlich.
