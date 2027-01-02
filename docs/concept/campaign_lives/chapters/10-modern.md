# Chapter 10: Elin Varga (an invented commander of today)

> Built (`packages/game_scenarios/lib/src/campaign/modern/`); the mission sections describe what is there. Everything in this chapter is invented: people, states, sea
> and port. Research: `../research/10-modern.md` (history session).

## Life and narrative arc

From a lieutenant in a night attack to commander of a combined task force, Elin Varga learns that seeing everything is
not knowing enough, and that holding fire is a decision. Arc: first fire (1-2), drones and hidden hunters (3-4), the
mistake she stops (5), blind and boxed in (6-7), behind the lines (8), command after a loss (9), the port (10). Voices:
her deputy Commander Rhys Calder (old school, becomes loyal), a drone operator who carries the strain, the carrier
captain, Mira of a civilian aid group. Opponent who returns from mission 2 on: Admiral Marten Korr, who holds that
whoever controls the sea may starve a port: a man with reasons, not a monster. Tone: tense, competent, near future but
plausible; no cheering at strikes. The war is defensive; it ends with a ceasefire that protects people. Restraint is a
theme in missions 5 and 10, not the chapter's game: the rest is hard fighting.

World: the Lantern Sea; her side is the Ambry Coast Defence, the other side the Sovren League; the besieged city is
Port Ambry. No real flags, borders, languages or leaders, no stand-ins for real events.

## Invented, and what the game simplifies

There is no recorded history here.

| Plausible background | What the game does |
|---|---|
| A carrier group is a carrier with its air wing and escorts. | The carrier is a moving airfield with 5 seats. |
| Stealth is harder to detect, not invisible. | Stealth units are seen at short range or by detectors; goals use areas, never "stay unseen". |
| Unknown contacts must be identified before a strike. | In mission 5 civilians stay at peace; striking them means declaring war and loses the mission. |
| Drones and autonomy change war; how much human control is enough is disputed. | The characters disagree; the player decides every strike. |

No mission asks for chemical, biological or nuclear weapons, no missile is aimed at a city, no civilian is a target, no
emblem of the red cross is used.

## Chapter card, epilogue and names

| Key | English | German |
|---|---|---|
| chapter title | Elin Varga | Elin Varga |
| chapter card | Present day, on the Lantern Sea. The first wave of drone boats comes at night, and a young lieutenant is the only officer awake. Her name is Elin Varga. | Heute, am Laternenmeer. Die erste Welle der Drohnenboote kommt in der Nacht, und nur eine junge Leutnantin ist wach. Sie heißt Elin Varga. |
| epilogue | The port is open and the guns are quiet. Years later Elin Varga teaches young officers. She begins with the night she called off a strike. | Der Hafen ist offen, und die Waffen schweigen. Jahre später unterrichtet Elin Varga junge Offiziere. Sie beginnt mit der Nacht, in der sie einen Angriff abbrach. |

Faction names stay English. Mission ids: `varga_01b` (rebuilt, formerly `varga_01`) and `varga_02` to `varga_10`, texts under `campaign:<id>`.

## Era, research and rules for all ten missions

Era VI (the Digital Age), started directly. Unless a mission says otherwise the player knows: the whole tree the
mission's units need: drones, autonomous vessels, drone swarms, stealth, special forces, airborne radar, naval
aviation, amphibious warfare, rotorcraft, sonar networks, missile defence, integrated air defence, composite hulls,
naval guidance, main battle tank. Nothing is locked: era VI is the last. Nuclear weapons stay out of reach by their price
(research, project building, 4000 food a warhead against these stocks); the player starts without that research.

