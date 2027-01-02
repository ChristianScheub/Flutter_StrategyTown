# Datenschutzerklärung: Recherche (25. Dezember 2026)

Keine Rechtsberatung. Jedes Zitat stammt aus der verlinkten Seite, die am 25.12.2026 selbst geöffnet wurde.
**„Einschätzung“** heißt: meine Folgerung, keine Quelle sagt das so. **„Ungeprüft“** heißt: nicht selbst gelesen.

## Umgesetzt (PR #747)

Die Punkte 1 bis 4 aus dem Vorschlag unten stehen im Text; der Owner hat den Satz zu Statistiken und Absturzberichten
bestätigt. Zur USA-Übertragung: Der [Angemessenheitsbeschluss (EU) 2023/1795](https://eur-lex.europa.eu/legal-content/DE/TXT/HTML/?uri=CELEX:32023D1795)
gilt für Organisationen auf der „Data Privacy Framework List“.
[GitHub](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) („GitHub has certified
to the U.S. Department of Commerce“) und [Google](https://policies.google.com/privacy/frameworks?hl=en) („Google LLC […]
has certified“) erklären die Zertifizierung selbst; die Liste ließ sich nicht auslesen (**ungeprüft**). Der Rest dieser
Seite beschreibt den Stand vor der Änderung.

## Ergebnis in Kürze

- **Ein neutraler Text für alle reicht.** In den gelesenen Quellen verlangt nichts, Android, Apple oder einen Store zu
  nennen. Apple verbietet in der App Namen anderer Plattformen.
- Offene Punkte am jetzigen Vorschlag (PR #747): eigene Karten fehlen, Googles „secure data handling“ fehlt, für
  Store-Statistiken und Absturzberichte steht keine Rechtsgrundlage da, zur USA-Übertragung der Web-Version fehlt die
  Angabe zum Angemessenheitsbeschluss.

## 1. Recht in Deutschland

### DSGVO ([Verordnung 2016/679](https://eur-lex.europa.eu/legal-content/DE/TXT/HTML/?uri=CELEX:32016R0679))

Art. 4 Nr. 7: „‚Verantwortlicher‘ die natürliche oder juristische Person […], die allein oder gemeinsam mit anderen über
die Zwecke und Mittel der Verarbeitung von personenbezogenen Daten entscheidet“.

Art. 13 Abs. 1: „Werden personenbezogene Daten bei der betroffenen Person erhoben, so teilt der Verantwortliche“ mit:
a) „den Namen und die Kontaktdaten des Verantwortlichen“, c) „die Zwecke […] sowie die Rechtsgrundlage“, d) bei
Art. 6 Abs. 1 lit. f „die berechtigten Interessen“, e) „gegebenenfalls die Empfänger“, f) die Absicht, in ein Drittland
zu übermitteln, „sowie das Vorhandensein oder das Fehlen eines Angemessenheitsbeschlusses der Kommission oder […] einen
Verweis auf die geeigneten oder angemessenen Garantien“.

Art. 13 Abs. 2: a) „die Dauer […] oder, falls dies nicht möglich ist, die Kriterien“, b) Auskunft, Berichtigung,
Löschung, Einschränkung, Widerspruch, Datenübertragbarkeit, d) „das Bestehen eines Beschwerderechts bei einer
Aufsichtsbehörde“, e) ob die Bereitstellung vorgeschrieben ist, f) „das Bestehen einer automatisierten
Entscheidungsfindung“.

Art. 14 gilt, „wenn die personenbezogenen Daten nicht bei der betroffenen Person erhoben wurden“, und verlangt ebenfalls
Zwecke „sowie die Rechtsgrundlage“ (Abs. 1 lit. c).

Art. 21 Abs. 4: Auf das Widerspruchsrecht ist „in einer verständlichen und von anderen Informationen getrennten Form“
hinzuweisen.

Einschätzung:
- Was nur auf dem Gerät liegt und uns nie erreicht, erheben wir nicht. Den Abschnitt dazu zu haben ist üblich und für
  die Stores nötig (unten), nach Art. 13 wohl nicht.
- Pflicht sind die Angaben für das, was wir selbst verarbeiten: E-Mails an uns, die Web-Version, und was der Store uns
  zeigt, soweit es personenbezogen ist (dann Art. 14, **mit Rechtsgrundlage**; die fehlt heute).
- Der Abschnitt zum Widerspruchsrecht bleibt getrennt (Art. 21 Abs. 4).
- Zu lit. f: Im Web-Abschnitt steht nur „Die Daten können in die USA übertragen werden“. Der Satz zum Beschluss oder zu
  Garantien fehlt. Ob GitHub und Google unter dem EU-US Data Privacy Framework zertifiziert sind: **ungeprüft**.

### § 25 TDDDG ([Text](https://www.gesetze-im-internet.de/ttdsg/__25.html))

