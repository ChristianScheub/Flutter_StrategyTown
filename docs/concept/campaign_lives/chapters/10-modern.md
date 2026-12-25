# Chapter 10: Elin Varga (an invented commander of today)

> Concept draft, not implemented. Numbers are proposals. Everything in this chapter is invented: people, states, sea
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

Faction names stay English. Mission ids: `varga_01` to `varga_10`, texts under `campaign:<id>`.

## Era, research and rules for all ten missions

Era VI (the Digital Age), started directly. Unless a mission says otherwise the player knows: the whole tree the
mission's units need: drones, autonomous vessels, drone swarms, stealth, special forces, airborne radar, naval
aviation, amphibious warfare, rotorcraft, sonar networks, missile defence, integrated air defence, composite hulls,
naval guidance, main battle tank. Nothing is locked: era VI is the last. Nuclear weapons stay out of reach by their price
(research, project building, 4000 food a warhead against these stocks); the player starts without that research.

One-off signals (someone is across, a tower falls) are triggers that later orders read with `Fired`. A `Spawn` near the player's city lands farther than one turn's march from it.
Every mission places a library for the player. Every mission with aircraft or drones places an airfield (or a carrier),
or they are damaged each round out of fuel. Computer sides get no technologies unless a mission says so; their planes
are not used. Ships of the computer come by `Spawn`. There are no bridge or road tiles. Food is the player's start stock
for the whole round limit. Missions 3, 9 and 10 give a city with barracks, library, airfield, farms and 600 of each
other resource (9 and 10 also a harbour). Civilians are unarmed units (farmers, fishing boats).

## The ten missions

Sizes are fighting units (allies counted on their side).

### 1. Night Raid / Nächtlicher Überfall

**Station:** lieutenant: the first fire.

**Briefing**

- EN: Drone boats come out of the dark toward your outpost. Hold them off with your destroyers, hunt the submarine that follows, and keep the radar standing.
- DE: Aus dem Dunkel kommen Drohnenboote auf deinen Vorposten zu. Halte sie mit deinen Zerstörern auf, jage das U-Boot, das folgt, und halte das Radar.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| boats | Destroy the drone boats | Vernichte die Drohnenboote |
| sub | Sink the submarine | Versenke das U-Boot |

**Defeat:** Your radar tower is destroyed, or your commander falls.

**The turn:** When the drone boats are gone a submarine surfaces behind your line (`Spawn`), and the League lands a raiding party by boat on the far shore (`Spawn`).

**Map:** An island outpost with a tower, open sea on three sides, a beach behind.

| Side | Order in the script | Troops |
|---|---|---|
| You (17) | — | 1 commander, 3 destroyers, 1 warship, 2 attack helicopters, 8 marines, 2 SAM launchers; library, airfield |
| Drone boats (18) | assault: `Spawn` in two waves | 18 sea drones |
| Submarine (3) | assault: `Spawn` when the boats are gone | 1 submarine, 2 warships |
| Raiding party (10) | assault: `Spawn` on the far shore when the boats are gone | 10 motorised infantry |

**Round limit:** 40 · **Food:** 3030 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose no destroyer | Verliere keinen Zerstörer |
| Win by round 24 | Siege bis Runde 24 |

**Hint**: EN: Helicopters hunt submarines; destroyers hunt boats. / DE: Hubschrauber jagen U-Boote; Zerstörer jagen Boote.

**New building blocks:** `Spawn`

### 2. The Radar Island / Die Radarinsel

**Station:** first command of a landing group: Korr first appears.

**Briefing**

- EN: Korr's radar station watches the whole sea. Land by boat and helicopter and take it, then hold the island against his fleet.
- DE: Korrs Radarstation überwacht die ganze See. Lande mit Booten und Hubschraubern, nimm sie ein und halte die Insel gegen seine Flotte.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| radar | Take the radar station | Nimm die Radarstation ein |
| fleet | Destroy his fleet | Vernichte seine Flotte |

**Defeat:** Fewer than 8 units of yours are left, or your commander falls.

**The turn:** With the station taken you see the whole sea, and Korr's fleet turns for the island (`Spawn`).

**Map:** An island with flak and a fortress-like radar station, a carrier at sea behind you, a strait to the fleet's side.