One-off signals (someone is across, a tower falls) are triggers that later orders read with `Fired`. A `Spawn` near the player's city lands farther than one turn's march from it.
Every mission places a library for the player. Every mission with aircraft or drones places an airfield (or a carrier),
or they are damaged each round out of fuel. Computer sides know the same technologies as the player; their planes
are not used. Ships of the computer are placed from round 1 or come by `Spawn` with a warning. There are no bridge or road tiles. Food is the player's start stock
for the whole round limit. Missions 3, 9 and 10 give a city with barracks, library, airfield, farms and 600 of each
other resource (9 and 10 also a harbour). Civilians are unarmed units (farmers, fishing boats).

## The ten missions

Sizes are fighting units (allies counted on their side).

### 1. Night Raid / Nächtlicher Überfall

**Station:** lieutenant: the first fire.

**Briefing**

- EN: Admiral Korr, who rules the sea, sends drone boats out of the dark at your outpost. Hold them off with your destroyers, hunt the submarine that follows, and keep the radar standing. Watch your back: a raiding party may land.
- DE: Admiral Korr, der die See beherrscht, schickt Drohnenboote auf deinen Vorposten. Halte sie mit den Zerstörern auf, jage das U-Boot, das folgt, und halte das Radar. Achte auf deinen Rücken: Ein Überfalltrupp kann landen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| boats | Destroy the drone boats | Vernichte die Drohnenboote |
| sub | Sink the submarine | Versenke das U-Boot |
| sub | Beat the raiding party | Schlage den Überfalltrupp |

**Defeat:** Your radar tower is destroyed; Your commander falls; or round 45 ends.

**The turn:** When the drone boats are gone the submarine that lay out at sea comes in, and two rounds later a raiding party lands behind the base (`Spawn` with warning) and storms it. Both have to be beaten.

**Map:** An outpost with a tower, land behind it to the western shore where the raiding party lands, open sea to the east.

| Side | Order in the script | Troops |
|---|---|---|
| You (17) | — | 1 commander, 3 destroyers, 1 warship, 2 attack helicopters, 8 marines, 2 SAM launchers; library, airfield, tower, harbour |
| Drone boats (9) | assault: 5 from round 1, 4 by `Spawn` (notice in round 2) | 9 sea drones |
| Submarine (1) | placed at sea: `Hold`, then assault when the boats are gone | 1 submarine |
| Raiding party (6) | assault: `Spawn` at the western edge | 6 marines |

**Round limit:** 45 · **Food:** 5000 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose at most 2 of your marines | Verliere höchstens 2 eigene Marineinfanteristen |
| Win by round 24 | Siege bis Runde 24 |

**Hint**: EN: Helicopters strike the boats; destroyers hunt submarines. / DE: Hubschrauber jagen die Boote; Zerstörer jagen U-Boote.

**New building blocks:** `Spawn`
### 2. The Radar Island / Die Radarinsel

**Station:** first command of a landing group: Korr first appears.

**Briefing**

- EN: Korr's radar station watches the whole sea. Land by boat and take it, then sink the fleet that turns for the island.
- DE: Korrs Radarstation überwacht die ganze See. Lande mit Booten und nimm sie ein, dann versenke die Flotte, die auf die Insel zuhält.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| radar | Take the radar station | Nimm die Radarstation ein |
| fleet | Destroy his fleet | Vernichte seine Flotte |

**Defeat:** Fewer than 8 units are left; Your commander falls; or round 60 ends.

**The turn:** With the station taken, Korr's fleet turns for the island (`Spawn` with warning).

**The enemy:** The garrison counter-attacks troops near the station; shot at from further off, it falls back around it. A ship with no way to its nearest targets sails to water it can shoot one from.

**Map:** An island with flak and the radar station, your coast in the west, the carrier in the strait. Once 3 of your land fighters stand on the island, your engineers lay an airfield (level 6) at its western end (16,11) (`Lay`), so the aircraft reach the station and later the fleet.

