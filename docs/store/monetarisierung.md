# Monetarisierung: Plan und Einrichtung in den Stores

Stand: 26. Dezember 2026. Google und Apple ändern Regeln und Menünamen: vor jedem Schritt die verlinkte Seite ansehen.
Was mit **offen** markiert ist, ließ sich an keiner offiziellen Seite belegen oder muss der Besitzer selbst
entscheiden. Nichts hier ist Rechts- oder Steuerberatung.

## Der Plan

Die Apps aus App Store und Google Play sind kostenlos und haben **einen** Einmalkauf, die Vollversion.

| | |
|---|---|
| Produkt-ID | `full_version` (in beiden Stores gleich, im Code `fullVersionProduct`) |
| Art | nicht verbrauchbar (Apple: Non-Consumable; Google: One-time product, Kaufoption „Buy“) |
| Preis | 2,99 € |
| Kein | Abo, Werbung, zweites Produkt |

| | Kostenlos | Vollversion |
|---|---|---|
| Kampagne | Kapitel 1 und 2 | alle zehn Kapitel |
| Freies Spiel | kleine Welt (48 × 48), nicht endlos, 1 Gegner, jede Schwierigkeit | große, endlose und eigene Welten, bis 8 Gegner |
| Szenarien, eigene Karten, Karteneditor | nein | ja |
| Spielstände | alles, was kostenlos gestartet werden kann | alle |

Ein Spielstand, der die Vollversion braucht, lädt ohne sie nicht, bleibt aber gespeichert.

**Die Web-Version und die Test-APK bleiben ganz frei** und zeigen keinen Kauf. Verkauft wird nur in Builds mit
`--dart-define=STORE_BUILD=true`; den setzen die Release-Workflows für App Bundle und iOS
([play-upload.md](play-upload.md)).

Wo es im Code steht:

| | |
|---|---|
| Was frei ist (die eine Stelle) | `flutter_app/lib/services/store/access.dart` |
| Kaufen, wiederherstellen, merken | `flutter_app/lib/services/store/full_version.dart`, `shop.dart` |
| Kauffenster und Schloss | `flutter_app/lib/screens/store/full_version_window.dart` |
| Tests | `flutter_app/test/store/` |

So verhält sich die App: Der Preis kommt immer aus dem Store. Jeder Kauf wird bestätigt (sonst erstattet Google ihn
nach drei Tagen). Ein wartender Kauf schaltet erst nach der Zahlung frei. Nach dem Kauf gilt er ohne Internet. Android
findet einen früheren Kauf bei einer Neuinstallation selbst, auf iOS geht es über „Kauf wiederherstellen“. Eine
Erstattung nimmt die App nicht zurück (sie prüft nicht gegen einen Server).

Auf iPhone und iPad braucht die App seit dem Kauf-Einbau mindestens iOS 15 (vorher 13): Die Kauf-Schnittstelle des
Plugins (StoreKit 2) gibt es erst ab dort. Jedes Gerät, das iOS 13 kann, kann auch auf iOS 15 aktualisieren.

## Google Play

Gebraucht: Browser mit dem Google-Konto des Entwicklerkontos.