Abs. 1: „Die Speicherung von Informationen in der Endeinrichtung des Endnutzers […] [ist] nur zulässig, wenn der
Endnutzer auf der Grundlage von klaren und umfassenden Informationen eingewilligt hat.“ Abs. 2 Nr. 2: keine
Einwilligung, wenn die Speicherung „unbedingt erforderlich ist, damit der Anbieter eines digitalen Dienstes einen vom
Nutzer ausdrücklich gewünschten digitalen Dienst zur Verfügung stellen kann“.

Einschätzung: Spielstände, Karten und Einstellungen fallen unter Nr. 2 (auch im Browser). Keine Einwilligung, kein
Banner, kein eigener Satz nötig.

### § 5 DDG, Impressum ([Text](https://www.gesetze-im-internet.de/ddg/__5.html))

„Diensteanbieter haben für geschäftsmäßige, in der Regel gegen Entgelt angebotene digitale Dienste folgende
Informationen, die leicht erkennbar und unmittelbar erreichbar sein müssen, ständig verfügbar zu halten“: Name und
Anschrift (Nr. 1), „Angaben, die eine schnelle elektronische Kontaktaufnahme […] ermöglichen, einschließlich der Adresse
für die elektronische Post“ (Nr. 2), Registereintrag (Nr. 4), Umsatzsteuer- oder Wirtschafts-Identifikationsnummer,
falls vorhanden (Nr. 6).

Name, Anschrift und E-Mail stehen da. **Für den Owner:** Hast du eine USt-IdNr. oder W-IdNr., gehört sie hinein.

## 2. Google Play

[User-Data-Richtlinie](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en), „Privacy
Policy“: „All apps must post a privacy policy link in the designated field within Play Console, and a privacy policy link
or text within the app itself.“ Die Erklärung muss enthalten:

- „Developer information and a privacy point of contact“ (vorhanden)
- die Arten der Daten, die die App zugreift, erhebt, nutzt, teilt (vorhanden: keine)
- „**Secure data handling procedures** for personal and sensitive user data“ (**fehlt**)
- „The developer's data retention and deletion policy“ (vorhanden)
- „Clear labeling as a privacy policy“ (vorhanden)

„Apps that do not access any personal and sensitive user data must still submit a privacy policy.“

[Data safety](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en): „‚Collect‘ means
transmitting data from your app off a user’s device.“ Nur lokal Verarbeitetes „does not need to be disclosed“. „Even
developers with apps that do not collect any user data must complete this form and provide a link to their privacy
policy.“ → Formular ausfüllen, „keine Daten“. Dass die Sicherung durch das System nicht anzugeben ist, steht dort nicht
ausdrücklich (Einschätzung: die App überträgt nichts).