| Side | Order in the script | Troops |
|---|---|---|
| You (28) | — | 1 commander, 14 marines, 3 main battle tanks, 1 carrier, 2 destroyers, 3 cruisers, 2 scout boats, 2 attack helicopters, 2 stealth fighters; library, airfield |
| Island garrison (16) | guard: `Assault` while your troops are near the station, else hold | 12 motorised infantry, 2 SAM launchers, 2 mobile flak |
| Korr's fleet (9) | assault: `Spawn` when the station is taken | 2 warships, 1 submarine, 6 sea drones |

**Round limit:** 60 · **Food:** 8000

**Bonus stars**

| English | German |
|---|---|
| Lose at most 8 units | Verliere höchstens 8 Einheiten |
| Win by round 40 | Siege bis Runde 40 |

**Hint**: EN: Silence the flak before your aircraft come in. / DE: Schalte die Flak aus, ehe deine Flugzeuge kommen.

**New building blocks:** `Spawn`
### 3. Eyes and Swarms / Augen und Schwärme

**Station:** drone command: the first city mission.

**Briefing**

- EN: Two armoured columns are coming down the valleys toward your city. Find them with your drones and strike with swarms, but beware of their air defences. Guard your commander against raiders.
- DE: Zwei Panzerkolonnen kommen durch die Täler auf deine Stadt zu. Finde sie mit den Drohnen und triff sie mit Schwärmen, aber hüte dich vor ihrer Flak. Schütze deinen Feldherrn vor Überfällen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| columns | Destroy the two armoured columns | Vernichte die beiden Panzerkolonnen |
| breakout | Destroy the third column | Vernichte die dritte Kolonne |

**Defeat:** Your city is taken; Your commander falls; or round 55 ends.

**The turn:** When both columns are beaten, a third one breaks out with mobile flak and howitzers, and a raiding party comes down the western edge for the headquarters (`Spawn` with warning).

**Map:** A city in the west with two airfields well forward of it, at (10,12) and (10,15), two mountain ridges, three valleys.

| Side | Order in the script | Troops |
|---|---|---|
| You (35, and 4 recon drones) | — | 1 commander, 4 recon drones, 8 combat drones, 8 drone swarms, 10 motorised infantry, 4 main battle tanks, 4 anti-tank guns; city, barracks, library, airfield, 3 farms |
| First column (9) | assault from round 1 | 5 main battle tanks, 4 motorised infantry |
| Second column (11) | assault: `Spawn` (notice in round 4) | 5 main battle tanks, 4 motorised infantry, 2 mobile flak |
| Third column (11) | assault: `Spawn` when both columns are beaten | 3 main battle tanks, 4 motorised infantry, 2 mobile flak, 2 howitzers |
| Raiding party (6) | assault: `Spawn` two rounds later | 6 motorised infantry |

**Round limit:** 55 · **Food:** 6000 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose at most 8 drones | Verliere höchstens 8 Drohnen |
| Win by round 40 | Siege bis Runde 40 |

**Hint**: EN: Destroy the flak with your ground troops first. / DE: Zerstöre die Flak zuerst mit deinen Bodentruppen.

**New building blocks:** `Spawn`
### 4. Silent Depths / Stille Tiefen

**Station:** commander of an escort group.

**Briefing**

- EN: Korr's submarines hunt your supply ships. Find them with your sonar and sink them, and be quick when a missile submarine surfaces.
- DE: Korrs U-Boote jagen deine Versorgungsschiffe. Finde sie mit dem Sonar, versenke sie und sei schnell, wenn ein Raketen-U-Boot auftaucht.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| hunt | Destroy the submarine pack | Vernichte das U-Boot-Rudel |
| missile | Sink the missile submarine | Versenke das Raketen-U-Boot |
| missile | Destroy the drone boats | Vernichte die Drohnenboote |

**Defeat:** Fewer than 2 supply ships are left; Your commander falls; or round 55 ends.

**The turn:** In round 16 comes the notice, two rounds later the missile submarine leaves its lair and makes for the port while drone boats rush your ships (`Spawn` with warning). Both have to be beaten.

**Map:** A rocky sea with islands, your port at the western end, your airfield forward on the northern islet (15,8).

