# Rivalburg im Apple App Store: Datenschutz und Händlerstatus

Stand: 25. Dezember 2026. Apples Regeln ändern sich: vor dem Veröffentlichen die verlinkten Seiten ansehen. Hier steht
nur, was für App Store Connect zum Datenschutz und zum Händlerstatus zu tun ist, nicht der ganze Release.

## Privacy-Policy-URL

`https://christianscheub.github.io/Flutter_StrategyTown/privacy.html`, für jede App Pflicht: Apps → App → „App
Privacy“ → neben „Privacy Policy“ auf „Edit“
([Hilfe](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)).

Die Richtlinie 5.1.1(i) verlangt den Link auch in der App: dort steht die Erklärung unter ⓘ auf dem Startbildschirm.
Ändert sich eine Aussage, `translations.json` und `web/privacy.html` ändern.

## App Privacy: „keine Daten erhoben“

An derselben Stelle „Get Started“, die Frage nach der Datenerhebung mit **Nein** beantworten („Data Not Collected“) und
veröffentlichen („Publish“).

Warum: Apple zählt als „Erhebung“ nur, was das Gerät so verlässt, dass wir oder Dritte darauf zugreifen können; was nur
auf dem Gerät verarbeitet wird, muss nicht angegeben werden, Daten, die Apple selbst erhebt, auch nicht
([App privacy details](https://developer.apple.com/app-store/app-privacy-details/)). Der Code der App und von
`packages/` ruft selbst nichts im Netz auf; unter den iOS-Pods sind nur Flutter, `path_provider`,
`shared_preferences`, `audioplayers` (spielt die mitgelieferte Musik) und `in_app_purchase` (StoreKit). Den Kauf wickelt Apple ab, der Kaufstatus bleibt auf dem Gerät
(Anlegen: [monetarisierung.md](monetarisierung.md)). Wer selbst über Apple-Dienste Daten über die App erhebt, muss das angeben; die App ruft keine
solchen Dienste auf. Statistiken und Absturzberichte, die Apple im Store zeigt, nutzen wir, wie es die Erklärung unter
„Kauf, Download und Altersabfrage“ sagt.

Die Altersabfrage beim Start und was dafür im Apple-Konto zu tun ist: [altersabfrage.md](altersabfrage.md).

**Gilt nur, solange das so bleibt.** Kommt Online-Mehrspieler, eigene Absturzberichte, Analyse oder ein weiteres SDK
dazu, sind die Angaben und die Datenschutzerklärung neu zu prüfen.

## Händlerstatus (EU, Digital Services Act)

Angeben unter Business → Agreements → Compliance → „Digital Services Act“, je App unter App → General → „App
Compliance“ ([Hilfe](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/)).
Bei Händlern zeigt Apple auf der Produktseite in der EU Anschrift (oder Postfach), Telefonnummer und E-Mail-Adresse. Ob
du Händler bist, entscheidest du selbst.

## Review-Notizen: Entwicklermodus (Richtlinie 2.3.1)

Die App hat eine versteckte Funktion. Apple erlaubt das nur, wenn sie in den Review-Notizen der Version steht (App
Store Connect → Version → „App Review Information“ → „Notes“), sonst droht Ablehnung. Vorschlag:

„Developer mode: on the start screen tap ⓘ, open ‘Legal notice’ and tap ‘English’ ten times. ‘Dev Mode’ appears on the
start screen; in a game, ‘More’ then also shows the recording of the game and the player management. Ten more taps turn
it off. It unlocks no paid content.“

## Offen: Namen anderer Plattformen (Richtlinie 2.3.10)

Die Seite „Open-Source-Lizenzen“ zeigt die Namen aller Pakete, auch `path_provider_android` und
`shared_preferences_android`, samt ihren Lizenztexten. Das sind Lizenzangaben, keine Werbung für eine Plattform; ob die
Prüfung daran Anstoß nimmt, ist nicht belegt.
