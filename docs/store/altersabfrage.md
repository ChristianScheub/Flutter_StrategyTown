# Altersabfrage beim Start (Kalifornien, Texas)

Stand: 28. Dezember 2026. Keine Rechtsberatung. Regeln und APIs ändern sich: vor dem Veröffentlichen die Quellen ansehen.

## Worum es geht

Kaliforniens Digital Age Assurance Act (AB 1043, geändert durch AB 1856) gilt ab dem 1.1.2027. Apps müssen beim
Herunterladen und Starten beim App-Store oder Betriebssystem das Alterssignal anfragen; für schon installierte Apps
gilt nach Zusammenfassungen eine Frist bis zum 1.7.2027.

**Nicht am Gesetzestext geprüft:** die Gesetzesseite (leginfo.legislature.ca.gov) war beim Bauen gesperrt. Grundlage
sind die amtliche Ausschussanalyse zu AB 1856 (Fassung 21.8.2026), Apples und Googles Entwicklerseiten und
Zusammenfassungen.

### Texas

Der App Store Accountability Act (SB 2420, Business and Commerce Code Kapitel 121) wird seit Juni 2026 angewendet:
ein Untergericht hatte ihn im Dezember 2025 gestoppt, das Berufungsgericht (5th Circuit) hat den Stopp ausgesetzt, und
der Supreme Court hat das laut Berichten nicht aufgehoben. **Die Berufung läuft noch**, ein Urteil in der Sache war
nicht zu finden. Vor der Veröffentlichung den Stand nachsehen.

Von Entwicklern verlangt das Gesetz:

| Pflicht | Stand bei uns |
|---|---|
| App und jeden In-App-Kauf einer Altersstufe zuordnen (unter 13, 13–15, 16–17, ab 18) und sie mit den Gründen dem Store melden (§ 121.052) | von Hand in den Stores, siehe unten |
| „Wesentliche Änderungen“ vorher den Stores melden (§ 121.053) | erst möglich, wenn die App sperren kann (neuer Code), siehe unten |
| Mit den Angaben des Stores Altersgruppe und bei Minderjährigen die Zustimmung der Eltern prüfen (§ 121.054) | die App fragt das Signal ab und verwirft es; **ob das reicht, ist rechtlich zu prüfen** |
| Die Daten nur dafür nutzen und danach löschen (§ 121.055) | nach unserem Verständnis erfüllt: sie werden verworfen |

Die App sperrt nichts. Warum, steht im nächsten Abschnitt.

Auch hier ist der **Gesetzestext nicht geprüft** (capitol.texas.gov war gesperrt); Grundlage sind Auszüge aus
Entwurfsfassungen und Analysen sowie Apples und Googles Seiten.

### Warum die App ohne Zustimmung nichts sperrt

Entschieden am 28.12.2026 (Vorgabe: tun, was der Gesetzgeber will). Nach den Seiten von Apple und Google und der
Bibliothek 0.0.6 **erfährt eine App über die Altersschnittstellen nicht, dass die Zustimmung zum Download oder Spielen
fehlt oder widerrufen ist**: dafür gibt es auf keiner Plattform ein Feld. Das setzen die Stores durch. Beim Kauf meldet
die Kaufschnittstelle nur „ausstehend“, ohne Grund.

| Zustand | Was die App erfährt | Wer handelt |
|---|---|---|
| Zustimmung zum Download fehlt | nichts | der Store, wo ein Gesetz sie verlangt (Apple in Texas: Konten ab dem 4.6.2026) |
| Kauf wartet auf Zustimmung (etwa „Ask to Buy“) | Kauf „ausstehend“, wie bei einer noch offenen Zahlung | die App schaltet bis zur Freigabe nichts frei (heute schon so) |
| Widerruf, Apple | nur eine Server-Nachricht (`RESCIND_CONSENT`); wir haben keinen Server | Apple verhindert den Start der App |
| Widerruf, Google | nichts in der Antwort; die Play Console listet betroffene `installId`s für Server | Play/Family Link: die Person kann die App nicht mehr nutzen |
| Google `VERIFICATION_REQUIRED` oder `NOT_SHARED`, Apple `declinedSharing` | Alter unbekannt | niemand: Unbekanntes sperrt nicht |
| Alter geteilt | Altersbereich und etwa, wie er festgestellt wurde, aber keine Zustimmung | niemand: die Inhalte hängen nicht vom Alter ab |
| Wesentliche Änderung nicht zugestimmt (Google `significantChangeStatus` `PENDING`/`DECLINED`; Apple: nur über eine Anfrage der App) | erst nach einer gemeldeten Änderung | **die App** (heute nicht gebaut, siehe unten unter „Was du selbst tun musst“) |