| Side | Order in the script | Troops |
|---|---|---|
| You (13) | — | 1 commander, 4 destroyers, 4 unmanned submarines, 3 attack helicopters, 1 cruiser; library, airfield |
| Submarine pack (14) | assault: 7 from round 1, 7 by `Spawn` (notice in round 6) | 10 submarines, 4 unmanned submarines |
| Missile submarine (1) | placed far out at sea: `Hold`, then towards the port | 1 missile submarine |
| Drone boats (16) | assault: `Spawn` (notice in round 16) | 16 sea drones |

Civilians: 4 fishing boats (supply ships).

**Round limit:** 55 · **Food:** 4000 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| All 4 supply ships survive | Alle 4 Versorgungsschiffe überleben |
| Lose at most 5 escorts | Verliere höchstens 5 Geleitschiffe |

**Hint**: EN: Destroyers find submarines; keep them out in front. / DE: Zerstörer finden U-Boote; schick sie voraus.

**New building blocks:** `Spawn`, `GroupLeft`
### 5. The Wrong Strike / Der falsche Angriff

**Station:** a mistake she stops.

**Briefing**

- EN: Intelligence says the launchers are in the market town. Look before you strike, then find the real ones before time runs out.
- DE: Die Aufklärung sagt, die Werfer stehen im Marktflecken. Sieh hin, ehe du zuschlägst, und finde dann die echten, bevor die Zeit abläuft.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| check | Scout the market town from the air | Kläre den Marktflecken aus der Luft auf |
| real | Strike called off: destroy the 4 real launchers | Abgebrochen: Zerstöre die 4 echten Werfer |
| real | Beat the flank column | Schlage die Flankenkolonne |

**Defeat:** You attack the market town; Your commander falls; or round 45 ends.

**The turn:** The drone finds civilians; the launchers stand in the hills with air defence, and a flank column comes for your airfield (`Spawn` with warning). It has to be beaten as well. If every drone is lost before the look at the town, any other fighter may go and look.

**Map:** A town with civilians, two ridges in the east, the launchers north and south of the town, your airfield in the west but forward, at (10,12): the troops have to screen it from the flank column.

| Side | Order in the script | Troops |
|---|---|---|
| You (24, and 4 recon drones) | — | 1 commander, 4 recon drones, 6 combat drones, 3 stealth bombers, 4 special forces, 4 attack helicopters, 6 motorised infantry; library, airfield |
| Launcher group (7) | guard: hold, placed from round 1 | 4 rocket launchers, 2 SAM launchers, 1 mobile flak |
| Guard detail (6) | guard: hold | 3 main battle tanks, 3 motorised infantry |
| Flank column (13) | assault: `Spawn` after the look at the town | 10 motorised infantry, 3 main battle tanks |

Civilians: 2 farmers in the market town (a side at peace for good).

**Round limit:** 45 · **Food:** 7000 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose at most 2 bombers | Verliere höchstens 2 Bomber |
| Win by round 28 | Siege bis Runde 28 |

**Hint**: EN: A strike on the town would mean war on civilians. / DE: Ein Angriff auf den Ort hieße Krieg gegen Zivilisten.

**New building blocks:** `Spawn`
### 6. Blind Sky / Blinder Himmel

**Station:** electronic warfare.

**Briefing**

- EN: The links are jammed and you have no drones. Take the relay tower to get your eyes back, and be ready: as soon as you can see, they attack.
- DE: Die Funkstrecken sind gestört, du hast keine Drohnen. Nimm den Sendemast, um deine Augen zurückzubekommen: Sobald du siehst, greifen sie an.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| relay | Take the relay tower | Nimm den Sendemast ein |
| post | Destroy the jamming post and the brigade | Zerstöre Störposten und Panzerbrigade |

**Defeat:** Fewer than 12 units are left; Your commander falls; or round 65 ends.

