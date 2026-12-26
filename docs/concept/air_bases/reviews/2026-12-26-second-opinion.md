# Second opinion (2026-12-26)

A second AI reviewer who read the concept against the code and changed nothing; reproduced in German as received, without the model name.
What was done with each finding: section 18 of [the concept](../ConceptAirBases.md).

---

**Zweitmeinung Luftwaffen-Konzept** (nur gelesen, nichts simuliert)

Die Heimatbasis ist die richtige Richtung. Die Abwehr funktioniert mit den heutigen Engine-Werten aber nicht.

**Kritisch**

**1. Reparatur entwertet die Abwehr.** Auf dem Flugplatz heilt heute jeder Flieger am Rundenende voll (`air_rules.dart:93-107`). Das Konzept nennt nur die Trägerheilung (25 %). Da künftig alle heimkehren, ist jeder nicht tödliche Treffer nächste Runde weg.
- Flak Stufe 1 macht 18 Schaden (`flak_tower.dart:16`), Bomber haben 90 bis 140 LP.
- Rundenend-Flak auf geparkte Flieger verpufft: Sie schießt vor der Heilung (`turn_service.dart:108-111`).
- Auch die „halben LP“ des Notflugs sind sofort geheilt.
- *Fix:* Flugplatz 25 bis 35 %, Träger 10 bis 15 %. Keine Heilung in Runden mit Einsatz oder Notflug.

**2. Erstschlag auf Flugplätze.** Ein Flugplatz hat 100 LP auf Stufe 1 (`building.dart:348`). Ein Schwerer Bomber macht 14×8 = 112 Schaden und zerstört ihn mit einem Treffer. Nahkämpfer erobern ihn mit einem Schritt (`movement_rules.dart`, Ende von `moveUnit`).
- *Beispiel WW2-7:* Deine Bomber fliegen ab (7,12) mit Radius 10+2. Beide Feindplätze liegen 10 Felder entfernt. Je drei Bomber (3×48 = 144) reichen, bevor die Abwehr abzieht: Etappe 1 wäre in Runde 1 machbar. Heute begrenzen das 6 Aktionen.
- *Fix:* Bomben setzen den Platz bei 0 LP „außer Betrieb“ (Flieger bleiben, starten nicht, reparierbar), oder deutlich mehr LP.

**3. Reichweite springt.** Der heutige Treibstoff ist eine Grenze, das Tempo setzen die Aktionen. Der Tarnkappenbomber schafft heute 7 Felder pro Runde, künftig 18 bis 23, beim Verlegen bis 46. Flugplätze haben zudem keine Obergrenze: 20 Bomber stehen sicher hinten und treffen gemeinsam.
- *Fix:* neue Radien je Typ, Kapazität je Flugplatzstufe.

**4. Mobile Luftabwehr fehlt.** „Flak“ und „Stellung“ sind nicht definiert. Mobile Flak, Flakkreuzer und SAM-Werfer sind Einheiten (`unit_spec.dart:210, 236, 336`) und schießen nur im eigenen Zug. Dann ist kein Flieger mehr in der Luft. Ohne Abfangregel sind sie fast nutzlos, in Modern 5 und 9 aber die Luftabwehr des Gegners.
- *Fix:* Alle Einheiten mit `hitsAir` fangen im Umkreis ihrer Reichweite einmal pro Runde ab.

**Hoch**

**5. Jägerregeln haben Lücken.** Offen ist:
- Verteidigt ein schon geflogener Jäger noch? Wie groß ist der Schutz „zu Hause“?
- Schießt der Begleitschutz zurück? Laut Text ist er nur Kugelfang, der Abfangjäger riskiert nichts.
- Welches Flugzeug trifft es? Das muss für den Determinismus feststehen.
- *Fix:* Heimschutz mit Umkreis 3, nur ohne Einsatz in dieser Runde. Begleitjäger schlagen zurück. Feste Zielreihenfolge.