Quellen: Google [Antworten der API](https://developer.android.com/google/play/age-signals/understand-age-signals-responses),
[Anfrage](https://developer.android.com/google/play/age-signals/request-age-signals),
[Widerruf](https://developer.android.com/google/play/age-signals/revoked-app-approval),
[Play-Console-Hilfe](https://support.google.com/googleplay/android-developer/answer/16569691); Apple
[Age assurance](https://developer.apple.com/support/age-assurance/),
[Antwort der API](https://developer.apple.com/documentation/declaredagerange/agerangeservice/response). Nicht an einem
Gerät geprüft. Ob es für § 121.054 genügt, sich so auf den Store zu verlassen, ist rechtlich zu prüfen (unten).

## Was die App tut

Nur die Store-Builds (`STORE_BUILD=true`) auf Android und iOS fragen, einmal je Start nach dem ersten Bild. Die
Antwort wird im nativen Teil verworfen: nichts wird gespeichert, geloggt, gesendet oder benutzt, und nichts wartet
darauf. Web-Version und Test-APK fragen nicht.

- Android (`AgeSignal.kt`, Play Age Signals 0.0.6): nur wenn Google meldet, dass das Teilen für dieses Konto
  verpflichtend ist. Dann erscheint kein Fenster.
- iOS (`AgeSignal.swift`, Declared Age Range): nur ab iOS 26.2 und wenn das System meldet, dass für die Person
  Altersregeln gelten. Dann kann Apples Fenster erscheinen. Für Kalifornien nennt Apple iOS 27.3, für Texas iOS 27.4.

„Verpflichtend“ und „Altersregeln gelten“ treffen auch auf andere Orte mit solchen Gesetzen zu (etwa Brasilien);
dort fragt die App also auch.

## Was du selbst tun musst

> **Vor der ersten „wesentlichen Änderung“** muss die App die Antwort auswerten, den geänderten Teil ohne Zustimmung
> der Eltern sperren und das mit einer UX-Runde gebaut haben. Heute tut sie das nicht. **Bis dieser Code veröffentlicht
> ist, weder die Änderung veröffentlichen noch sie bei Google melden** (Play Console → **Age signals**). Bei Apple gibt
> es kein Formular: dort fragt die App selbst nach der Zustimmung.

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

### Texas: Altersstufen und Änderungen

1. **Altersstufe der App:** die Fragebögen ausfüllen und aktuell halten (App Store Connect: Altersfreigabe der App;
   Play Console: Inhaltseinstufung). Eine geänderte Stufe gilt selbst als wesentliche Änderung.
2. **Altersstufe des Kaufs** `full_version`: Google sagt, manche Gesetze verlangen eine Stufe je In-App-Produkt; sie
   wird in der Play Console oder über die Publishing API gesetzt
   ([Hilfe](https://support.google.com/googleplay/android-developer/answer/16569691)). In Apples Seiten war dafür keine
   eigene Einstellung zu finden: beim Anlegen des Kaufs nachsehen. Die Vollversion schaltet nur Spielinhalte frei;
   naheliegend ist dieselbe Stufe wie die der App.
3. **Wesentliche Änderungen** (zuerst den Kasten oben lesen) nach der ersten Veröffentlichung vorher melden: etwa neue Datenerhebung, geänderte
   Datenschutzerklärung oder Bedingungen, neue Altersstufe, Werbung oder neue Käufe. Beide Stores erwarten, dass die
   App den geänderten Teil für Minderjährige sperrt, bis die Eltern zugestimmt haben. **Dafür braucht sie vorher neuen
   Code** (heute wertet sie keine Antwort aus).
   - Google: Play Console → Seite [Age signals](https://play.google.com/console/developers/app/age-signals)
     ([Anleitung](https://developer.android.com/google/play/age-signals/notify-significant-changes)).
   - Apple: kein Formular; die App muss die Zustimmung selbst über die
     [Significant Change API](https://developer.apple.com/support/age-assurance/) anfragen.

### Rechtlich prüfen (bitte mit Rechtsberatung)

- Nach Gesetz und Ausschussanalyse gilt ein Entwickler, der das Signal erhält, als **in Kenntnis des Alters**, auch
  wenn er es verwirft. Daraus können Pflichten nach anderen Gesetzen folgen (etwa zum Datenschutz bei Kindern, COPPA
  und CCPA), sobald die App Daten verarbeitet. Heute verarbeitet sie keine außerhalb des Geräts.
- Texas, § 121.054: ob „abfragen und verwerfen“ und das Verlassen auf den Store als Prüfen von Alter und Zustimmung
  genügt. Verstöße gelten nach Berichten als irreführende Geschäftspraxis mit Bußgeldern.
- Am Originaltext: die Frist für bestehende Installationen, die Bußgelder und ob eine App wie diese ausgenommen ist.

## Quellen

- [Play Age Signals](https://developer.android.com/google/play/age-signals/overview),
  [Angaben je Region](https://developer.android.com/distribute/age-appropriate-experiences/regional-protections)
- [Apple: Declared Age Range](https://developer.apple.com/documentation/declaredagerange),
  [Age assurance](https://developer.apple.com/support/age-assurance/)
- [Ausschussanalyse AB 1856](https://billtexts.s3.amazonaws.com/ca/ca-analysishttps-leginfo-legislature-ca-gov-faces-billAnalysisClient-xhtml-bill-id-202520260AB1856-ca-analysis-405548.pdf)
- Stand des Verfahrens in Texas:
  [CCIA v. Paxton beim Supreme Court](https://www.scotusblog.com/cases/computer-communications-industry-association-v-paxton/);
  [Analyse zu SB 2420](https://capitol.texas.gov/tlodocs/89R/analysis/html/SB02420F.htm) (beide nur als Suchtreffer
  gesehen)