**The turn:** With the tower your drones return, and with them an armoured brigade (`Spawn` with warning).

**Map:** A forest plateau in fog, the relay tower behind it, the jamming post behind a gully.

**Airfields:** your base in the west; when the relay tower is taken, your engineers lay a strip behind it (`Lay` at 20,7), so the returning drones reach the far side.

| Side | Order in the script | Troops |
|---|---|---|
| You (31) | — | 1 commander, 14 motorised infantry, 6 marines, 6 main battle tanks, 4 anti-tank guns; library, airfield |
| Your drones (11) | your units, `Spawn` at the western edge when the tower is taken | 5 recon drones, 6 combat drones |
| Ambush teams (14) | guard: `Assault` when a unit of yours reaches the forest (conditional order) | 10 motorised infantry, 4 anti-tank guns; the relay tower |
| Jamming post (10) | guard: hold | 6 motorised infantry, 2 SAM launchers, 2 mobile radar |
| Armoured brigade (27) | assault: `Spawn` when the tower is taken | 12 main battle tanks, 11 motorised infantry, 2 howitzers, 2 rocket launchers |

**Round limit:** 65 · **Food:** 11000 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose at most 24 units | Verliere höchstens 24 Einheiten |
| Win by round 46 | Siege bis Runde 46 |

**Hint**: EN: Move in groups; keep the tanks together. / DE: Rücke in Gruppen vor; halte die Panzer zusammen.

**New building blocks:** conditional `Assault`, `Spawn`
### 7. The Strait / Die Meerenge

**Station:** carrier group command.

**Briefing**

- EN: Korr has closed the strait with batteries and drone boats. Take out the batteries from the air and get the supply ships through.
- DE: Korr hat die Meerenge mit Batterien und Drohnenbooten gesperrt. Schalte die Batterien aus der Luft aus und bring die Versorger hindurch.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| batteries | Destroy the two coastal batteries | Zerstöre die beiden Küstenbatterien |
| ships | Sink the fleet, get 3 supply ships through | Versenke die Flotte, bring 3 Versorger durch |

**Defeat:** Fewer than 3 supply ships are left; Your carrier is lost; Your commander falls; or round 55 ends.

**The turn:** When the first battery falls a second fleet comes in from the open sea (`Spawn` with warning). The ships are through at the eastern end of the strait, anywhere between its two shores.

**Map:** A long strait between two coasts, three airfields of yours at the near end.

| Side | Order in the script | Troops |
|---|---|---|
| You (16, and 1 AWACS) | — | 1 commander, 1 carrier, 4 destroyers, 2 warships, 3 stealth fighters, 2 stealth bombers, 1 AWACS, 3 attack helicopters; library, 3 airfields |
| Drone boats (8) | assault from round 2 | 8 sea drones |
| Coastal batteries (12) | guard: hold | 8 howitzers, 4 mobile flak |
| Second fleet (3) | assault: `Spawn` when a battery falls | 2 warships, 1 submarine |

Civilians: 4 fishing boats (supply ships).

**Round limit:** 55 · **Food:** 6000

**Bonus stars**

| English | German |
|---|---|
| Keep all 4 supply ships | Behalte alle 4 Versorger |
| Lose at most 3 destroyers | Verliere höchstens 3 Zerstörer |

**Hint**: EN: Aircraft first, ships behind. / DE: Die Flugzeuge zuerst, die Schiffe dahinter.

**New building blocks:** `Spawn`
### 8. Ninety Minutes / Neunzig Minuten

**Station:** deep raid.

**Briefing**

- EN: Korr holds four aid workers behind his air defences. Special forces go in on foot, marines storm the tower. Bring the workers back to your coast.
- DE: Korr hält vier Helfer hinter seiner Flak fest. Die Spezialkräfte gehen zu Fuß hinein, die Marineinfanterie stürmt den Turm. Bring die Helfer zurück an deine Küste.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| compound | Take the tower and beat its guards | Nimm den Turm und schlag die Wachen |
| out | Bring 3 freed aid workers back to your coast | Bring 3 befreite Helfer zurück an deine Küste |

