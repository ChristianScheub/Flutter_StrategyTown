# Altersabfrage beim Start (Kalifornien)

Stand: 28. Dezember 2026. Keine Rechtsberatung. Regeln und APIs ändern sich: vor dem Veröffentlichen die Quellen ansehen.

## Worum es geht

Kaliforniens Digital Age Assurance Act (AB 1043, geändert durch AB 1856) gilt ab dem 1.1.2027. Apps müssen beim
Herunterladen und Starten beim App-Store oder Betriebssystem das Alterssignal anfragen; für schon installierte Apps
gilt nach Zusammenfassungen eine Frist bis zum 1.7.2027.

**Nicht am Gesetzestext geprüft:** die Gesetzesseite (leginfo.legislature.ca.gov) war beim Bauen gesperrt. Grundlage
sind die amtliche Ausschussanalyse zu AB 1856 (Fassung 21.8.2026), Apples und Googles Entwicklerseiten und
Zusammenfassungen.

## Was die App tut

Nur die Store-Builds (`STORE_BUILD=true`) auf Android und iOS fragen, einmal je Start nach dem ersten Bild. Die
Antwort wird im nativen Teil verworfen: nichts wird gespeichert, geloggt, gesendet oder benutzt, und nichts wartet
darauf. Web-Version und Test-APK fragen nicht.

- Android (`AgeSignal.kt`, Play Age Signals 0.0.6): nur wenn Google meldet, dass das Teilen für dieses Konto
  verpflichtend ist. Dann erscheint kein Fenster.
- iOS (`AgeSignal.swift`, Declared Age Range): nur ab iOS 26.2 und wenn das System meldet, dass für die Person
  Altersregeln gelten. Dann kann Apples Fenster erscheinen. Für Kalifornien nennt Apple iOS 27.3.

„Verpflichtend“ und „Altersregeln gelten“ treffen auch auf andere Orte mit solchen Gesetzen zu (etwa Texas oder
Brasilien); dort fragt die App also auch.

## Was du selbst tun musst

### Apple

1. **Vor dem nächsten signierten Build:** im Apple-Developer-Konto unter Certificates, Identifiers & Profiles →
   Identifiers → `de.scheub.rivalburg` die Capability **Declared Age Range** aktivieren. Danach das
   Provisioning-Profil neu erzeugen und das Secret `IOS_PROVISIONING_PROFILE_BASE64` ersetzen
   ([ios-upload.md](ios-upload.md)). Ohne das passt die Berechtigung in `ios/Runner/Runner.entitlements` nicht zum
   Profil, und der signierte Build schlägt fehl.
2. App Store Connect → App Privacy: bleibt „Data Not Collected“. Die Antwort verlässt das Gerät nicht.
3. In die Review-Notizen: „At start the app asks for the declared age range only if the system says age assurance
   applies to the person; the answer is discarded.“
4. Auf einem Gerät oder mit [Apples Sandbox](https://developer.apple.com/support/age-assurance/) prüfen: Das Fenster
   erscheint, nach „Nicht teilen“ ist der Startbildschirm bedienbar, und beim nächsten Start wird nicht erneut
   gedrängt. Ob Apple nach einem Nein noch einmal fragt, entscheidet das System; die App merkt sich nichts.

### Google

1. Play Console → App-Inhalte → Datensicherheit: bleibt „Nein“. Die Antwort verlässt das Gerät nicht, und laut Google
   erhebt die Bibliothek selbst keine Daten.
2. Die Nutzungsbedingungen der Play Age Signals API erlauben die Daten nur zur Gesetzeserfüllung, nicht für Werbung,
   Profile oder Analyse. Das hält die App ein, weil sie sie nicht liest.
3. Prüfen lässt sich die API nur mit einer über Play installierten App (interne Testspur); ein selbst installierter
   Build bekommt keine Antwort. Die Bibliothek ist als Beta gekennzeichnet.

### Rechtlich prüfen (bitte mit Rechtsberatung)

- Nach Gesetz und Ausschussanalyse gilt ein Entwickler, der das Signal erhält, als **in Kenntnis des Alters**, auch
  wenn er es verwirft. Daraus können Pflichten nach anderen Gesetzen folgen (etwa zum Datenschutz bei Kindern, COPPA
  und CCPA), sobald die App Daten verarbeitet. Heute verarbeitet sie keine außerhalb des Geräts.
- Am Originaltext: die Frist für bestehende Installationen, die Bußgelder und ob eine App wie diese ausgenommen ist.

## Quellen

- [Play Age Signals](https://developer.android.com/google/play/age-signals/overview),
  [Angaben je Region](https://developer.android.com/distribute/age-appropriate-experiences/regional-protections)
- [Apple: Declared Age Range](https://developer.apple.com/documentation/declaredagerange),
  [Age assurance](https://developer.apple.com/support/age-assurance/)
- [Ausschussanalyse AB 1856](https://billtexts.s3.amazonaws.com/ca/ca-analysishttps-leginfo-legislature-ca-gov-faces-billAnalysisClient-xhtml-bill-id-202520260AB1856-ca-analysis-405548.pdf)