**6. Die Vorschau verrät Verdecktes.** Zeigt sie alle Verluste, enthüllt sie Flak im Nebel, Patrouillen und Tarnkappenjäger. Dasselbe gilt für die Zahl an feindlichen Basen.
- *Fix:* nur Bekanntes zeigen, plus „Unbekannte Abwehr möglich“. Ziele nur bei Sicht oder erinnertem Gebäude.

**7. Basisverlust hat viele Wege.** Neben Zerstörung und Eroberung: Stadtfall (`city_fall.dart:105`), Reichsübergabe und Rückfall der Hauptstadt (`capital_rules.dart:301, 347`), Turmbeschuss (`defensive_tower.dart:279`), Abriss (`build_rules.dart:657`). `onBuildingLost` ist ein guter Haken, behandelt aber nur Silos. Offen: Reichweite des Notflugs, volle Träger, Sperrgebiet.
- *Fix:* eine zentrale Regel, Notflug höchstens Verlegeradius, feste Reihenfolge nach Flieger-ID.

**8. Kampagne ist unterschätzt.** „Umsetzen automatisch“ gilt nur für Startflieger.
- Auslöser setzen Flieger an den Kartenrand: Modern 6 (`m06.dart:50`), WW2-8 (`e08.dart:62`).
- In Modern 5 zählen auch Kampfdrohnen als „eyes“ (`m05.dart:25`), sie haben im Konzept aber keinen Aufklärungsauftrag. Die Stadt ist neutral, Entscheidung 7 könnte den Überflug sperren.

**9. Transporter auf dem Träger ist doppelte Fracht.** Bewegung zieht nur eine Ebene mit (`movement_rules.dart`, `withCargo`). Stationierte Flieger dürfen nicht als Fracht gelten, sonst sind sie unangreifbar (`combat_rules.dart`, `targetAt`). Mock 7 zeigt 4 Springer auf einem Feld, `canLandOn` erlaubt nur einen (`naval_rules.dart`).
- *Fix:* eigenes Basisfeld, Verteilung auf Nachbarfelder in der Vorschau zeigen.

**Mittel**

**10. Vergessener Aufwand.**
- Auto-Erkunden steuert heute Flieger (`auto_explore_service.dart:130, 193`).
- Neue Befehle brauchen Codec, Recorder und Executor.
- Basis, Patrouille, Aufklärung und „Flak hat geschossen“ müssen in den Spielstand.
- KI: nicht nur `air_module.dart` (737 Zeilen), auch covert, fleet und explore.
- Alte Spielstände: volle Träger, beladene Transporter unterwegs.

**11. Handy.** Der Spieler sieht nicht, warum gegnerische Flieger kamen oder verschwanden.
- *Fix:* Rundenbericht („2 Bomber abgefangen“), Markierung aktiver Patrouillen, Knopf „nächster bereiter Flieger“.

**Entscheidungen, die ich anders träfe**
- **2:** neue Werte je Typ statt Treibstoff (siehe 3).
- **3:** ein Schuss je Stellung ist gut, aber mobile Abwehr zählt mit und höhere Stufen schießen öfter. Sonst schluckt eine Drohne für 65 Nahrung jede Flak.
- **4:** ja, mit der Einschränkung aus 5.
- **5:** Notflug ja, aber mit begrenzter Reichweite und ohne Sofortheilung.
- **6:** weniger als 25 %, abhängig von 1.
- **8:** Absprung im Radius, aber nur auf sichtbare Felder. Springer handeln erst nächste Runde.
- **1, 7, 9:** Zustimmung.

**Nicht geprüft:** Zahlen 19/147/133, Conflict-of-Nations-Quellen, Balance per Simulation, Laufzeit, Testbots, Overflow in anderen Sprachen, ob der Modern-5-Überflug wirklich gesperrt ist.

**Urteil: mit Auflagen** – Punkte 1 bis 6 vor dem ersten Code im Konzept klären.