**Defeat:** Fewer than 3 aid workers are left; Your commander falls; or round 55 ends.

**The turn:** Taking the compound frees the workers, who wait there from the first round (`Waiting`), and sets off the alarm: a pursuit comes from the eastern edge (`Spawn` with warning), and five rounds later the reserve in the woods closes the valley. Anywhere on the western coast is safe.

**Map:** Special forces cannot take buildings: they walk in, marines capture. A valley between two forests, the compound tower in the east, your coast along the whole western edge.

**Airfields:** your base on the coast; once marines or special forces are past the edge of the forest (x 14), your engineers lay a strip at 17,12, which reaches the compound.

| Side | Order in the script | Troops |
|---|---|---|
| You (25, and 3 transport helicopters) | — | 1 commander, 8 special forces, 10 marines, 3 stealth fighters, 3 stealth bombers, 3 transport helicopters; library, airfield |
| Blocking force (8) | guard: hold | 2 SAM launchers, 2 mobile flak, 4 motorised infantry; the compound tower |
| Reserve (9) | placed in the woods: `Hold`, then assault five rounds after the workers are free | 3 main battle tanks, 6 motorised infantry |
| Pursuit (9) | assault: `Spawn` when the compound falls | 3 main battle tanks, 6 motorised infantry |

Civilians: 4 farmers (the aid workers), who wait in the compound until it is taken.

**Round limit:** 55 · **Food:** 9000 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Keep all 4 aid workers alive | Alle 4 Helfer überleben |
| Win by round 30 | Siege bis Runde 30 |

**Hint**: EN: Special forces stay unseen until they strike. Take out the flak first. / DE: Spezialkräfte bleiben unsichtbar, bis sie zuschlagen. Nimm zuerst die Flak.

**New building blocks:** `Spawn`, `GroupIn`
### 9. The Task Force / Der Verband

**Station:** she takes over after a loss: the second city mission.

**Briefing**

- EN: The commodore is gone and the force is yours. The unpaid militia grumbles. Hold the city, rebuild the air wing and take their harbour.
- DE: Der Kommodore ist gefallen, der Verband gehört jetzt dir. Die unbezahlte Miliz murrt. Halte die Stadt, bau das Geschwader auf und nimm ihren Hafen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| rebuild | Have 6 jet or stealth fighters | Besitze 6 Düsen- oder Tarnkappenjäger |
| strike | Take the harbour and sink the second fleet | Nimm den Hafen, versenke die zweite Flotte |

**Defeat:** Your city is taken; Your carrier is lost; Your commander falls; or round 70 ends.

**The turn:** In round 10, or when the air wing is ready, the harbour militia changes sides (`ChangeSide`); a landing force comes ashore in the south (`Spawn` with warning).

**Map:** Your bay with city, harbour and airfield, a strait, their naval harbour (a harbour building) on the far coast.

| Side | Order in the script | Troops |
|---|---|---|
| You (29) | — | 1 commander, 1 carrier, 3 destroyers, 3 cruisers, 3 stealth fighters, 10 marines, 4 SAM launchers, 4 main battle tanks; city, barracks, library, airfield, harbour, 4 farms; stock 1500 iron |
| Ally: harbour militia (7) | guard: `Hold` the quay; `ChangeSide(militia, to: base)`, then `Assault` | 7 motorised infantry |
| League base (16) | guard: hold | 3 warships, 3 SAM launchers, 2 mobile flak, 8 motorised infantry; harbour |
| League fleet (9) | assault: `Spawn` (notice in rounds 4 and 14) | 1 warship, 1 submarine, 7 sea drones |
| Landing force (6) | assault: `Spawn` in the south (notice in round 8) | 6 motorised infantry |

**Round limit:** 70 · **Food:** 14000