1. **App als kostenlos anlegen** (Play Console → App erstellen → „Kostenlos“). Aus kostenlos wird nie kostenpflichtig
   ([Hilfe](https://support.google.com/googleplay/android-developer/answer/6334373)). Paketname `de.scheub.rivalburg`.
2. **Zahlungsprofil**: Play Console → Kontoverwaltung → Play-Apps-Berichte → Finanzberichte → „Händlerkonto
   einrichten“ ([Hilfe](https://support.google.com/googleplay/android-developer/answer/3092739)). Steuerangaben und
   Bankkonto ausfüllen.
3. **Erst ein App Bundle hochladen**, in den internen Test reicht ([play-upload.md](play-upload.md)). Vorher lässt
   sich kein Produkt anlegen ([Voraussetzungen](https://developer.android.com/google/play/billing/getting-ready)).
4. **Produkt anlegen**: Monetize with Play → Products → One-time products → „Create one-time product“
   ([Hilfe](https://support.google.com/googleplay/android-developer/answer/16430488)).
   - Product ID: `full_version` (lässt sich nie ändern oder neu vergeben).
   - Name und Beschreibung: siehe [unten](#name-und-beschreibung-des-kaufs).
   - Kaufoption: Purchase type **Buy**, Mehrfachkauf aus.
   - Verfügbarkeit: alle Länder. Preis 2,99 € setzen und für die anderen Länder umrechnen lassen; in der Vorschau
     prüfen, dass in Deutschland 2,99 € inklusive Steuer steht (**offen**, ob die Eingabe brutto ist).
   - **Activate**. Ein Entwurf kommt in der App nicht an.
5. **Lizenztester**: Kontoverwaltung → Play-Apps-Einstellungen → Monetarisierung → Lizenztests; die Test-Adressen
   eintragen ([Hilfe](https://support.google.com/googleplay/android-developer/answer/6062777)). Sie kaufen ohne
   Abbuchung.
6. **Testspuren**: Ein persönliches Konto, das nach dem 13.11.2023 angelegt wurde, braucht vor der Produktion einen
   geschlossenen Test mit mindestens 12 Testern, 14 Tage ununterbrochen
   ([Hilfe](https://support.google.com/googleplay/android-developer/answer/14151465)). Wer im internen Test ist,
   bekommt nicht zugleich den geschlossenen.
7. **Händlerstatus** (EU, DSA): **erledigt** (Stand 2.1.2027), nichts mehr fällig. Das Konto ist als Händler erklärt,
   die Angabe für Rivalburg ging mit der ersten Einreichung an Google
   (ändern ließe sie sich unter Kontodetails → About you, je App unter App-Inhalte)
   ([Hilfe](https://support.google.com/googleplay/android-developer/answer/17594752)). Ein Konto, das Geld einnimmt,
   zeigt Google mit voller Anschrift ([Hilfe](https://support.google.com/googleplay/android-developer/answer/13628312)).
8. **Gebühr**: in EU, Großbritannien und USA seit 30. Juni 2026 für die ersten 1 Mio. $ im Jahr 10 % Servicegebühr
   plus 5 % für Google Play Billing ([Hilfe](https://support.google.com/googleplay/android-developer/answer/16954621)).
   Dafür vorsorglich das 15-%-Programm annehmen: Verknüpfte Entwicklerkonten → Kontogruppe anlegen → „Review and
   enroll“ ([Hilfe](https://support.google.com/googleplay/android-developer/answer/10632485)); **offen**, ob der neue
   Satz die Anmeldung verlangt.
9. **App-Inhalte neu prüfen**: Datensicherheit und Berechtigungen ([play-store.md](play-store.md)); im Fragebogen zur
   Inhaltseinstufung die Frage nach digitalen Käufen, falls sie kommt, mit Ja beantworten.

## Apple App Store

Gebraucht: Browser mit der Apple-ID des Kontoinhabers („Account Holder“).

1. **Vertrag für bezahlte Apps**: App Store Connect → Business → Agreements → Paid Apps → annehmen
   ([Hilfe](https://developer.apple.com/help/app-store-connect/manage-agreements/sign-and-update-agreements)), dort
   auch Bankkonto
   ([Hilfe](https://developer.apple.com/help/app-store-connect/manage-banking-information/enter-banking-information))
   und Steuerformulare
   ([Hilfe](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information)). Er
   muss „Active“ sein, auch zum Testen.
2. **App kostenlos anlegen** (Preis 0), Bundle-ID der App.
3. **In-App-Kauf anlegen**: Apps → App → Monetization → In-App Purchases → „+“ → **Non-Consumable**
   ([Hilfe](https://developer.apple.com/help/app-store-connect/manage-in-app-purchases/create-consumable-or-non-consumable-in-app-purchases/)).
   - Reference Name `Full version`, Product ID `full_version`.
   - Name und Beschreibung: siehe [unten](#name-und-beschreibung-des-kaufs).
   - Preis: Price Schedule → Add Pricing → Basisland Deutschland → 2,99 €
     ([Hilfe](https://developer.apple.com/help/app-store-connect/manage-in-app-purchases/set-a-price-for-an-in-app-purchase)).
   - Verfügbarkeit: alle Länder. Steuerkategorie setzen.
   - Review-Screenshot: das Kauffenster („Vollversion“) von einem iPhone. Review-Notiz (englisch), z. B.:
     „Tap a locked entry (Scenarios) on the start screen to see the purchase window. Restore purchase is in the same
     window.“
4. **Mit der ersten App-Version zusammen einreichen**: beim In-App-Kauf „Add for Review“, die Version in dieselbe
   Einreichung legen
   ([Hilfe](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase)).
5. **Testen**: Users and Access → Sandbox → Testkonto mit einer noch nie benutzten E-Mail
   ([Hilfe](https://developer.apple.com/help/app-store-connect/test-in-app-purchases/create-a-sandbox-apple-account/)).
   Käufe in TestFlight kosten nichts.
6. **Small Business Program** beantragen (15 % statt 30 %, nicht automatisch;
   [Seite](https://developer.apple.com/app-store/small-business-program/)).
7. **Händlerstatus** (DSA) und App Privacy: [app-store.md](app-store.md).
8. In Xcode gehört „In-App Purchase“ zu einer expliziten App-ID von Haus aus
   ([Hilfe](https://developer.apple.com/help/account/identifiers/register-an-app-id/)). Meldet der Archiv-Build, dass
   das Profil die Fähigkeit nicht hat, unter Signing & Capabilities hinzufügen.

Richtlinien, die die App schon erfüllt: sichtbares Wiederherstellen (3.1.1), Datenschutzerklärung im Store und in der
App (5.1.1). Die Beschreibung muss sagen, was den Kauf braucht (2.3.2); das tun die [Store-Texte](listing/).

## Name und Beschreibung des Kaufs

Google: Name bis 55, Beschreibung bis 200 Zeichen. Apple: Anzeigename bis 30, Beschreibung bis 45 Zeichen.

| | Deutsch | Englisch |
|---|---|---|
| Name (beide Stores) | Vollversion | Full version |
| Beschreibung Google | Alle zehn Kampagnen-Kapitel, Szenarien, große und endlose Welten mit bis zu 8 Gegnern, eigene Karten. Einmal kaufen. | All ten campaign chapters, scenarios, large and endless worlds with up to 8 rivals, your own maps. Buy once. |
| Beschreibung Apple | Alle Kapitel, Szenarien und eigene Karten | All chapters, scenarios and your own maps |

## Ausprobieren vor dem Start

Mit einem Testkonto auf einem Gerät mit dem Store-Build:

- Schlösser sichtbar, Preis aus dem Store im Kauffenster.
- Kaufen, abbrechen: nichts ändert sich. Kaufen: alles offen, auch nach Neustart im Flugmodus.
- App deinstallieren, neu installieren: Android schaltet selbst frei, iOS über „Kauf wiederherstellen“.
- Google: mit der Testkarte „langsam, wird genehmigt“ kaufen: erst „wartet“, dann offen.
- Ein gesperrter Spielstand bleibt in der Liste.

## Offen

- Rechtliche Prüfung: Datenschutzerklärung, Händlerstatus (in Google Play erklärt; Apple: siehe
  [app-store.md](app-store.md)), Widerruf, Impressum.
- Steuern auf die Einnahmen (Besitzer, ggf. Steuerberatung).
- Was die Kaufbibliothek von Google selbst überträgt.