| Side | Order in the script | Troops |
|---|---|---|
| You (27) | — | 1 commander, 14 marines, 3 main battle tanks, 1 carrier, 2 destroyers, 2 attack helicopters, 2 transport helicopters, 2 stealth fighters; library, airfield |
| Island garrison (18) | guard: hold | 12 motorised infantry, 3 SAM launchers, 3 mobile flak |
| Korr's fleet (21) | assault: `Spawn` when the station is taken | 6 warships, 3 submarines, 12 sea drones |

**Round limit:** 50 · **Food:** 7080

**Bonus stars**

| English | German |
|---|---|
| Lose at most 6 units | Verliere höchstens 6 Einheiten |
| Win by round 28 | Siege bis Runde 28 |

**Hint**: EN: Silence the flak before the helicopters come in. / DE: Schalte die Flak aus, ehe die Hubschrauber kommen.

**New building blocks:** `Spawn`

### 3. Eyes and Swarms / Augen und Schwärme

**Station:** drone command: the first city mission.

**Briefing**

- EN: Two armoured columns are coming down the valleys toward your city. Find them with your drones and hit them with swarms, but beware of their air defences.
- DE: Zwei Panzerkolonnen kommen durch die Täler auf deine Stadt zu. Finde sie mit den Drohnen und triff sie mit Schwärmen, aber hüte dich vor ihrer Luftabwehr.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| columns | Destroy the two armoured columns | Vernichte die beiden Panzerkolonnen |
| breakout | Destroy the third column before it reaches your city | Vernichte die dritte Kolonne, bevor sie deine Stadt erreicht |

**Defeat:** Your city is taken, or your commander falls.

**The turn:** When the first column is beaten, a third one breaks out of a side valley with mobile flak (`Spawn`) while your drones are far away.

**Map:** A city with airfield, three valleys with flak positions.

| Side | Order in the script | Troops |
|---|---|---|
| You (33) | — | 1 commander, 4 recon drones, 8 combat drones, 8 drone swarms, 8 motorised infantry, 4 anti-tank guns; city, barracks, library, airfield, 3 farms |
| Column Ridge (16) | assault: `Spawn` in round 1 | 6 main battle tanks, 8 motorised infantry, 2 mobile flak |
| Column Ford (16) | assault: `Spawn` in round 6 | 6 main battle tanks, 8 motorised infantry, 2 SAM launchers |
| Third column (24) | assault: `Spawn` when the first column is beaten | 10 main battle tanks, 8 motorised infantry, 3 mobile flak, 3 howitzers |

**Round limit:** 45 · **Food:** 3570 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose at most 6 drones | Verliere höchstens 6 Drohnen |
| Win by round 28 | Siege bis Runde 28 |

**Hint**: EN: Destroy the flak with your ground troops first. / DE: Zerstöre die Flak zuerst mit deinen Bodentruppen.

**New building blocks:** `Spawn`, `GroupBroken`

### 4. Silent Depths / Stille Tiefen

**Station:** commander of an escort group.

**Briefing**

- EN: Korr's submarines hunt your supply ships. Find them with your sonar, sink them, and be quick when the missile boat surfaces.
- DE: Korrs U-Boote jagen deine Versorgungsschiffe. Finde sie mit dem Sonar, versenke sie und sei schnell, wenn das Raketenboot auftaucht.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| hunt | Destroy the submarine pack | Vernichte das U-Boot-Rudel |
| missile | Sink the missile submarine | Versenke das Raketen-U-Boot |

**Defeat:** Fewer than 2 supply ships are left, or round 50 ends.

**The turn:** In round 18 a missile submarine surfaces near the port (`Spawn`) while drone boats rush your ships.

**Map:** A rocky sea with islands, a port at one end, a narrow channel.

| Side | Order in the script | Troops |
|---|---|---|
| You (13) | — | 1 commander, 4 destroyers, 4 unmanned submarines, 3 attack helicopters, 1 cruiser; library, airfield |
| Submarine pack (12) | assault: `Spawn` in rounds 1 and 8 | 8 submarines, 4 unmanned submarines |
| Missile boat (4) | guard: `Spawn` by the port in round 18 | 1 missile submarine, 3 warships |
| Drone boats (12) | assault: `Spawn` in round 18 | 12 sea drones |

Civilians: 4 fishing boats (supply ships).

**Round limit:** 50 · **Food:** 2760 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| All 4 supply ships survive | Alle 4 Versorgungsschiffe überleben |
| Lose at most 2 escorts | Verliere höchstens 2 Geleitschiffe |

