# iOS-Build nach TestFlight bringen

`release-ios.yml` baut bei jedem Stand auf `main` eine IPA. Ohne Signatur-Secrets ist sie unsigniert; mit ihnen ist sie
für den App Store signiert. **Nach TestFlight hochgeladen wird nur bei einem Tag `v*`** (und nur mit dem
API-Schlüssel, Schritt 3). Store-Builds bekommen `--dart-define=STORE_BUILD=true`.

| | |
|---|---|
| Bundle-ID | `de.scheub.rivalburg` |
| Buildnummer | Laufnummer des Workflows: steigt mit jedem neuen Lauf |
| Version | Tag ohne `v` (Form `v1.2.0`), sonst `version` aus `flutter_app/pubspec.yaml` |

Gebraucht: Mitgliedschaft im Apple Developer Program, ein Mac (für das Zertifikat) und die Apple-ID mit der Rolle
Account Holder oder Admin. Keine Datei, kein Passwort und keinen Schlüssel ins Repository, in ein Issue oder in einen
Chat kopieren. Vorhandene Zertifikate und Secrets nicht ersetzen.

## 1. Zertifikat (Apple Distribution) als .p12

1. Mac: **Schlüsselbundverwaltung → Zertifikatsassistent → Zertifikat einer Zertifizierungsinstanz anfordern**
   ([Anleitung](https://developer.apple.com/help/account/certificates/create-a-certificate-signing-request)):
   E-Mail und Name eintragen, „Auf der Festplatte sichern“.
2. [developer.apple.com/account](https://developer.apple.com/account/resources) → **Certificates** → **+** →
   **Apple Distribution**, die Anfrage hochladen, Zertifikat laden und doppelt anklicken. Es gibt nur eines je Team:
   existiert schon eines, gehört der private Schlüssel zu dem Mac, der es angefordert hat.
3. In der Schlüsselbundverwaltung das Zertifikat samt privatem Schlüssel markieren → **Exportieren** → `.p12`, ein
   Passwort vergeben.

## 2. App-ID und Provisioning-Profil

1. **Identifiers → +** → App IDs → App, **Explicit**, `de.scheub.rivalburg`
   ([Anleitung](https://developer.apple.com/help/account/identifiers/register-an-app-id/)). „In-App Purchase“ ist bei
   einer expliziten App-ID dabei.
2. **Profiles → +** → unter Distribution **App Store Connect** → die App-ID → das Zertifikat → Name (z. B.
   „Rivalburg AppStore“) → **Download**
   ([Anleitung](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile)).

## 3. App in App Store Connect und API-Schlüssel

1. [App Store Connect](https://appstoreconnect.apple.com) → **Apps → +** → **Neue App**: iOS, Name „Rivalburg“ (Name:
   [names.md](names.md)), Sprache, Bundle-ID `de.scheub.rivalburg`, eine SKU
   ([Anleitung](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app)). Ohne diesen
   Eintrag scheitert der Upload.
2. Verträge, Preis (kostenlos) und den Einmalkauf `full_version`: nach `docs/store/monetarisierung.md`, Abschnitt
   „Apple App Store“ (die Datei kommt mit dem Kauf-Einbau; bis dahin ist sie noch nicht auf `main`).
3. **Users and Access → Integrations → App Store Connect API → Team Keys → Generate API Key**, Rolle **App Manager**
   ([Anleitung](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api)). Die `.p8`
   herunterladen (nur einmal möglich), **Key ID** und **Issuer ID** von der Seite notieren.

## 4. GitHub-Secrets

Repository → **Settings → Secrets and variables → Actions → New repository secret**. Auf dem Mac gibt
`openssl base64 -A -in datei | pbcopy` den Wert für ein Base64-Secret in die Zwischenablage.

| Secret | Inhalt | nötig für |
|---|---|---|
| `IOS_CERTIFICATE_BASE64` | die `.p12`, base64 | Signieren |
| `IOS_CERTIFICATE_PASSWORD` | Passwort der `.p12` | Signieren |
| `IOS_PROVISIONING_PROFILE_BASE64` | die `.mobileprovision`, base64 | Signieren |
| `APPLE_TEAM_ID` | 10 Zeichen, im Entwicklerkonto unter „Membership details“ | Signieren |
| `IOS_PROVISIONING_PROFILE_NAME` | Name des Profils; darf fehlen, er wird aus dem Profil gelesen | |
| `ASC_API_KEY_BASE64` | die `.p8`, base64 | Upload |
| `ASC_API_KEY_ID` | Key ID | Upload |
| `ASC_API_ISSUER_ID` | Issuer ID | Upload |

Die Variable `IOS_EXPORT_METHOD` nicht setzen (Voreinstellung `app-store-connect`, die einzige für TestFlight).

## 5. Bauen und hochladen

1. Zuerst ohne Upload prüfen: **Actions → iOS IPA → Run workflow** (Branch `main`). Unter **Summary** muss „signed“
   stehen; die IPA hängt als Artefakt am Lauf.
2. Dann der Tag: `git tag v1.0.0 && git push origin v1.0.0`. Er baut und lädt nach TestFlight. Derselbe Tag startet
   auch den Android-Workflow (App Bundle, [play-upload.md](play-upload.md)) und legt ein GitHub-Release an.
3. App Store Connect → App → **TestFlight**: Der Build erscheint nach der Verarbeitung. Steht dort **Missing
   Compliance**, die Fragen zur Exportkonformität beantworten
   ([Anleitung](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds)).
4. Neben **Internal Testing** eine Gruppe anlegen, Tester einladen (sie müssen Nutzer in App Store Connect sein) und
   den Build hinzufügen ([Anleitung](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers)).

## Wenn es scheitert

| Wo | Ursache und Abhilfe |
|---|---|
| „Import distribution certificate“ | `.p12` ohne privaten Schlüssel oder falsches Passwort (Schritt 1) |
| „Build signed IPA“: kein passendes Profil | Profil passt nicht zu Zertifikat oder Bundle-ID (Schritt 2) |
| „Upload to TestFlight“: keine passende App | App-Eintrag fehlt (Schritt 3) |
| „Upload to TestFlight“: Buildnummer schon benutzt | Nicht denselben Lauf wiederholen, sondern einen neuen Tag setzen |

## Stand der Angaben

Der signierte Weg ist noch nie gelaufen (die Secrets fehlten). Die Apple-Anleitungen oben wurden am 26.12.2026 gelesen;
nicht an einer Apple-Seite belegt sind der `.p12`-Export, der Ort der Team-ID, Key ID und Issuer ID und dass die Rolle
App Manager zum Hochladen reicht.