**Bonus stars**

| English | German |
|---|---|
| Lose at most 1 destroyer | Verliere höchstens 1 Zerstörer |
| Lose at most 12 units | Verliere höchstens 12 Einheiten |

**Hint**: EN: Keep the tanks at home: enemies also come by land. / DE: Behalte die Panzer daheim: Feinde kommen auch über Land.

**New building blocks:** `Spawn`, `GroupLeft`
### 10. Port Ambry / Hafen Ambry

**Station:** the climax: relief of the besieged port, the third city mission.

**Briefing**

- EN: Port Ambry is starving behind Korr's lines. Blind his radar, hold the fleet while the townspeople leave, then land and stop the rocket launchers.
- DE: Hafen Ambry hungert hinter Korrs Linien. Blende sein Radar, halte die Flotte, während die Einwohner gehen, dann lande und stoppe die Raketenwerfer.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| blind | Destroy the 3 radar stations | Zerstöre die 3 Radarstationen |
| corridor | Sink the fleet, bring 6 boats to safety | Versenke die Flotte, rette 6 Boote |
| port | Destroy the launchers; bring 3 units to the allies | Zerstöre die Werfer; 3 Einheiten zu den Verbündeten |
| port | Put the siege army to flight | Schlage das Belagerungsheer in die Flucht |

**Defeat:** Fewer than 6 townspeople boats are left; Your carrier is lost; Your commander falls; or round 90 ends.

**The turn:** Act 1: stealth strike. Act 2: Korr's fleet and drone boats attack (`Spawn` with warning). Act 3: the convoy leaves, to be spared or destroyed, and 12 rounds after the act began the siege army comes for the beach. The mission is won only when the launchers are gone, 3 land fighters of yours stand around the port, and the siege army has fled: nobody wins by slipping past it.

**Map:** Your anchorage with city, airfield and harbour; open sea with radar islands; the besieged port (a house of the Coast Defence at the goal marker) behind the siege lines; the general's fortress in the far corner.

**Airfields:** your base and your carrier; after the radar act, once no gun stands on the middle island, your engineers lay a strip there (`Lay` at 20,13). The carrier is the base that can be sailed further up.

| Side | Order in the script | Troops |
|---|---|---|
| You (53, 3 recon drones, 2 AWACS) | — | 1 commander, 1 carrier, 4 destroyers, 3 warships, 2 unmanned submarines, 3 cruisers, 2 scout boats, 4 stealth fighters, 3 stealth bombers, 2 AWACS, 6 combat drones, 3 recon drones, 14 marines, 8 main battle tanks, 4 attack helicopters; city, barracks, library, airfield, harbour, 4 farms |
| Ally: Ambry Coast Defence (15) | guard: `Hold` the port | 12 motorised infantry, 3 SAM launchers; a house |
| Radar stations (9) | guard: hold (the 3 mobile radars are the stations) | 3 SAM launchers, 3 mobile flak, 3 mobile radar |
| Fleet of Korr (10) | assault: `Spawn` in act 2 | 2 warships, 2 submarines, 6 sea drones |
| Siege army (24) | guard: hold the ring, `Assault` 12 rounds into act 3 | 16 motorised infantry, 6 main battle tanks, 2 howitzers |
| General and staff (4) | guard: hold | 1 commander, 2 SAM launchers, 1 mobile radar; fortress |
| Rocket battery (6) | guard: hold (its own group, never part of the army break) | 3 rocket launchers, 3 motorised infantry |
| Retreating column (8) | while it waits: comes 1 tile out to who comes near or shoots (ships farther out are not answered); `Flee` to the south when act 3 begins (`InStage`) | 8 motorised infantry |

Civilians: 8 fishing boats (townspeople leaving by sea).

**Round limit:** 90 · **Food:** 30000

**Bonus stars**

| English | German |
|---|---|
| Keep all 8 boats of townspeople | Behalte alle 8 Boote mit Einwohnern |
| Let the retreating column go | Lass die abziehende Kolonne ziehen |