**Hint**: EN: Unmanned submarines listen ahead of the ships. / DE: Unbemannte U-Boote horchen vor den Schiffen.

**New building blocks:** `Spawn`, `GroupLeft`

### 5. The Wrong Strike / Der falsche Angriff

**Station:** a mistake she stops.

**Briefing**

- EN: Intelligence says the launchers are in the market town. Look again before the bombers go in; find the real ones before they fire.
- DE: Die Aufklärung sagt, die Werfer stehen im Marktflecken. Sieh noch einmal hin, ehe die Bomber anfliegen, und finde die echten, bevor sie feuern.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| check | Reach the market town with a drone | Erreiche den Marktflecken mit einer Drohne |
| real | Strike called off: destroy the 4 real launchers before round 40 | Angriff abgebrochen: Zerstöre die 4 echten Werfer vor Runde 40 |

**Defeat:** You declare war on the town, or round 40 ends.

**The turn:** The drone finds civilians; the launchers are dug in the hills behind tanks and air defence (`Spawn`), and a flanking column comes for your airfield.

**Map:** A town with civilians, hills with three valleys, the launchers behind a ridge, your airfield.

| Side | Order in the script | Troops |
|---|---|---|
| You (28) | — | 1 commander, 4 recon drones, 6 combat drones, 3 stealth bombers, 4 special forces, 4 attack helicopters, 6 motorised infantry; library, airfield |
| Launcher group (11) | guard: `Spawn` after the check | 4 rocket launchers, 4 SAM launchers, 3 mobile flak |
| Screen (14) | guard: hold | 6 main battle tanks, 8 motorised infantry |
| Flank column (16) | assault: `Spawn` after the check | 12 motorised infantry, 4 main battle tanks |

Civilians: 4 farmers in the market town (a side at peace for good).

**Round limit:** 40 · **Food:** 4760 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose no bomber | Verliere keinen Bomber |
| Win by round 28 | Siege bis Runde 28 |

**Hint**: EN: Special forces walk in; bombers wait until the flak is gone. / DE: Spezialkräfte gehen voraus; die Bomber warten, bis die Flak weg ist.

**New building blocks:** `Spawn`

### 6. Blind Sky / Blinder Himmel

**Station:** electronic warfare.

**Briefing**

- EN: The links are jammed and your drones are grounded. Take the relay tower to get your eyes back, and be ready: as soon as you can see again, they attack.
- DE: Die Funkstrecken sind gestört, deine Drohnen bleiben am Boden. Nimm den Sendemast, um deine Augen zurückzubekommen, und sei bereit: Sobald du wieder siehst, greifen sie an.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| relay | Take the relay tower | Nimm den Sendemast ein |
| post | Destroy Korr's jamming post | Zerstöre Korrs Störposten |

**Defeat:** Fewer than 12 units of yours are left, or your commander falls.

**The turn:** With the tower your drones return (`Spawn`), and at once an armoured brigade comes out of the fog (`Spawn`).

**Map:** A forest plateau in fog, two ways to the relay tower, the jamming post behind a gully.

| Side | Order in the script | Troops |
|---|---|---|
| You (31) | — | 1 commander, 14 motorised infantry, 6 marines, 6 main battle tanks, 4 anti-tank guns; library, airfield |
| Ally: your drones (7) | your units, `Spawn` when the tower is taken | 3 recon drones, 4 combat drones |
| Ambush groups (20) | guard: `Assault` when a unit of yours reaches the forest (conditional order) | 14 motorised infantry, 6 anti-tank guns |
| Jamming post (13) | guard: hold | 8 motorised infantry, 3 SAM launchers, 2 mobile radar |
| Armoured brigade (25) | assault: `Spawn` when the tower is taken | 12 main battle tanks, 10 motorised infantry, 3 howitzers |

**Round limit:** 55 · **Food:** 9440 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Lose at most 8 units | Verliere höchstens 8 Einheiten |
| Win by round 36 | Siege bis Runde 36 |

**Hint**: EN: Move in groups; keep the tanks together. / DE: Rücke in Gruppen vor; halte die Panzer zusammen.

**New building blocks:** conditional `Assault`, `Spawn`

### 7. The Strait / Die Meerenge

**Station:** carrier group command.

**Briefing**