[Händlerstatus](https://support.google.com/googleplay/android-developer/answer/17594752?hl=en): „all active developer
accounts must declare whether they are a trader or non-trader […] by February 1, 2027“. Bei einem persönlichen Konto als
Händler: „a phone number and address will now be displayed“. In Play für Konto und Rivalburg erledigt (Stand 2.1.2027).

## 3. Apple

[Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

- 5.1.1(i): „All apps must include a link to their privacy policy in the App Store Connect metadata field and within the
  app“. Die Erklärung muss: „Identify what data, if any, the app/service collects […]“; „Confirm that any third party
  with whom an app shares user data […] will provide the same or equal protection“ (wir teilen keine); „Explain its data
  retention/deletion policies and describe how a user can revoke consent and/or request deletion“.
- 2.3.10: „don’t include names, icons, or imagery of other mobile platforms or alternative app marketplaces in your app
  or metadata“.

[App privacy details](https://developer.apple.com/app-store/app-privacy-details/): „‚Collect‘ refers to transmitting
data off the device in a way that allows you and/or your third-party partners to access it […]“. „Data that is processed
only on device is not ‚collected‘“. „If you collect data about your app from Apple frameworks or services, you should
indicate what data you collect […]. You are not responsible for disclosing data collected by Apple.“ → „Data Not
Collected“.

Statistiken und Absturzberichte gibt es nur mit Zustimmung des Nutzers:
[Analytics](https://developer.apple.com/app-store-connect/analytics/): „App usage and App Clip metrics only include data
from users who have agreed to share their diagnostics and usage information with app developers.“
[Crash reports](https://developer.apple.com/documentation/xcode/diagnosing-issues-using-crash-reports-and-device-logs):
„from customers who share diagnostic and usage information“.

[Händlerstatus DSA](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/):
Apple zeigt bei Händlern „an address, phone number, and email address“ auf der Produktseite in der EU.

### Privacy Manifest (nur ein Fund, nichts gebaut)

- [Required Reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api):
  „apps that don’t describe their use of required reason API in their privacy manifest file aren’t accepted by App Store
  Connect.“
- [SDK-Liste](https://developer.apple.com/support/third-party-SDK-requirements/) mit Pflicht zu Manifest und Signatur:
  darunter `Flutter`, `path_provider`, `shared_preferences_ios`.
- `shared_preferences_foundation` 2.5.4 und `path_provider_foundation` 2.4.4 bringen je ein `PrivacyInfo.xcprivacy`
  mit (ersteres nennt `UserDefaults`), ohne erhobene Daten und ohne Tracking.
- `flutter_app/ios/Runner` hat **kein** eigenes. Eigener Swift-Code nutzt keine dieser APIs (`AppDelegate.swift`), der
  Dart-Code fragt keine Dateizeiten ab. Manifest der Flutter-Engine: **ungeprüft** (keine iOS-Artefakte hier). Vor dem
  Einreichen auf einem Mac den „Privacy Report“ in Xcode ansehen.

## 4. Muss ein Store, Android oder Apple vorkommen?

| Angabe | Pflicht | Üblich | Kann weg |
|---|---|---|---|
| Verantwortlicher, Kontakt, Rechte, Beschwerde, Widerspruch | DSGVO, Google | | |
| Aufbewahrung und Löschung | DSGVO, Google, Apple | | |
| „App erhebt nichts“ | Apple („if any“), Google | | |
| Sicherer Umgang mit Daten | Google | | |
| Web-Version (GitHub, Google Fonts) | DSGVO | | |
| Store-Statistiken, Absturzberichte | DSGVO, soweit personenbezogen (Einschätzung) | | |
| Kauf über den Store, „keine Zahlungsdaten“ | | ja | ja |
| Sicherung durch das System | | ja | möglich, dann aber ist „bleibt auf dem Gerät“ irreführend |
| Name „Android“, „Google Play“, „Apple“ | nein | | ja, in der App |

Ein Text je Plattform brächte mehr Pflege und keinen Vorteil (Einschätzung).

## 5. Stimmt die Erklärung für iOS?

Der **heute auf `main` stehende** Text nicht: „Kauf über Google Play“ und „Google-Konto“ sind auf iOS falsch.

Der Text in PR #747, gegen den Code gehalten (nicht auf einem iOS-Gerät getestet):

| Aussage | Befund |
|---|---|
| Kein Konto, Werbung, Analyse, Tracking; keine Verbindung nötig | Kein Netzwerkzugriff in `flutter_app/lib` und `packages/*/lib`; iOS-Pods nur Flutter, path_provider, shared_preferences. |
| Spielstände und Einstellungen auf dem Gerät | Stimmt (Application Support und Preferences). |
| Sicherung durch das System | Stimmt: „The contents of the Library directory (with the exception of the Caches subdirectory) are backed up by iTunes and iCloud“ ([Apple](https://developer.apple.com/library/archive/documentation/FileManagement/Conceptual/FileSystemProgrammingGuide/FileSystemOverview/FileSystemOverview.html)). Auch auf einen Computer, der Text nennt nur das Konto und sagt „kann“. Androids Sicherung: **ungeprüft** an der Quelle. |
| Löschen im Spiel und durch Deinstallieren | Im Spiel stimmt. Deinstallieren: Einschätzung, nicht getestet. |
| „Spielaufzeichnung kommt nur dann in die Zwischenablage …“ | Stimmt, ist auf `main` aber unvollständig: eigene Karten lassen sich als Text kopieren und aus der Zwischenablage einfügen (beides auf Knopfdruck). |
| „Spielstände und Einstellungen“ | Auf `main` gibt es jetzt **eigene Karten** mit frei getipptem Namen (`map_library.dart`): fehlen. |
| „Der Store zeigt uns … wenn du das Teilen erlaubt hast“ | Passt zu Apples Angaben oben. |
| „Wie lange er diese Daten speichert, steht in seiner Erklärung“ | **Ungeprüft**, ob sie das tut. Umformulieren. |
| Web-Version | Betrifft nur Browser und die Seite `privacy.html`; in der iOS-App stört sie nicht. „Google Fonts“ ist kein Plattformname (Einschätzung). |

## Vorschlag (erst nach Go, dann mit neuer UX-Zustimmung)

Ein Text für alle, der Stand aus PR #747 mit diesen Änderungen:

1. Eigene Karten nennen (Speichern, Löschen, Sicherung) und die Zwischenablage für Spielaufzeichnung **und** Karten,
   nur auf Knopfdruck.
2. Ein Satz zum Umgang mit Daten, etwa: „Die App überträgt nichts; deine Daten liegen im Speicherbereich der App auf
   deinem Gerät.“
3. Letzten Satz bei „Kauf und Download“ ersetzen durch: „Soweit diese Angaben personenbezogen sind, nutzen wir sie, um
   Fehler zu beheben und die App zu verbessern (Art. 6 Abs. 1 lit. f DSGVO).“ Speicherdauer dazu und Widerspruchsrecht
   (heute nur auf die Web-Version bezogen) anpassen. Zweck und Dauer legt der Owner fest.
4. Web-Abschnitt: Angabe zum Angemessenheitsbeschluss ergänzen, nachdem die Zertifizierung von GitHub und Google
   nachgesehen ist.
5. Außerhalb des Textes (nur Funde): eigenes `PrivacyInfo.xcprivacy` prüfen; USt-IdNr.; iOS-Anzeigename ist noch
   „Flutter Sim City“ (`Info.plist`).