**Hint**: EN: Stealth goes first; keep the carrier out of harm. / DE: Die Tarnkappenflugzeuge zuerst; halte den Träger heraus.

**New building blocks:** army break, `Flee`, conditional `Assault`, `GroupIn`, `GroupLeft`

## The finale in three acts

| Act | Your sections | Enemy plan | Ally | Decision |
|---|---|---|---|---|
| 1 Blind them | Stealth wing against the radar, drones to identify, fleet holding back. | Flak and SAM hold the stations. | Holds the port. | Which station first; risk the bombers. |
| 2 Hold the corridor | Destroyers, submarines and AWACS around the carrier; fishing boats out. | Drone boats and Korr's fleet attack from north and south. | Holds the port. | Guard the boats or hunt the fleet. |
| 3 Land and end | Marines and tanks by boat, stop the launchers, beat the siege army. | The siege army holds, then comes for the beach; a convoy leaves. | Holds the port. | Spare the retreating convoy. |

Army break: when fewer than 14 of the siege army are left, or its general falls in act 3, the siege is lifted (`Rout`). The break is a
goal line of its own in act 3 (`siege`), beside the launchers and the port: neither replaces the other. No stage goal asks for a group whose
`Spawn` the break can suppress. This finale is by far the largest: round time and the length of the whole game (90 rounds)
must be measured on a phone (N-01); the armies shrink if it is too slow.

The idea no other chapter has: the sensor picture is the battlefield (act 1 takes the enemy's sight), and winning is what
was protected, with a choice to spare.

## Variety and difficulty curve

| # | Kind of task | Your army | Enemy | Fronts and arms |
|---|---|---|---|---|
| 1 | defend an outpost against drone boats and a submarine | 17 | 13 | sea, air, shore |
| 2 | air and sea assault, then an enemy fleet | 28 | 25 | landing, airspace, fleet |
| 3 | drone war against armour and air defence (city) | 35 | 31 | three valleys, city defence |
| 4 | submarine hunt with a missile boat that surfaces | 13 | 27 | underwater, surface, shore |
| 5 | call off a strike, find the real launchers under fire | 24 | 26 | market town, hills, air defence |
| 6 | fight without drones, retake the relay, then counter | 31 + 11 drones | 46 | forest, gully, armoured counterattack |
| 7 | force the strait against batteries and two fleets | 16 | 23 | air strike, convoy, two fleets |
| 8 | hostage rescue with a pursuit | 25 | 26 | coast, air defence, pursuit |
| 9 | hold, rebuild, then strike back (city) | 29 + 7 allied + trained | 31 + the militia | home defence, fleet strike, landing |
| 10 | great battle in three acts (city) | 53 + 15 allied | 61 | air, sea, land, civilians |

## Building blocks this chapter needs

All names follow `../building_blocks.md`: `Hold`, `Flee`, conditional `Assault`, `Fired`, `GroupIn`, `GroupLeft`,
`Rout`, `ChangeSide`, `InStage`. Existing: stealth and detectors, drones, fog of war, carriers, submarines, sea drones, SAM and flak, AWACS,
helicopters, `Spawn`, `SetRelation`, `RelationIs` as a defeat condition.

No new building blocks are asked for. To check when built: the player declaring war counts as a defeat (`RelationIs`),
computer ships as `assault` sides move on water, and the
fuel of drones and helicopters on the maps.

## Open points for the story and history review

- Names of the invented places, states and people (Elin Varga, Marten Korr, Rhys Calder, Port Ambry, Lantern Sea, Sovren
  League): please check for real namesakes.
- Mission 5 shows a near-strike on civilians; is the tone right?
- The civilians' boats are "fishing boats": enough to read as civilians?

## Sources

See `../research/10-modern.md` (USAF museum, USNI, KPBS, ICRC, store guidelines, reviews of other games).