- EN: Korr has closed the strait with batteries and drone boats. Take out the batteries from the air and get the supply ships through.
- DE: Korr hat die Meerenge mit Batterien und Drohnenbooten gesperrt. Schalte die Batterien aus der Luft aus und bring die Versorgungsschiffe hindurch.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| batteries | Destroy the two coastal batteries | Zerstöre die beiden Küstenbatterien |
| ships | Bring 3 supply ships through the strait | Bring 3 Versorgungsschiffe durch die Meerenge |

**Defeat:** Fewer than 3 supply ships are left, or your carrier is lost.

**The turn:** When the first battery falls a second fleet comes from behind (`Spawn`): your escorts must turn while the ships go on.

**Map:** A long strait between two coasts with islets, two passages, your airfield at the near end.

| Side | Order in the script | Troops |
|---|---|---|
| You (17) | — | 1 commander, 1 carrier, 4 destroyers, 2 warships, 3 stealth fighters, 2 stealth bombers, 1 AWACS, 3 attack helicopters; library, airfield |
| Drone boats (24) | assault: `Spawn` from both shores | 24 sea drones |
| Coastal batteries (15) | guard: hold | 9 howitzers, 6 mobile flak |
| Second fleet (12) | assault: `Spawn` when a battery falls | 8 warships, 4 submarines |

Civilians: 4 fishing boats (supply ships).

**Round limit:** 45 · **Food:** 5300

**Bonus stars**

| English | German |
|---|---|
| Keep all 4 supply ships | Behalte alle 4 Versorgungsschiffe |
| Lose no destroyer | Verliere keinen Zerstörer |

**Hint**: EN: Destroyers in front, ships behind, air over all. / DE: Zerstörer voraus, Schiffe dahinter, die Luft darüber.

**New building blocks:** `Spawn`

### 8. Ninety Minutes / Neunzig Minuten

**Station:** deep raid.

**Briefing**

- EN: Korr holds four aid workers in a compound behind his air defences. Your special forces go in on foot and the marines storm the tower. Free them and get back to the coast. In round 30 his reserve reaches the valley.
- DE: Korr hält vier Helfer in einem Lager hinter seiner Luftabwehr fest. Deine Spezialkräfte gehen zu Fuß hinein, die Marineinfanterie stürmt den Turm. Befreie sie und komm zurück zur Küste. In Runde 30 erreicht seine Reserve das Tal.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| compound | Take the compound tower | Nimm den Turm des Lagers ein |
| out | Bring 3 freed aid workers to the landing place | Bring 3 befreite Helfer zum Landeplatz |

**Defeat:** Once the workers are freed: fewer than 3 of them are left. At any time: your commander falls, or round 50 ends.

**The turn:** Taking the compound frees the workers (`Spawn`) and sets off the alarm: armour from two sides makes for the valley (`Spawn`). In round 30 his reserve arrives as well (`Spawn`).

**Map:** Special forces cannot board or take buildings: they walk in, marines capture (a test player must show the way there and back); the workers and marines can be flown out. A wooded coast with valleys, the compound (a tower in walls) on a hill, flak along the valley, a landing place at the shore.

| Side | Order in the script | Troops |
|---|---|---|
| You (28) | — | 1 commander, 8 special forces, 10 marines, 3 stealth fighters, 3 stealth bombers, 3 transport helicopters; library, airfield |
| Screen (22) | guard: hold | 6 SAM launchers, 6 mobile flak, 10 motorised infantry |
| Pursuit (22) | assault: `Spawn` when the compound falls | 8 main battle tanks, 14 motorised infantry |
| Reserve (16) | assault: `Spawn` in round 30 | 6 main battle tanks, 10 motorised infantry |

Civilians: 4 farmers (the aid workers), who appear when the compound is taken.

**Round limit:** 50 · **Food:** 8520 · **Fog of war:** on

**Bonus stars**

| English | German |
|---|---|
| Keep all 4 aid workers alive | Alle 4 Helfer überleben |
| Win by round 24 | Siege bis Runde 24 |

**Hint**: EN: Walk in the woods; bomb the flak before the helicopters. / DE: Geh durch den Wald; bombardiere die Flak, bevor die Hubschrauber kommen.

**New building blocks:** `Spawn`, `GroupIn`

### 9. The Task Force / Der Verband

**Station:** she takes over after a loss: the second city mission.

**Briefing**

- EN: The commodore is gone and the force is yours. They are attacking while you count what you have. The unpaid harbour militia grumbles. Hold the city, rebuild the air wing and strike their base.
- DE: Der Kommodore ist gefallen, der Verband gehört jetzt dir. Sie greifen an, während du zählst, was dir bleibt. Die unbezahlte Hafenmiliz murrt. Halte die Stadt, bau das Bordgeschwader neu auf und schlag ihren Stützpunkt.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| rebuild | Have 6 jet or stealth fighters | Besitze 6 Düsen- oder Tarnkappenjäger |
| strike | Take their naval harbour | Nimm ihren Flottenhafen ein |

**Defeat:** Your city or carrier is lost, or your commander falls.

**The turn:** When your carrier leaves the harbour, or in round 10, the harbour militia changes sides (`ChangeSide`) and a landing force comes for your city (`Spawn` on your shore).

**Map:** Your bay with city, harbour and airfield, a reef with two passages, their naval harbour (a harbour building) with towers on a far coast.

| Side | Order in the script | Troops |
|---|---|---|
| You (26) | — | 1 commander, 1 carrier, 3 destroyers, 3 stealth fighters, 10 marines, 4 SAM launchers, 4 main battle tanks; city, barracks, library, airfield, harbour, 4 farms; stock 1500 iron |
| Ally: harbour militia (10) | guard: `Hold` the quay; `ChangeSide(militia, to: league)` when the carrier leaves the bay or in round 10 | 10 motorised infantry |
| League base (30) | guard: hold | 6 warships, 6 SAM launchers, 4 mobile flak, 14 motorised infantry |
| League fleet (32) | assault: `Spawn` in rounds 6 and 16 | 8 warships, 4 submarines, 20 sea drones |
| Landing force (20) | assault: `Spawn` on your shore together with the militia | 14 motorised infantry, 6 main battle tanks |

**Round limit:** 60 · **Food:** 11090 (the army over the limit, plus the cost of building up the air wing)

**Bonus stars**

| English | German |
|---|---|
| Keep all 3 destroyers | Behalte alle 3 Zerstörer |
| Lose at most 12 units | Verliere höchstens 12 Einheiten |

**Hint**: EN: SAM launchers guard the city; keep tanks at home for the landing. / DE: Flugabwehrraketen schützen die Stadt; behalte Panzer daheim für die Landung.

**New building blocks:** `Spawn`, `GroupLeft`

### 10. Port Ambry / Hafen Ambry

**Station:** the climax: relief of the besieged port, the third city mission.

**Briefing**

- EN: Port Ambry is starving behind Korr's lines. Blind his radar, hold your fleet against the drone boat swarm while the townspeople leave, then land. Their rocket launchers are getting ready to fire: destroy them in time. The goal is a port that is open, not a fleet that is sunk.
- DE: Hafen Ambry verhungert hinter Korrs Linien. Blende sein Radar, halte deine Flotte gegen den Schwarm der Drohnenboote, während die Einwohner gehen, und lande dann. Ihre Raketenwerfer machen sich feuerbereit: Zerstöre sie rechtzeitig. Ziel ist ein offener Hafen, keine versenkte Flotte.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| blind | Act 1: Destroy the 3 radar stations | Akt 1: Zerstöre die 3 Radarstationen |
| corridor | Act 2: Bring 6 boats of townspeople out while the fleet holds | Akt 2: Bring 6 Boote mit Einwohnern hinaus, während die Flotte standhält |
| port | Act 3: Destroy the 3 rocket launchers, then advance to Port Ambry | Akt 3: Zerstöre die 3 Raketenwerfer und rücke dann bis Hafen Ambry vor |

**Defeat:** Fewer than 6 townspeople are left, your carrier is lost, or a rocket launcher still stands 15 rounds after act 3 began (`StageAge`): the corridor closes.

**The turn:** Act 1: stealth strike. Act 2: Korr's fleet and drone boats attack in waves (`Spawn`). Act 3: the siege army counter-attacks, a countdown runs on the launchers, and a convoy leaves, to be spared or destroyed.

**Map:** Your anchorage with city, airfield and harbour; open sea; radar islands; the besieged port with a causeway and a coast to land on.

| Side | Order in the script | Troops |
|---|---|---|
| You (57) | — | 1 commander, 1 carrier, 4 destroyers, 3 warships, 2 unmanned submarines, 4 stealth fighters, 3 stealth bombers, 2 AWACS, 6 combat drones, 3 recon drones, 14 marines, 8 main battle tanks, 4 attack helicopters, 2 transport helicopters; city, barracks, library, airfield, harbour, 4 farms |
| Ally: Ambry Coast Defence (22) | guard: `Hold` the port; `Advance` on the landing place in act 3 | 14 motorised infantry, 4 SAM launchers, 4 sea drones |
| Radar stations (15) | guard: hold (the 3 mobile radars are the stations) | 6 SAM launchers, 6 mobile flak, 3 mobile radar |
| Drone boat swarms (30) | assault: `Spawn` in waves in act 2 | 30 sea drones |
| Fleet of Korr (16) | assault: `Spawn` in act 2 | 10 warships, 6 submarines |
| Siege army (42) | guard: hold the ring, one group `Assault` in act 3 | 26 motorised infantry, 10 main battle tanks, 6 howitzers |
| Rocket battery (7) | guard: hold (its own group, never part of the army break) | 3 rocket launchers, 4 motorised infantry |
| Convoy leaving (10) | guard: `Flee` to the exit when act 3 begins (`InStage`) | 10 motorised infantry |

Civilians: 8 fishing boats (townspeople leaving by sea).

**Round limit:** 80 · **Food:** 24770

**Bonus stars**

| English | German |
|---|---|
| Keep all 8 townspeople alive | Alle 8 Einwohner überleben |
| Let the retreating column go | Lass die abziehende Kolonne ziehen |

**Hint**: EN: Stealth goes first; the carrier stays behind the destroyers. / DE: Die Tarnkappenflugzeuge zuerst; der Träger bleibt hinter den Zerstörern.

**New building blocks:** army break, `Flee`, conditional `Assault`, `GroupIn`, `GroupLeft`

## The finale in three acts

| Act | Your sections | Enemy plan | Ally | Decision |
|---|---|---|---|---|
| 1 Blind them | Stealth wing against the radar, drones to identify, fleet holding back. | Flak and SAM hold the stations. | Holds the port. | Which station first; risk the bombers. |
| 2 Hold the corridor | Destroyers, submarines and AWACS around the carrier; fishing boats out. | Drone boat swarms and Korr's fleet attack in waves. | Keeps the city alive. | Guard the boats or hunt the fleet. |
| 3 Land and end | Marines by boat and helicopter, tanks ashore, stop the launchers. | The siege army holds, then counter-attacks; rocket launchers count down; a convoy leaves. | Advances to the landing. | Spare the retreating convoy. |

Army break: when fewer than 12 of the siege army are left, the siege is lifted (`Rout`). The break does not fulfil the goals about the townspeople
or the port: they are always earned, and the convoy leaves when act 3 begins. Only enemy spawns are blocked after it. The break trigger holds only in the last stage (`InStage`), and no stage goal asks for a group whose `Spawn` the break
can suppress. This finale is by far the largest:
round time and the length of the whole game (80 rounds) must be measured on a phone (N-01); the armies shrink if it is
too slow.

The idea no other chapter has: the sensor picture is the battlefield (act 1 takes the enemy's sight), and winning is what
was protected, with a choice to spare.

## Variety and difficulty curve

| # | Kind of task | Your army | Enemy | Fronts and arms |
|---|---|---|---|---|
| 1 | defend an outpost against drone boats and a submarine | 17 | 31 | sea, air, shore |
| 2 | air and sea assault, then an enemy fleet | 27 | 39 | landing, airspace, fleet |
| 3 | drone war against armour and air defence (city) | 33 | 56 | three valleys, city defence |
| 4 | submarine hunt with a missile boat that surfaces | 13 | 28 | underwater, surface, shore |
| 5 | call off a strike, find the real launchers under fire | 28 | 41 | market town, hills, air defence |
| 6 | fight without drones, retake the relay, then counter | 31 + 7 allied | 58 | forest, gully, armoured counterattack |
| 7 | force the strait against batteries and two fleets | 17 | 51 | air strike, convoy, two fleets |
| 8 | hostage rescue against a countdown | 28 | 60 | coast, air defence, pursuit |
| 9 | hold, rebuild, then strike back (city) | 26 + 10 allied + trained | 82 | home defence, fleet strike, landing |
| 10 | great battle in three acts (city) | 57 + 22 allied | 120 | air, sea, land, civilians |

## Building blocks this chapter needs

All names follow `../building_blocks.md`: `Advance`, `Flee`, conditional `Assault`, `Fired`, `GroupIn`, `GroupLeft`,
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
