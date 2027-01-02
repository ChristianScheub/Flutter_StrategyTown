# What the computer sides did: history of the missions

For the conversion of the missions to the central AI (`../ConceptCentralAi.md`, D-44). One table per chapter, one row per
mission and computer side, enemies and allies. For the invented missions (Foundations, the modern chapter) the story of
the game counts instead of history.

**Columns.** *Did*: holds, attacks (when, where to), flees or withdraws, comes later, nothing recorded. *Must stay true*:
what the player has to see so the battle is right. *Free*: what the AI may decide. *Texts at risk*: player texts (English,
keys under `campaign:<mission>`) that would turn false if the side behaved differently.

**Certainty.** Unmarked history rests on the research files (`../../campaign_lives/research/`) and a page check where
named there or here; `(unsure)` is background knowledge or disputed; `(game)` is an addition of the game.

## The three pilots

### alexander_05, The Persian Gates (330 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `gates` "Persian defenders": wall, tower and troops in the gorge | Holds. Ariobarzanes shut the pass and beat back the frontal attack from above; caught from two sides, the defence broke and he tried to get away with some of his men (accounts differ on his end). | Stays at the wall; never comes out to attack the player's start. The front is costly. The troops at the gate do not wander off before the player is behind them. | Which unit shoots whom; turning to face the force that comes round; a sortie of a few steps; breaking away once taken from two sides. | `brief` "will cost you many men if you knock", "strike from both sides"; `story` "has shut the pass"; `goal.path` "Get round behind the gate"; `goal.gate`; `hint.path` "A shepherd's path leads round the wall." |
| `gates`, the four at Persepolis (same side, far city) | Nothing recorded of a fight for the city (unsure). | Stay at the city; do not march to the gorge and hollow out the mission's end. | Where around the city they stand; whether they attack what comes close. | `brief` "take the city"; `goal.persepolis`. |

### frederick_06, Prague (6 May 1757)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `schwerin` (ally): Schwerin and his column | Attacks early, round the Austrian right flank, over the remains of fish ponds. The infantry wavered; Schwerin led it from the front and was killed. ([page](https://en.wikipedia.org/wiki/Battle_of_Prague_(1757))) | Moves against the wing from round 1, across the ponds; the player does not wait alone. He can die: the star and its text rest on that risk. | Targets; which passage; how close the commander stays to his column (he must neither be safe far behind nor thrown away at once). | `brief` "Schwerin leads the attack over the drained ponds"; `goal.schwerin` "Keep Schwerin alive (in truth he fell here)"; `story` "is with you". |
| `wing` "Austrian wing" | Holds its ground, turned to meet the flank attack, then pressed the Prussians back down the slope and so opened a gap to its own line. | Faces the attack from a position beyond the ponds. A charge after losses is right; an attack over the ponds in round 1 is not. | Targets; the moment of the counter-charge within the hint's promise. | `hint.ponds` "Cannons in the passages reach the wing. After a few losses it charges."; `goal.wing`; `brief` "Break the Austrian wing". |
| `army` "Austrian army" | Holds; after the gap was used, Charles withdrew into Prague, his cavalry covering. | A second line behind the wing that does not join the first fight by itself; it may counter-attack once the wing is broken (game: from round 6 of that stage). | Targets and timing of the counter-attack; withdrawing when beaten. | `goal.army` "Break the Austrian army". |
| `reserve` "Charles's reserve", in sight from the start | Nothing recorded of a separate reserve attack at this moment (game). | Stays apart until the wing is broken, then comes. | Its way and targets. | No text names it; its early arrival would spoil the two-step goal. |

### foch_05, Vimy Ridge (May 1915)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `line` "Line": pillboxes, wire, machine guns | Holds prepared positions; lost ground was to be taken back by counter-attack. The French centre broke through to the ridge on 9 May. ([page](https://en.wikipedia.org/wiki/Second_Battle_of_Artois)) | Holds the pillboxes and does not charge across the open at the start. | Targets; a short counter-attack on guns without cover or on a lost pillbox. | `brief` "take the pillboxes"; `goal.line`; `story` "the Germans hold Vimy Ridge". |
| `battery` "Battery" behind the ridge | Holds: artillery behind the front fires and does not advance. | Stays behind the ridge, out of sight until scouted. | What it fires at. It must not move forward or away. | `brief` "their battery behind the ridge"; `goal.guns`; `hint.airship` "that finds their battery". |
| `reserve` "Reserve", group `rail` | Comes later: German reserves arrived before the French ones and drove the attackers back about half the way (same page). That they came by train here is not checked (unsure). | Appears only after the second pillbox, with its warning, and attacks at once; it does not stand through a quiet start. | Way and targets (flank or back). | `brief` "watch your flank: their reserves come by train"; `goal.rail` "Beat their reserves". |
| `reserve`, group `raid` (round 18) | Nothing recorded: horsemen slipping behind a trench front is a device of the game. | Comes from the woods behind the player and goes for the rear, the commander above all, or the warning is empty. | Way through the woods; turning on weak troops met on the way. | `brief` "Guard your commander against raiders." |

The `brief` of this mission also says "In reality there was no breakthrough": that stays true whatever the sides do.

## Rules that the pilots show (proposal)

- A side that history had holding a position needs an order for the whole mission, mostly `Hold(area, leash)` (strikes out a
  little and comes back), not only the quiet start: after round 8 a free side may leave the post.
- Arrivals that a text announces need `Assault` from the moment they appear.
- An ally who opened the battle needs its order from round 1.
- Arrivals before round 9 fall into the quiet start: without an order they stand where they appear.

## Alexander

`alexander_05` is in the pilots. Today's roles and orders are named in brackets only where they matter for the AI.
History rests on `research/02-alexander.md`; page checks are named.

### alexander_01, Chaeronea (August 338 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `father` "Philip's wing" (ally) | Fought from the start of the battle on the right against the Athenians; gave ground, which drew them on and opened a gap (deliberate retreat is disputed, unsure). ([page](https://www.livius.org/articles/battle/chaeronea-338-bce/), research) | Engages the Athenian side and does not leave the player alone; does not win the player's fight for them. | A step back that draws the Greeks on; targets. | `brief` "Your father leads the right wing and watches" (already false today: the side is `assault`). |
| `greeks` "Athens and Thebes", group `greeks` | Stood across the plain; the Athenians followed Philip's retreating wing forward. | Holds at first, then comes out towards the fighting (today: round 4). | When and where it presses; targets. | `goal.wing` "Break the Greek wing"; `story` "Their army blocks the way at Chaeronea". |
| `greeks`, group `band` (Sacred Band) | Held its place and was destroyed where it stood. The stone fort is (game). | Never leaves the fort and never flees. | Targets; a strike of a step from the post. | `brief` "who have never run"; `goal.band` "at the stone fort". |

### alexander_02, The Granicus (May 334 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `persians`, group `horse` | Waited on the far bank and fought the Macedonians as they came out of the river; the cavalry was beaten and fled. | Waits behind the river; does not cross to the player's side; falls on those who get over. | Which ford it meets; targets; breaking away when beaten. | `brief` "Behind this water waits the first Persian army, looking for your helmet", "beat their horse"; `goal.horse`; `hint.ford`. |
| `persians`, group `camp` (Greek mercenaries) | Stood behind the cavalry, took no early part, were surrounded and cut down. A camp as their post is (game). | Stays at the camp and does not come to the fords. | Targets; a short strike from the post. | `brief` "take their camp"; `goal.camp`. |

### alexander_03, Issus (November 333 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `darius`, group `line` | Stood behind the river Pinarus and let Alexander attack; horse near the sea attacked Parmenion's wing; the line broke and Darius fled. | Stays at the river or narrows; no march through them to the player's start. | A push at the crossing; targets; counter-attack on those who get through. | `brief` "the valley is narrow, and his numbers get in their own way. Break through"; `hint.narrow` "only a few of them can reach you"; `goal.narrows`. |
| `darius`, group `guard` and the tent | Royal guard with Darius; Darius fled, the camp with his family was taken. No Darius unit in the game. | Stays at the tent. | Targets; a short strike from the post; fleeing when the line is gone. | `brief` "take his tent"; `goal.tent`. |

### alexander_04, Tyre (332 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `tyre`, walls, city and troops | Held the island for about seven months; never attacked Alexander's land positions in force (unsure). | Stays on the island; never marches down the mole to the player's town. | Who shoots at engines and mole; a sortie of a few steps. | `brief` "stands in the sea", "bring the land to it. Keep your own town safe"; `goal.city`. |
| `tyre`, group `navy` | Fought back at sea: burned the siege works on the mole with a fire ship and made a sally with galleys; was then shut in by the large fleet. ([page](https://en.wikipedia.org/wiki/Siege_of_Tyre_(332_BC)), research) | Stays in Tyrian waters, takes on galleys that come; a sally against ships or engines near the island is right. | When to sally, targets, drawing back. It should not hunt to the player's harbour from round 1 (game judgement). | `brief` "Win the sea first"; `goal.sea` "Sink the Tyrian galleys" (a navy that hides or sails off blocks the stage); `goal.ships` "Lose no galley". |

### alexander_06, Gaugamela (1 October 331 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `parmenion` (ally) | Held the left, hard pressed and nearly surrounded; called for help. ([page](https://en.wikipedia.org/wiki/Battle_of_Gaugamela)) | Holds its ground, survives for a while on its own, does not ride off with the player. | Targets; short counter-charges. | `brief` "Parmenion holds your other side"; `lose.2` "Parmenion's wing falls before the gap opens". |
| `persians`, group `left` (Bessus's horse) and `flank` | The Persian left (opposite Alexander) rode wide to stop Alexander's move to the side; this opened the way to Darius. The right under Mazaeus attacked Parmenion. (same page) | Horse comes early at both wings; some of it follows the player's riders out to their side. | Targets and timing. | `brief` "Lead your riders to the far side, away from him: the Persians follow and a gap opens". |
| `persians`, group `chariots` | Charged early; the Macedonians opened lanes and dealt with them. (research) | Charges early. | Targets. | none |
| `persians`, group `centre` | Stood with Darius; partly pressed the phalanx; fled when Darius fled. | Does not charge the player before the gap; after it, stays off the direct way to the tent (drawn to the fighting wing). | Targets in reach. | `hint.gap` "Do not charge the centre before the gap is there"; `goal.king`. |
| `persians`, group `guard` and the tent | Darius fled; his guard and Greek mercenaries went with him. | Stays at the tent. | Targets; a short strike. | `brief` "ride at the Great King's tent"; `goal.tent`. |

The camp raid by Persian horse is not in the mission. On the map Parmenion is south and the player faces east, so
Parmenion stands on the right, not the left as in history; no text says left or right.

### alexander_07, The Jaxartes (329 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `scythians`, group `bank` | Jeered and shot across the river; catapults drove them back; after the crossing they turned to circling attacks and then fled. (research) | Waits on the far bank and does not cross; falls back under the catapults, then turns back and attacks, not flees for good. | Targets; how far back before turning. | `brief` "They jeer from the other bank", "beat their riders when they turn back"; `goal.bank`; `goal.turn`; `hint.reach`. |
| `scythians`, group `far` | Reserve riders (part of the same army); a separate body is (game). | Comes only with the turn. | Way and targets. | `goal.turn`. |
| `scythians`, group `raid` (round 1, warned) | Nothing recorded of Scythians crossing lower down (game). | Comes early and goes for the catapults, or their loss rule is empty. | Way; which catapult; engaging the escort. | `brief` "Lose your catapults on the way and it is over". |

### alexander_08, The Raids of Spitamenes (329-328 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `raiders` (three waves) | Spitamenes' horsemen raided and avoided pitched battle; besieged Maracanda, attacked in Bactria. Villages and towers are (game). ([page](https://en.wikipedia.org/wiki/Spitamenes)) | Come when warned and go for the villages; a count of 8 quiet rounds must be hard to get. | Which village; breaking off from strong defenders and returning. | `brief` "he burns a village and is gone"; `goal.villages`; `hint.smoke`; `goal.towers`. |
| `spitamenes`, camp | Never caught by Alexander: beaten by Coenus at Gabae (December 328 BC), then killed by nomad leaders who sent Alexander his head. (same page) | Stays at the camp until attacked, or the last stage cannot be done. | Targets; moving within the camp. | `brief` "He will grow bold, and then you catch him"; `goal.catch` "Catch Spitamenes at his camp" (both contradict history). |

### alexander_09, The Hill Forts (327 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `hills`, two forts | Hill peoples north of the Cophen defended strongholds (Massaga, Aornos); the two forts are (game). (research) | Stay in their forts. | Targets; a short strike from the wall. | `brief` "Take the two forts"; `goal.forts`. |
| `sally` (after the first fort, warned) | A counter-attack at this moment is (game). | Comes down the northern way and goes for the carts, or the warning is empty. | Way; turning on troops met. | `hint.carts` "Guard your carts once the first fort falls"; `goal.carts`; `lose.2`. |

### alexander_10, The Hydaspes (May 326 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `craterus` (ally) | Stayed at the main camp opposite Porus and crossed once the battle had turned. ([page](https://www.livius.org/articles/battle/hydaspes/)) | Does not cross or fight before the elephants are broken. | Route (in the game only the upper ford leads over), targets. | `act.surrender`; `goal.ford`. |
| `porus`, group `elephants` | Stood in front of the infantry and advanced into the Macedonians. (same page) | Waits until men stand on the bank, then comes first. | Targets; spacing. | `brief` "The king waits across the river with elephants"; `act.elephants` "The king sends his elephants"; `hint.bows`. |
| `porus`, group `front` | Infantry behind the elephants; surrounded at the end. | Stands behind the elephants; everything commits once they break. | Targets; closing up. | `act.surrender` "Porus throws in everything"; `goal.ford`. |
| `porus`, group `wings` (horse, archers) | Cavalry and chariots on the wings; Porus moved all of them to meet Alexander's cavalry, Coenus took them in the rear. (same page) | Engage once the player is across. | Which side; targets. | none |
| `porus`, `king` and `guard` | Porus fought on his elephant in the battle and surrendered, wounded, only when the army was destroyed. (same page; elephant: Arrian, not read, unsure) | Today they stay behind the fortress; a king who runs off the map would empty the goal. | Targets; how the guard stays round him. | `brief` "beat him until he yields"; `goal.surrender`. |

## Frederick

`frederick_06` is in the pilots. History rests on `research/06-frederick.md`; page checks are named.

### frederick_01, Mollwitz (10 April 1741)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `horse` "Prussian horse" (ally) | Routed by the Austrian cavalry; the king was caught in the rout and left the field on Schwerin's advice. ([page](https://en.wikipedia.org/wiki/Battle_of_Mollwitz)) | Runs when the charge comes; does not turn and save the day. | Way off the field. | `brief` "Your cavalry is running". |
| `cuirassiers` "Austrian horse" | Charged first, scattered the Prussian horse, charged the infantry again and again; its general Römer fell. (same page) | Charges from round 1. | Which part of the line; renewing the charge. | `goal.charge`; `hint.stand` "Stand still and let them walk into your fire". |
| `foot` "Austrian foot" | Stood in line; the Prussian infantry advanced on it, and it broke and withdrew. (same page) | Does not rush the line in the first rounds; can be beaten by advancing on it. | Targets; a limited advance; answering guns; withdrawing. | `goal.drive` "Drive the Austrians from the field". |

### frederick_02, Chotusitz (17 May 1742)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `austria`, group `first` | Daun's infantry stormed Chotusitz from house to house and set it on fire. ([page](https://en.wikipedia.org/wiki/Battle_of_Chotusitz)) | Attacks the village from round 1. | Way in, targets. | `brief` "Hold the village until he is back"; `goal.village`; `lose.1` "Chotusitz is lost" (in truth the village was largely lost and burning when the king struck). |
| `austria`, group `line` with cannons | Followed up and fought outside the village; broke when the king's infantry struck its flank; withdrew. (same page) | Comes later than the first assault; does not march off before the vanguard is in. | Timing after that, targets, withdrawing when beaten. | `goal.flank` "Break the Austrian line"; `hint.hold`. |

The `vanguard` (round 5) is the player's own units, not a computer side.

### frederick_03, Hohenfriedberg (4 June 1745)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `saxons` | Attacked at dawn on the left wing; stood firm for about two hours, then retreated around 7 a.m. without help. ([page](https://en.wikipedia.org/wiki/Battle_of_Hohenfriedberg)) | Holds its ground and fights alone. | Targets; short counter-strikes. | `brief` "Fall on them at first light"; `goal.saxons`; `hint.saxons`. |
| `austria` | Still assembling while the Saxons fought; then defended in line against the Prussian attack until the dragoon charge broke it. It did not attack the Prussian army. (same page) | Stays apart until the Saxons are done or late; may defend and counter-charge. | Cavalry strikes near its line; targets. | `brief` "before the Austrians are ready"; `goal.austrians`. |

### frederick_04, Soor (30 September 1745)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `battery` on the height | Fired on the Prussian camp from the Graner-Koppe; counter-attacked the first assault; was taken. ([page](https://en.wikipedia.org/wiki/Battle_of_Soor)) | Stays on the height. | Targets; a short counter-attack downhill. | `brief` "on the height above your camp with all their guns. There is only one answer: up"; `goal.guns`; `hint.guns`. |
| `austria`, group `field` | Had planned a surprise, then stood on the defence, and collapsed after the height fell; withdrew. (same page) | Does not storm the camp; can be driven off. | Targets; counter-charges near its line; withdrawing. | `goal.field` "Drive off the rest". |
| `hussars` (second stage, warned) | Austrian hussars broke into the Prussian camp and plundered the baggage (background knowledge; the page check did not show it, unsure). | Ride for the camp, not only for the nearest troops, or the camp star is empty. | Way; which building. | `goal.camp` "Keep your camp: no building lost". |

### frederick_05, Lobositz (1 October 1756)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `saxons` | Shut in at Pirna; tried late to get across the Elbe, did not fight a sortie against the Prussians, and about 18,000 surrendered in mid-October. ([page](https://en.wikipedia.org/wiki/Siege_of_Pirna)) | (game) Stays in the camp until the column is fought or late, then one sally. | Its moment and targets. | `brief` "then throw back the Saxon sortie", "trapped at Pirna"; `goal.camp` "Throw the Saxon sortie back into the camp". |
| `relief` "Relief column" | Browne stood at Lobositz, held, and withdrew in good order by night; later took a small force down the other bank of the Elbe, which the Saxons missed. ([page](https://en.wikipedia.org/wiki/Battle_of_Lobositz)) | (game) Marches for the camp and can be stopped at the river. | Passage, targets, how hard it pushes through. | `brief` "An Austrian column is coming to free it"; `goal.relief`; `goal.river`; `lose.1`; `hint.column`. |

### frederick_07, Kolin (18 June 1757)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `heights`, group `battery` | Held the heights; the first Prussian attack gained ground near Krzeczor (unsure). | Stays on its height; can be taken. | Targets; a short counter-attack. | `brief` "Destroy their first battery"; `goal.try`. |
| `heights`, group `ridge` | Held the ridge against repeated attacks. | Never gives up the ridge or follows far. | Targets. | `brief` "You cannot beat the rest". |
| `cavalry` "Austrian horse" | Charged at the end of the day with the Saxon horse and sealed the defeat; the Prussians got away behind a rearguard (unsure). | Waits, then attacks once the way home begins. | Way and targets. | `brief` "bring the army home"; `goal.home`; `hint.home` "Leave a rearguard at the ford". |

### frederick_08, Rossbach (5 November 1757)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `column` "French and Imperials" | Marched round the Prussian flank in column, sure of a retreat; Seydlitz and the guns hit the head; some cavalry fought, then the army fled. (research) | Keeps marching to the farm at first and does not form up and attack from round 1; turns to fight only once badly hit. | Targets; turning to fight; fleeing when broken. | `brief` "They march past you in a long column", "before they reach the far farm"; `goal.column`; `hint.head`; `lose.1`. |
| `farm` "Farm guard" (a house only, not at war) | Nothing (game). | Nothing. | Nothing. | `place.farm`. |

### frederick_09, The Bakery of Neumarkt (4 December 1757)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `garrison` with the bakery | Surprised in the town by the Prussian vanguard; the bakery and several hundred Croats were taken. (research, search summaries) | Stays in Neumarkt. | Targets; short strikes; fleeing. | `brief` "The Austrians bake at Neumarkt. Take their ovens"; `goal.bakery`. |
| `croats` | Light troops; prisoners at Neumarkt. Raids from outposts are (game). | Come out early to meet the army. | Way, targets, falling back. | `hint.bakery` "Let the outposts come to you and beat them". |
| `corps` "Austrian corps" beyond the stream | Nothing recorded of a corps barring the road (game). | Stays across the road until shot at. | How it fights once struck. | `goal.march` "Break the corps and bring 18 units to the watchtower". |
| `tower` (a building only) | Nothing (game). | Nothing. | Nothing. | `place.watchtower`. |

### frederick_10, Leuthen (5 December 1757)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `zieten` (ally) | Fought Nádasdy's horse beside the main attack at Sagschütz; also met Lucchesi later. (research; [page](https://en.wikipedia.org/wiki/Battle_of_Leuthen)) | Waits at the southern end until the march is there (or the attack is head-on). | Targets. | `hint.march`. |
| `driesen` (ally) | Held back, then charged Lucchesi's cavalry. (same page) | Comes only when the Austrian horse moves. | Moment and targets. | none |
| `austria`, group `left` | Nádasdy's wing, open flank at Sagschütz; its allied troops ran early; broke. (same page) | Stays at the southern end until struck; no march against the player's start. | Targets; short counter-strikes. | `brief` "Their line runs for miles ... strike at Sagschütz"; `hint.march` "Do not attack their centre"; `act.village` "You are on their flank". |
| `austria`, group `centre` | Held, then swung round to form a new front at Leuthen. | Stays until the flank attack, then turns to Leuthen. | Targets, timing. | `goal.village` "Take Leuthen"; `hint.feint`. |
| `austria`, group `right` | Lucchesi's side: believed the feint and was reinforced; later turned south to Leuthen. | Reacts visibly to the feint without leaving its end for the player's side. | How far it shifts. | `act.march` "The feint works". |
| `austria`, group `horse` | Lucchesi's cavalry tried to take the Prussian flank late and was thrown back. (same page) | Charges only late. | Targets. | none |
| `austria`, `general` and `guard` | Charles withdrew with the beaten army to Breslau; he did not fall. (same page) | The guard stays round him; he does not lead attacks. | His place behind the line. | `goal.village` "break their army". |
| `austria`, `reserve` (head-on only, warned) | A punishment of the game: the historical reserve went to the right after the feint (game). | Comes only for a head-on attack, and attacks. | Way and targets. | `hint.feint` "Head-on, their whole line falls on you". |

## Foch

`foch_05` is in the pilots. History rests on `research/08-ww1.md`, which is thin on single actions; page checks are named.

### foch_01, Lorraine (August 1914)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `ridge` "Ridge guard" | Held prepared ground, then counter-attacked on 20 August and drove the French back. ([page](https://en.wikipedia.org/wiki/Battle_of_the_Frontiers)) | Stays behind the wire at first; the machine guns never come out. | Targets; going out after unprotected guns. | `brief` "Machine-gun teams behind the wall will not let you pass"; `goal.guns`. |
| `ridge`, group `sortie` | Part of the same counter-attack. | Counter-attacks when the guns are hit or late (today round 12), with its notice. | Way through the gap, targets. | `notice.sortie` "The heights fight back: infantry is attacking". |
| `flank` "Flank corps" (warned) | XX Corps covered the retreat under the German counter-attack; a corps coming out of a wood to close one ford is (game). | Comes down from the wood and attacks; closes the ford only if fewer than 3 stand before it, after the announced rounds. | Targets before that. | `brief` "before the troops from the wood close the ford"; `notice.closing`, `notice.lastRound`; `hint.rearguard`; `arrival.flank`. |

### foch_02, Nancy (late August and September 1914)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `column` escort (group `column`) | Rupprecht's Sixth Army got more heavy artillery for the attack on the Grand Couronné (4-13 September). A column of siege howitzers that can be caught on the road is (game). ([page](https://en.wikipedia.org/wiki/Battle_of_Grand_Couronn%C3%A9)) | Goes with the guns and does not run ahead to the city. | Screening, short strikes. | `hint.guns`. |
| `column`, group `guns` | Heavy guns shelled from a distance (game as a march). | Rolls towards Nancy and stays behind its escort; no charge. | Path, what it shells. | `brief` "Their heavy howitzers are rolling toward Nancy"; `goal.guns`. |
| `sixth`, assault | Attacked both sides of Nancy from the night of 3/4 September and gave up from 8-10 September. (same page) | Makes for the city, warned. | Way, targets. | `brief` "hold against the assault that follows"; `goal.assault`. |
| `sixth`, horse behind the city | Nothing recorded (game). | Comes warned and goes behind the city. | Way; farms or units. | `goal.farms`. |

### foch_03, The Saint-Gond Marshes (September 1914)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `second` "Second Army", columns | Germans attacked Foch's Ninth Army at the marshes and pushed it back (Hausen's army on 8 September), then withdrew. ([page](https://en.wikipedia.org/wiki/First_Battle_of_the_Marne)) | Attacks from the east over the causeways. | Which causeway, timing. | `brief` "Three causeways cross the marsh: stop them there"; `hint.reserve`. |
| `guard` "Guard division" | The Prussian Guard attacked at the marshes (unsure). The way round the southern edge is (game). | Comes warned round the flank and attacks. | Targets. | `brief` "Their guard will come round your flank"; `goal.guard`. |
| `guard`, group `raid` (round 14) | Nothing recorded (game). | Goes for the commander, or the warning is empty. | Way. | `brief` "Guard your commander against raiders". |
| `village` "Village garrison" (with `exits`) | No German garrison waiting beyond the marsh is recorded; the Germans left and the French followed. (game) | Stays behind the marsh. | When the posts strike back. | `goal.village` "Take the village behind the marsh"; `place.marsh_village`. |

### foch_04, The Yser (October 1914)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `belgians` (ally) | Held the Yser with French help; opened the sluices at Nieuwpoort, 26-30 October. ([page](https://en.wikipedia.org/wiki/Battle_of_the_Yser)) | Holds the line by the river; no advance. | Targets. | `brief` "before the line breaks"; `goal.allies`. |
| `british` "British corps" (ally) | No British corps held the Yser: the British army fought further south; on the Yser were British ships, and French troops (42nd Division, marines) beside the Belgians. (same page) | (game) Holds its ground. | Targets. | `brief` "Belgians, British and French hold the last corner"; `goal.allies`. |
| `fourth` "Fourth Army" | Attacked from 18 October; withdrew on the night of 30/31 October when the flood rose behind it. (same page) | Attacks from the start; gone once the keepers reach the sluice. | Where it breaks through. | `brief` "the sea can drown the plain"; `goal.water`. |
| `dike` howitzers and their troops | Stranded guns after the flood are (game). | Stays on the dike. | Targets. | `goal.out` "Destroy the 4 howitzers they left behind". |
| `dike`, group `post` at the sluice | The Germans never reached the sluices at Nieuwpoort (game). | Stays between the army and the sluice house; does not hunt the keepers far. | Sortie on unprotected guns; targets. | `hint.fleet` "Lead the keepers along the coast"; `lose.1`. |

### foch_06, The Somme (September 1916)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `british` (ally) | Was attacking, not cut off; used the first tanks on 15 September at Flers. (research) | (game) Holds the village until the army arrives. | Targets. | `brief` "Your British ally is pinned between two lines"; `hint.walls` "the British cannot hold for ever". |
| `first` "First line" | Held trench lines and lost some ground. | Stays in its line. | Sortie on unprotected guns; targets. | `hint.walls` "Howitzers break the walls". |
| `second`, group `ring` | Germans counter-attacked often; a ring round a British force is (game). | Presses the British without overrunning them before help can come. | Targets, timing. | `goal.reach`; `goal.tanks`. |
| `second`, `counter` (warned) | Counter-attacks were usual; this one in the army's back is (game). | Comes warned and attacks. | Way, targets. | `goal.back` "Destroy the counter-attack". |
| `second`, `raid` | Nothing recorded (game). | Goes for the start line and the commander. | Way. | `brief` "Guard your commander against raiders". |

`brief` also says "In reality there was no breakthrough": keep it true.

### foch_07, Amiens in Danger (March 1918)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `british` "British Fifth Army" (ally) | Had been broken back since 21 March; held what it could. (research) | Stays on its flank and survives if helped. | Targets. | `goal.british` "The British corps survives". |
| `australians` (ally, late) | Came up and helped to stop the advance before Amiens (unsure); retook Villers-Bretonneux on 24-25 April (unsure). | Come late from behind and hold before the town. | Targets; short counter-attacks. | none |
| `villages` garrisons | The villages before Amiens fell to the German advance and were fought over (unsure). | Stay in the villages. | Sortie on unprotected guns. | `goal.villages`; `brief` "Take back the two villages". |
| `eighteenth`, waves `first`, `second`, `last` (warned) | The Eighteenth Army pushed west and was stopped short of Amiens (unsure). | Attacks towards Amiens when it appears. | Way, targets. | `brief` "while their waves press on the town"; `goal.wave`; `hint.villages` "leave a guard at home". |

### foch_08, The Chemin des Dames (May 1918)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `americans` (ally, late) | Stopped the Germans on the Marne in early June (2nd and 3rd Divisions); did not cross to attack gas guns. ([page](https://en.wikipedia.org/wiki/Third_Battle_of_the_Aisne)) | Help at the river. | Targets; how far they go forward (today they advance deep east). | none |
| `seventh` "Seventh Army" | Broke through on 27 May, was over the Aisne in under six hours and went on to the Marne. (same page) | Follows at once and hard. | Way, which crossing. | `brief` "the line is gone. Fall back over the river"; `goal.back`; `lose.1`. |
| `gas` guns and `escort` (last stage) | Gas opened the bombardment on 27 May. (same page) Guns that follow and are then hunted are (game). | Appear only when the army is back; come within range. | Where they fire from. | `brief` "silence the gas guns that follow"; `goal.gas`; `hint.gas` "Your cannons reach farther". |

### foch_09, Out of the Forest (18 July 1918)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `corps` "British and Italians" (ally) | Fought on the far side of the bulge near Reims; the Italians held a heavy German attack. ([page](https://en.wikipedia.org/wiki/Second_Battle_of_the_Marne)) | Hold their ground. | Targets. | none |
| `spear` "Spearhead" | Had stalled by 17 July; after the flank blow of 18 July it pulled back, ordered to retreat from 20 July, and got away to the Aisne and Vesle. (same page) | Does not fall on the army before it is struck; can be cut at the crossing. | Targets; pressing south (today it advances on the allies); turning back. | `brief` "Their spearhead has crossed the Marne ... cut the crossing behind them"; `goal.trapped` "Destroy the trapped spearhead". |
| `field` "Airfield guard" | An airfield as the flank objective is (game). | Stays at the airfield. | Sortie on unprotected guns. | `goal.flank`; `brief` "take their airfield". |
| `relief`, main force (warned) | German reserves kept the flank open for the retreat (unsure). | Comes warned and fights for the crossing. | Way, targets. | `goal.relief` "Beat the relief force". |
| `relief`, `raid` (round 30) | Nothing recorded (game). | Goes for the commander's side. | Way. | none |

### foch_10, The Last Offensive (August to November 1918)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `british` (ally) | Led the attack at Amiens on 8 August and broke the Hindenburg Line in late September. (research) | (game) Advances only after the visit to headquarters. | Targets. | `brief` "Visit the British and American headquarters to bring their armies in"; `goal.allies`. |
| `americans` (ally) | Attacked in the Meuse-Argonne from 26 September, not at Amiens (unsure for the date). | (game) Advances only after the visit. | Targets. | same; `hint.pershing`. |
| `army`, group `amiens` and pillboxes | Surprised on 8 August and driven back; fought on the defence. | Stays at the pillboxes until struck. | Local counter-attacks (today the whole group storms). | `brief` "Amiens first"; `goal.pillboxes`; `act.battle` "The pillboxes before Amiens stand in your way". |
| `army`, group `argonne` | Defended the Argonne; did not attack Amiens from there. | (history) Stays in the wood until attacked. Today it storms as soon as the battle stage opens. | Targets; counter-attacks near the wood. | `brief` "then the Argonne"; `goal.argonne` "Destroy their reserve in the Argonne". |
| `army`, group `last` (warned) | No German attack on Amiens in this phase (game). | Comes warned and goes for the city, or the warning is empty. | Way. | `lose.1` "Your city is taken". |
| `army`, `garrison` and `general` | Held the Hindenburg Line until it was broken; no fortress with a general who falls (game). | Stays at the line. | Sortie on unprotected guns. | `goal.line`; `act.decision`. |

## Caesar

History: `docs/concept/campaign_lives/research/04-caesar.md`. Keys are under `campaign:<mission>`.

### caesar_01, The Pirates (75 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `friends` "Friendly harbours" | Caesar manned ships at Miletus, one port; two harbours are (game). | Stay put, never fight, give their galley when reached. | Nothing of weight. | `brief` "Fetch ships from two harbours"; `goal.harbours`; `waiting.first`, `waiting.second`. |
| `pirates`, group `squadron` | Caesar took the pirates while they still lay at their island (unsure). No sea battle is told in detail (unsure). | Waits at its station; does not sail out to the harbours or the town before the player has ships. | Turning on galleys that come close; targets. | `brief` "find their island"; `goal.sink`; `hint.sail` "Sink their ships before you land." |
| `pirates`: tower and men ashore | Were captured (later crucified); no tower (game). | Holds the haven. | Targets; a short sortie against a landing. | `goal.tower` "Take the pirates' tower". |
| `raiders` "Pirate raiders" (arrive in stage `haven`) | Nothing recorded (game). | Comes after its warning and attacks at once. | Way and targets (ships or town). | `brief` "If your town falls, it is over"; `goal.ships` "Lose no galley". |

### caesar_02, Bibracte (58 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `helvetii`, group `column` | Turned back from the march and attacked up against Caesar on his hill; driven back. | Comes against the hill early; the player waits on it. | Moment within a few rounds; way up; targets. | `brief` "Hold the hill camp"; `goal.column` "Hold the hill until the first attack breaks". |
| `helvetii`, group `flank` (arrives) | Boii and Tulingi struck the Roman flank; the third line turned to face them. | Appears after its warning while the column still fights and attacks the side or rear at once. | Way and targets. | `goal.flank` "Throw back the flank attack"; `hint.wood` "a second force is coming." |
| `helvetii`, group `carts` | Defended the wagons until late in the night; the camp was taken (unsure for the details). | Stays with the carts; does not join the march on the hill. | Targets; a short sortie. | `brief` "with its carts"; `goal.camp` "Take the cart camp". |

### caesar_03, The White Cliffs (55 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `britons`, group `beach` | Met the landing on the shore with horse, chariots and foot; were driven off and asked for peace (unsure for the details). | Contests the landing from the beach; does not cross the water to the player's town. | Targets; giving ground inland once beaten. | `brief` "Land on the flat beach, hold it"; `goal.land`. |
| `britons`, group `fort` | No hill fort was taken in 55 BC; the storming of one belongs to 54 BC (unsure). The fort here is (game). | Stays in the fort. | Targets; a short sortie. | `goal.fort` "Take the Britons' hill fort". |
| `chariots` "British chariots" (arrive) | Fought at the landing and later fell on a legion out foraging and on the camp (unsure). | Come after their warning and attack the landed men. | Way, hit and fall back, targets. | `goal.hold` "Hold the beach for 6 rounds"; `hint.guard` "Keep a guard by the ships." |

### caesar_19, Gergovia (52 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `heights` "Arverni on the heights" | Held the heights; when the legions pushed too far the Gauls came back in strength and drove them down (repulse, about 700 men and 46 centurions lost by Caesar's count). | Holds the outwork until it falls; then presses the player back down. It does not attack the Roman town from the start. | Which units counter-attack, when, how far they follow. | `brief` "Vercingetorix waits on the heights"; "There is no shame in going back."; `goal.take`; `goal.home`. |
| `aedui` "Aedui" | Sent up on the right to draw off the enemy; the legions took them for Gauls. They did not fight Caesar in this battle; they joined the rising afterwards (unsure). The turn during the battle is (game). | Stands along the short way; friendly first, turns only in the way back. After turning it bars the short way and leaves the second open. | Targets once hostile. Must not follow to the town or block the second way. | `brief` "The Aedui stand along the short way. For now they are friends."; `hint.ways` "a second way down, away from the Aedui". |

### caesar_05, Alesia (52 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `germans` "German riders" (ally) | German horse in Caesar's pay won the cavalry fight before the siege and fought in the sorties against the relief. | Does not ride into the town or the relief alone at the start; fights with the player. | When to charge (early help against the relief is historical). | No text names them. |
| `alesia` "Vercingetorix": garrison of the town | Stayed inside the ring; the town was not stormed, it surrendered. | Holds the town. | Targets. | `brief` "Vercingetorix is inside"; `goal.take` "Take Alesia". |
| `alesia`, group `sally` | Sallied against the inner ring at the same time as the relief attacked from outside. | Comes from inside while the relief attacks, not long before or after. | Which gap; targets; falling back. | `hint.relief` "The relief comes from outside the ring, the sally from inside." |
| `alesia`, group `last` (Vercingetorix and his best) | No sally after the relief had gone: he surrendered (game). | As the game is told: stays in the town until the relief is gone, then attacks. | Way and targets. | `act.town` "Vercingetorix makes a last sally." |
| `relief` "The relief army": `front`, `upper`, `lower` | A very large army from all Gaul under several leaders (Commius one) attacked the outer ring several times, at last at its weak point; beaten, it scattered. | Waits outside until the ring closes (or the alarm round), then storms the outer ring; runs when broken. | Which section first, pauses, where on the ring. | `brief` "all Gaul is coming to free him. Close the ring, then look outward."; `act.relief` "The ring is closed. The relief army attacks."; `goal.relief`. |
| `relief`: general and `guard` | No single general (game). | Stay at the back; flee with the army. | Where at the back. | `goal.relief`. |

### caesar_06, The Rubicon (49 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `pompeians`: small posts in the towns | Ariminum was occupied without a fight. | Stand; do not march against the player. | Targets; giving way. | `hint.open` "Walk into the open towns."; `goal.ariminum`. |
| `pompeians`, group `corfinium` | Ringed about a week, gave up without a storm; its own men handed over their commander. | Stays at Corfinium; breaks early, after few losses. | Targets; surrender or flight. | `hint.open` "Corfinium you have to attack."; `goal.corfinium`. |
| `pompeians`, group `port` (Brundisium) | Held the town while Pompey shipped his army away (17 March). | Stays at the harbour or leaves by sea; does not go inland. | Targets; the moment of leaving. | `brief` "reach the harbour of Brundisium"; `goal.brundisium`. |

### caesar_07, Pharsalus (48 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `allies` "Allied riders" (ally) | Caesar's small cavalry met Pompey's on the open wing and gave way. | Stays on the wing by the watch tower; does not charge Pompey's line in round 1. | Meeting the horse when it comes, giving ground. | No text names them. |
| `pompey`, group `foot` | Stood and waited for Caesar's attack, on Pompey's order. | Does not advance at the start; fights once the player comes on. | Targets; the moment within that rule. | `brief` "then advance". |
| `pompey`, group `horse` (Labienus) | Charged round the open wing and was thrown back by the cohorts Caesar held back; it fled. | Attacks the player's right early, by the watch tower. | Round of the charge; way; targets. | `brief` "Labienus... leads his riders round your open wing"; `hint.wait` "Keep the men at the watch tower until the riders come."; `goal.horse`; `act.horse`. |
| `pompey`: `guard` and general | The camp was defended briefly; Pompey rode away and fled to Egypt. | Guard holds the way in. Pompey does not attack; he flees, he should not die here. | When to flee. | `goal.camp`; `act.camp` "The way to his camp is open."; caesar_08 `story` "Pompey fled to Egypt". |

### caesar_08, Alexandria (48-47 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `fleet` "Egyptian fleet": galleys | Caesar burned the ships in the harbour; further fights at sea followed (unsure). | Stays in the harbour waters before the island. | Targets; short moves to meet the galleys. | `hint.sea` "Sink the galleys first"; `goal.fleet`. |
| `fleet`: tower and men at the lighthouse | Caesar fought for Pharos; accounts differ on whether he kept it. | Holds the lighthouse. | Targets. | `goal.light` "Take the lighthouse"; `brief`. |
| `ptolemy` "Army of Ptolemy" (waves) | Besieged the palace quarter and attacked it again and again. | Each wave comes after its warning and attacks the palace at once. | Way, gap, targets. | `brief` "hold the palace until help comes"; `goal.palace`. |
| `mithridates` "Mithridates" (ally, arrives) | Came overland with a relief army; the war ended on the Nile. | Arrives late, from the land side, and goes for Ptolemy's men. | Way and targets. | `brief` "until help comes"; `goal.palace` "until the relief arrives". |

### caesar_09, Thapsus (46 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `scipio`, group `elephants` | On the wings; under arrows and slingstones they turned on their own side; some cohorts stood against them. | Comes out early against the player's lines. | Round, way, targets; panic. | `brief` "Scipio comes to free Thapsus, with elephants"; `goal.elephants`; `hint.bows`. |
| `scipio`, group `foot` and the camp | Still drawing up when Caesar's men attacked; the camps fell. | Stays at the camp. | Targets; a short counter-attack. | `brief` "take his camp"; `goal.camp`. |
| `juba` "King Juba" (arrives) | Had joined Scipio weeks before and had his own camp; he did not arrive during the battle. The late arrival is (game). | As told: comes only if the camp still stands in round 20, then attacks at once. | Way and targets. | `brief` "take his camp before round 20, or King Juba joins him"; `goal.fast`. |

### caesar_10, Munda (45 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `pompeians`, group `line` | Held the high ground before the town; a hard, long fight. Labienus turned men to meet Bogud, the legions took it for flight and broke. | Waits on the heights; does not cross the stream. Turns back only in part and only because of Bogud. | A charge downhill when the player is close; how many turn back. | `brief` "Gnaeus... holds the heights"; `act.line` "Their line waits on the heights."; `goal.line`; `hint.bogud`. |
| `pompeians`: `guard` and Gnaeus | Gnaeus escaped and was killed later. | Stays at the camp; flees. | When to flee. | `goal.camp`. |
| `bogud` "King Bogud" (ally, arrives) | His Moorish horse broke through on the flank into the Pompeian rear (camp or rear, accounts differ). | Comes round behind the line and threatens the camp so that the line reacts. Does not take the camp for the player. | Way, targets, how close he goes. | `hint.bogud` "Hold your line until Bogud attacks the camp; then push." |

## Hannibal

History: `docs/concept/campaign_lives/research/03-hannibal.md`. Keys are under `campaign:<mission>`.

### hannibal_01, The Oath (229 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `near` "Near hill village" | Hamilcar was subduing Iberian peoples; this village is (game). | Holds its village. | Targets; a short sortie. | `brief` "win two villages"; `goal.near`. |
| `far` "Far hill village" | (game). | Stays beyond the river until the player crosses, then comes down to the ford. | Way and targets. | `hint.ford` "The far village will come down to meet you."; `goal.far`. |

### hannibal_02, Saguntum (219 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `saguntum`: `wall`, `keep` | Held out about eight months; the town was stormed. | Stays behind the wall and in the citadel. | Targets; manning a breach. | `brief` "Breach the wall first, then take the citadel."; `goal.gate`; `goal.citadel`. |
| `saguntum`, groups `sally1`, `sally2` | The defenders made sorties (unsure); exactly two is (game). | Two sallies at different moments, the second after the wall is breached. | Moment, target (engines), falling back. | `hint.engines` "The defenders will sally twice. Guard your engines." |

### hannibal_03, Through Gaul (218 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `hostile` "Upper valley tribe" | Hannibal won passage through southern Gaul largely by talks and gifts (unsure); this fight is (game). | Stands in the way; does not hunt the army. | Targets; a short charge. | `goal.tribe` "Beat the tribe that bars the way". |
| `friend` "Lower valley tribe" | Some Gauls let him pass or helped (unsure); this tribe is (game). | Peaceful and at home until the commander reaches the chief; then fights with the player. | Way and targets as ally. | `brief` "Some you can talk to."; `hint.chief`; `goal.ally`. |

### hannibal_04, The Rhône (218 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `volcae`, group `bank` | Waited on the far bank to stop the crossing; fled when taken in front and rear. | Holds the bank; does not cross to the player. | Targets; flight. | `brief` "The Gauls wait across the Rhône"; `goal.volcae`. |
| `volcae`, group `rear` | Hanno's force, crossing upstream, attacked from behind. | Turns on the men who come by the upper ford. | Way and targets. | `hint.ford` "part of the Gauls will turn to face them." |

### hannibal_05, The Alps (218 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `tribes`, `first`, `second`, `third` | Mountain peoples (Allobroges among them) ambushed the column at narrow places; heavy losses. | Waits at its place until the march reaches it or it is shot; then attacks. | Targets (baggage, elephants); falling back. | `hint.way` "Tribes lie in ambush." |
| `tribes`, `long` (on the long way) | (game). | Smaller than the short way's ambushes, so the long way stays safer. | Targets. | `hint.way` "The long way round is the safer one." |
| `town` "Taurini" | The Taurini refused; Hannibal stormed their chief town in three days after coming down ([Ticinus page](https://en.wikipedia.org/wiki/Battle_of_Ticinus), search summary; Polybius 3.60 not read). | In today's game it is peaceful and only marks Italy. | Nothing. | `story` "They may join you, if you reach them with an army worth joining." |

### hannibal_06, Ticinus (218 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `rome`, group `horse` | Met Hannibal's cavalry head on, was taken in flank and rear by the Numidians and fled. | Comes on against the player's line from the start. | Targets; flight. | `brief` "Draw his riders onto your line"; `goal.draw`; `hint.side` "Stand and let them come." |
| `rome`, group `foot` | Javelin throwers with the cavalry gave way early; legionaries here are (game). | Stays by the crossing side; does not charge alone. | Targets; falling back. | `goal.ford`. |
| `rome`, group `consul` (Scipio) | Wounded, saved by his son, withdrew over a bridge that was then broken. | Stays back; gets away over the river once his horse is beaten. | Way of escape. | hannibal_07 `story` "Scipio was wounded". |

### hannibal_07, The Trebia (218 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `rome` "Army of Sempronius" | Stung by Numidians, crossed the icy river early and attacked; struck in the rear by Mago; about 10,000 broke through and got away. | Waits a while, then comes over the river and attacks, sooner if stung. | Round, fords, targets; a part breaking out. | `brief` "Sempronius wants a battle before his year ends."; `goal.lure`; `hint.lure` "Once they cross, Mago strikes from behind." |

### hannibal_08, Lake Trasimene (217 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `rome`, group `column` | Marched along the shore in morning mist without scouting; ambushed from the hills; Flaminius killed; about 6,000 broke out and gave up next day. | Marches east along the road and notices nothing until the player comes down; then fights where it is. | Targets; breaking out ahead or back. | `brief` "hurries through the fog and looks only ahead"; `goal.column`; `goal.none` "Let no Roman escape at the end of the road". |
| `rome`: three towers | The Romans held no posts above the road; the hills were Hannibal's (game). | Hold; give no alarm that turns the column early (game). | Targets. | `brief` "Take the three towers above the road"; `hint.wait`; `goal.posts`. |

### hannibal_09, Fabius and the Oxen (217 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `rome`, group `pass` | The guard at the pass left it to meet the torches; the army slipped through. Fabius stayed in camp. | Holds the pass, then goes after the oxen. | How many go, way, targets. | `brief` "make him look the wrong way"; `hint.oxen`. |
| `rome`, group `second` | Fabius's main army did not fight that night. | Stays where it is; does not close the pass again. | Targets near its post. | `brief` "Fabius will not fight"; `goal.out`. |

### hannibal_10, Cannae (216 BC)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `numidians` "Numidians" (ally) | Held the Roman allied horse in play on one wing until the heavy horse came to help; then chased the fugitives. | Fights the Roman horse on the southern wing; does not close the ring for the player. | Skirmishing, falling back, pursuit. | No text names them. |
| `rome`, `legions` | Pressed straight ahead into the yielding centre and were closed in; destroyed. | Advance into the centre early, straight on; do not turn round before they are deep in. | Targets; turning once closed in; flight. | `brief` "pressing straight ahead"; `goal.hold`; `act.ring` "The legions are deep in your centre." |
| `rome`, `horse` | Beaten on both wings early. | Attacks the wing riders early. | Targets; flight. | `hint.wings` "your wings wait"; `goal.ring`. |
| `rome`, `bows` | Light troops skirmished and fell back through the lines (unsure). | Stays behind or beside the legions. | Targets. | none. |
| `rome`, `consul` (Paullus and Varro) | Paullus fell; Varro escaped. | Stays behind the army. | When to flee. | `brief` "Their consul's fall counts only once the ring is closed."; `goal.closed` "Close the ring before Rome flees". |

## Genghis

History: `docs/concept/campaign_lives/research/05-genghis.md`. Keys are under `campaign:<mission>`.

### genghis_01, The Stolen Bride (about 1180)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `toghrul` "Toghrul's riders" (ally) | Toghrul and Jamukha helped raid the Merkit camp and free Börte (unsure for the night raid). | Rides with the player against the camp. | Way, targets, moment within a few rounds. | `brief` "Toghrul lends you riders." |
| `merkit` "Merkit camp" | Was surprised; its people fled. | Stays at the camp. | Targets; flight once beaten. | `brief` "Break their camp"; `goal.camp`. |
| `hunt` "Merkit riders" (arrive) | Nothing recorded (game). | Come after the camp falls and go for the way home. | Way; going for the cart or its guard. | `brief` "Börte's cart must not be destroyed."; `goal.cart`. |

### genghis_02, Thirteen Camps (about 1187)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `jamukha` "Jamukha" | Attacked with the larger army and won; Temüjin drew back into the gorge; Jamukha is said to have boiled captives. | Comes after the player from the start; more riders than the player. | Way, targets, stopping at the narrow place. | `brief` "he comes with more riders than you"; `hint.gorge`. |
| `ambush` "Jamukha's ambush" | None: the gorge was Temüjin's refuge (game). | Holds the far end; does not come back through the gorge at the start. | Targets; coming out when shot at. | `brief` "Get your people through the gorge alive."; `goal.through`. |

### genghis_03, The Tatar Reckoning (1202)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `tatars` "Tatars" (army) | Fought and were beaten (who attacked: unsure). | Comes out to fight and can be drawn onto the archers; runs when broken. | Targets, moment, how far it follows. | `brief` "Beat their army before anyone touches the tents."; `hint.lure` "they will follow." |
| `tents` "Tatar camp" | Taken after the victory; captives killed or partly taken in (accounts differ). | Stays at peace and at home until the army is broken. | Targets afterwards. | `brief` "before anyone touches the tents"; `goal.tents`; `goal.discipline`. |
| `band` "Returning band" (arrives) | Nothing recorded (game). | Comes after its warning and attacks. | Way and targets. | none. |

### genghis_04, The Khan's Tent (1203)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `camps` "Kereit camps": `campA`, `campB`, `campC` | Temüjin surprised Toghrul at Jer Qabchiqai; separate camps on the way are (game). | Sleeps until the player comes near its camp. | Chasing, how far. | `brief` "before the whole valley wakes"; `hint.camps` "They only slow you down." |
| `kereit` "Toghrul's guard" | Fought (three days by the Secret History, unsure); Toghrul and his son escaped. | Stays at the tent until alarmed; does not hunt the player across the valley. | Targets; counter-charge near the tent. | `brief` "Tonight he feasts."; `goal.guard` "Break Toghrul's camp and his guard". |

### genghis_05, The Thousand Fires (1204)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `jebe` (ally), `subutai` (ally) | Jebe led in the vanguard; Subutai's place in this battle is (unsure). | Fight with the player once the advance starts; do not wait out the battle. | Way, targets, moment. | No text names them. |
| `naimans` "Naimans" | Were pushed back up the mountain and fought on through the night; many died on the cliffs (unsure). | Does not sweep down on the player in round 1; runs when the khan falls or half are lost. | Meeting the attack, targets. | `brief` "Their khan hesitates on the hill."; `hint.khan`; `goal.tayang`. |
| `tayang` "Tayang Khan" | Hesitated, stayed high up, died of his wounds. | Stays on the hill. | Guard moving a little towards the fight. | `brief` "hesitates on the hill"; `goal.tayang`. |
| `jamukha` "Jamukha" | Left the Naiman side before the defeat. | Takes no real part and leaves. | When he leaves. | `story` "Jamukha has gone over to them". |

### genghis_06, Walls of Xia (1209)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `xia` "Western Xia" | Defended forts on the road and the capital; a fort fell and later Xia submitted; the capital was not taken. | Stays behind its walls. | Targets; manning a breach; a short sortie at the catapults. | `brief` "take the fortress that guards the road to Xia"; `goal.fort`; `hint.walls` "Guard your catapults." |
| `relief` "Relief army" (arrives) | A Xia field army fought the Mongols (unsure); coming behind their camp is (game). | Comes after the first breach, behind the player's town, and attacks at once. | Way, targets. | `hint.walls` "When a wall falls, an enemy army arrives behind your town."; `lose.1`. |

### genghis_07, Badger Pass (1211)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `jebe` (ally) | Fought in the vanguard (unsure). | Fights with the player. | Way, moment, targets. | No text names him. |
| `jincentre` "Jin centre" | The Jin held a long, strung-out position; the Mongols attacked it (unsure). | Fills the middle; does not charge across the whole field in round 1. | Meeting the attack; counter-charge near the line. | `brief` "It is long and thin. Break its middle"; `hint.pikes`. |
| `jinwings` "Jin wings" | Too spread out to help in time (unsure). | Stays on the flanks, closes only after the centre is badly hit. | Way round, targets. | No player text names the closing; `brief` "Break its middle". |
| `general` "Jin general" (Wanyan Chengyu) | Fled; the army was destroyed. | Stays behind the line; runs, does not attack. | When to flee. | `brief` "go for the general"; `goal.general`. |

### genghis_08, The Hungry Capital (1215)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `zhongdu`: `walls` | Blockaded until it fell. | Stays in the city. | Targets. | `brief` "In history the starved city fell". |
| `zhongdu`, group `sally` | No sortie on record in the page checked ([Zhongdu](https://en.wikipedia.org/wiki/Siege_of_Zhongdu)) (game). | Sallies only late, out of the gate. | Moment, targets, return. | none. |
| `grain`: `grain1`-`grain3` | Relief and supplies were cut off; the columns as shown are (game, research: not confirmed). | Carts keep heading for the gate; they never turn back or wait. | Way round the player. | `brief` "no grain cart may reach the city gate"; `goal.first` to `goal.third`; `hint.far`; `lose.1`. |
| `grain`: `escort1`-`escort3` | (game). | Stays with its carts. | Targets close to the carts. | `hint.far`. |
| `jin` "Jin relief" (arrives) | Relief was prevented; no battle before the city named on the page. | Comes after its warning and attacks. | Way and targets. | none. |

### genghis_09, To Samarkand (1220)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `samarkand`: `elephants`, `sally` | Sallied with about 20 elephants and was drawn into an ambush. | Stays in the gate until lured, then comes out; elephants first beaten outside. | How far it follows, targets, falling back hurt. | `brief` "Show them a few riders at the gate and fall back"; `goal.elephants` "Draw the garrison out". |
| `samarkand`: `city` | The city gave itself up after the sortie failed; the citadel held a little longer (unsure). | Stays in the city. | Targets; surrender. | `goal.city` "Take Samarkand"; `brief` "has elephants and walls". |
| `gate` "Gate riders" (arrive) | The Shah was not there; no relief recorded (game). | Comes only after the elephants. | Way and targets. | none. |

### genghis_10, The Indus (1221)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `detachment` "Mountain riders" (ally) | Bela Noyan took picked men over the ridge and struck the Shah's left flank. | Waits until sent, goes by the mountain path, hits the flank. | Targets after arriving. | `hint.charge` "The mountain path leads to the river."; `act.decide` "Go over the mountain". |
| `khwarazm`, `centre` | Charged the Mongol centre and nearly broke through. | Waits until the line stands (or the alarm), then charges hard. | Targets, how far it presses. | `act.charge` "Their centre charges."; `hint.charge` "Shoot their charge before it reaches you."; `goal.charge`. |
| `khwarazm`, `wings` | Held the flanks, one on the river and one on the mountain; were crushed. | Stay on the flanks unless rushed. | Targets. | `hint.lineup` "Rush them, and their wings join in." |
| `khwarazm`, `general` and `guard` (Jalal al-Din) | Fought to the end, then jumped into the river with his horse and escaped. | Guard stays round him; he does not die on the field. | When and where he breaks away. | `brief` "Break his army."; `goal.break`; `story` "His son Jalal al-Din fought on". |
| `late` "Khwarazm riders" (arrive) | No raid on the Mongol camp is recorded (game). | Comes after its warning, at the camp, while the detachment is away. | Way and targets. | `act.decide` "riders strike at your camp." |

## Napoleon

Unmarked history rests on `research/07-napoleon.md` and the pages linked here (searched, not read end to end).
`(game)` = invented by the game, `(unsure)` = background knowledge or disputed. "Arrives r.N" = warning in the trigger's round, on the map two rounds later.

### napoleon_01, Toulon (December 1793)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `fort` "Fort Mulgrave": fortress, muskets, 2 guns | Holds the hill fort; earlier (30 Nov) made a sortie on a French battery; stormed in mid-December, then the allies evacuated. ([page](https://en.wikipedia.org/wiki/Siege_of_Toulon_(1793))) | Stays in the fort until shelled; comes out only while the player is near, goes back after; does not walk away before the player arrives. | Targets; how far the sortie goes. | `brief` "Take the fort on the hill and drag your guns up"; `goal.fort`; `hint.fort` "Shell the fort and guard your cannons: the garrison comes out. Then storm it." |
| `landing` "British landing" (arrives when the fort falls) | No landing: the allies left by sea (game). | Comes only after the fort is taken, from the coast, and attacks the hill at once. | Way up; targets (the guns first). | `goal.landing` "Throw the landing back into the sea". |

### napoleon_02, The Bridge at Lodi (May 1796)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `rearguard` "Austrian rearguard": guns and infantry | Holds the crossing until evening, then slips away towards Crema; the main army had already gone. ([page](https://en.wikipedia.org/wiki/Battle_of_Lodi)) | Holds the far bank; the guns stay at the bridge end. | Targets; which guns fire. | `brief` "their guns at the far end. Storm it"; `goal.guns`; `hint.guns` "Cross together..." |
| `horse` "Austrian horse" | A few squadrons of Neapolitan horse with the rearguard (same page); no charge recorded here (unsure). | Meets the player on the far side; the player's start is not overrun before the army can form up (today it storms from round 1). | Moment of its charge. | `goal.cross`; `hint.guns` "Cross together and keep your general with you." |
| `returning` "Returning horse" (arrives when a player unit is over) | Nothing recorded (game). | Appears behind the player, on the home bank, and attacks at once. | Way and targets. | No text names it; `goal.ford`/`brief` "find the ford the Austrians forgot" need no enemy to sit on the ford. |

### napoleon_03, The Pyramids (July 1798)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `charge` "Mamluk horse", `charge1` | Murad Bey's cavalry charged the French squares again and again. ([page](https://en.wikipedia.org/wiki/Battle_of_the_Pyramids)) | Charges from round 1. | Which face of the square. | `brief` "Form squares and let them break against them"; `hint.square` "Stay in the square". |
| `charge`, `charge2` and `charge3` | Three separate charges from three sides are a device (game). | Wait in sight until their turn (r.7 / r.14, the previous one broken, or shot at), then charge. | Way and targets. | `goal.charges` "Break all three Mamluk charges". |
| `camp` "Mamluk camp" (baggage train) | Infantry and guns at Embabeh on the Nile were stormed; many drowned fleeing; Murad escaped south with horse, Ibrahim watched from across the river (same page). A train making for the Nile is (game). | Stays put until the charges are broken, r.8 or shot at, then makes for the Nile road. | Its way; returning fire. | `hint.train` "Their train makes for the Nile from round 8, or if shot at"; `goal.camp`; `lose.1`, `lose.3`. |

### napoleon_04, Marengo (14 June 1800)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `austria` "Austrians" | Attack by surprise, push the French back for hours; then thrown into flight by the counter-attack. ([page](https://en.wikipedia.org/wiki/Battle_of_Marengo)) | Attacks from round 1 and keeps coming: the retreat must be forced. | Targets, pace. | `brief` "The battle is going badly... Give ground slowly"; `goal.back`. |
| `flank` "Flank column" (only if the player falls back by r.5) | Ott's column pressed the French right. | Comes on the southern flank and attacks at once. | Way and targets. | `hint.back` "Fall back between the woods". |
| `desaix` "Desaix" (ally, announced r.10 at the latest) | Arrives late in the day, counter-attacks, is killed early; Kellermann's horse decides. | Attacks from arrival; must not win alone. Code removes him once half his men are gone. | Targets. | `brief` "Desaix is far... When his drums are heard, attack"; `hint.back` "By round 12 Desaix comes anyway"; `story`. |

### napoleon_05, Austerlitz (2 December 1805)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `allies` columns | Came down from the Pratzen onto the weak French right. ([page](https://en.wikipedia.org/wiki/Battle_of_Austerlitz), per research) | **Do not move** until the bait is taken or they are shot at; then attack the right. A free side attacking after 8 rounds breaks the trap. | Targets; passage over the stream. | `brief` "When they come down, take the heights behind them"; `hint.bait`; `goal.leave`. |
| `allies` centre | Still partly on the heights when Soult attacked (unsure). | Waits; after the bait moves onto the heights, not before. | Targets. | `hint.heights` "soon their centre will stand on the heights"; `act.heights`. |
| `allies` general and guard (headquarters) | The Tsar and Kutuzov were behind the lines and got away (unsure). | Stay behind; the guard stays with the general and strikes only attackers nearby. | Small sorties. | `goal.army` "Break their army". |
| `russian` Guard, behind the lines | The Russian Imperial Guard counter-attacked in the centre and was beaten (unsure). | Waits until the heights are retaken (or shot at), then attacks. | Targets. | `act.army` "The heights are yours. Break their army." |
| `russian`, group `uphill` (r.6 if the player is still on the heights) | Nothing recorded (game). | Attacks at once. | Way and targets. | `brief`/`goal.leave` "fall back over the stream". |
| `davout` (ally, when the right wing has under 6) | Marched up and held the right. | Arrives at the right wing and holds it; does not roam. | Short counter-blows. | `lose.1` "Your right wing falls too early"; `hint.leave` "Your right wing holds." |

### napoleon_06, Jena (October 1806)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `first` "First Prussian corps" | Hohenlohe was surprised and attacked by Napoleon, then routed. ([page](https://en.wikipedia.org/wiki/Battle_of_Jena%E2%80%93Auerstedt)) | Game: it comes at the player from round 1. | Targets. | `goal.first`; `hint.first` "Fast troops to block, slow ones to kill." |
| `second` "Second Prussian corps" | A second half marching to join is (game); Davout fought the main army at Auerstedt. | Marches towards the first from round 1; must not stall nor run ahead into the player's camp. | Fighting on the way. | `brief` "Beat the first before the second hears the guns"; `lose.1`; `goal.second`. |
| `ruechel` "Ruechel's corps" (second stage) | Came from Weimar towards the fight, too late, and was routed (same page). Arriving in the French rear is (game). | Appears behind the army and makes for the camp, then attacks. | Targets at the camp. | `hint.ruechel` "Ruechel comes up behind you". |

### napoleon_07, Borodino (7 September 1812)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `redoubts` "Russian redoubts": towers, fortress, troops | Held the flèches and the Raevsky redoubt stubbornly (unsure). | Never leaves its works. | Targets. | `brief` "You will not go round their redoubts"; `goal.fleches`, `goal.redoubt`; `hint.redoubts`. |
| `reserve`, group `fresh` | Reserves were fed into the flèches again and again (unsure). | Moves only into an emptied small redoubt (once), or out when shot at. | Which unit goes where inside it. | `hint.redoubts`. |
| `reserve`, main body | Stood back and was fed in piecemeal; no general assault (unsure). | Waits until a small redoubt falls or it is shot at, then counter-attacks. | Timing within that, targets. | `goal.redoubt` "keep your camp". |
| `platov` "Platov and Uvarov" (last stage) | Cavalry raid round the French left and rear (unsure). | Comes from the flank and goes for the rear and camp. | Way; weak units met. | `hint.horse` "Their horse goes for your rear: do not leave it empty."; `lose.1` "Your camp is lost". |

### napoleon_08, The Berezina (November 1812)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `wittgenstein` | Followed from the north and pressed the near bank; held off by a rearguard. ([page](https://en.wikipedia.org/wiki/Battle_of_Berezina)) | Attacks the near bank from early on. | Targets. | `story` "Russian armies are closing in". |
| `chichagov`, group `far` | Was drawn off south, came back late and attacked on the west bank (same page). | Waits until carts reach the far side or it is shot at, then attacks. | Targets. | `hint.clear` "Clear the far bank first, then send the carts." |
| `chichagov`, guns | As above. | Holds, covering the far bank. | Targets. | `hint.clear`. |
| `cossacks` (arrive r.5 at the latest) | Cossacks harried the retreat. | Come up behind the carts and go for them. | Way; turning on guards. | `hint.cossacks` "Cossacks come up behind you: leave a guard with the carts." |

### napoleon_09, Leipzig (October 1813)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `saxons` (ally, turns r.6) | Went over to the allies on 18 October. ([page](https://en.wikipedia.org/wiki/Battle_of_Leipzig), research) | Stands until it turns; does not march off before. | After turning: stand or attack (today: stands). | `brief` "your Saxons are wavering"; `story` "The King of Saxony is your ally." |
| `austrians`, `prussians`, `russians` | Allied armies closed in and stormed the city. | Attack their gates from round 1. | Targets, timing within a few rounds. | `brief` "The allied armies close round Leipzig"; `goal.storm` "all three gates"; `lose.1`. |
| `raiders` (arrive r.24) | Nothing recorded south of the bridge (game). | Come at the bridge exit and attack. | Targets. | `hint.gates` "send the reserve to the bridge in time"; `goal.out`. |

### napoleon_10, Waterloo (18 June 1815)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `ney` "Centre corps" (ally) | Ney led the attacks on the centre; the army broke in the evening (unsure). | Stands in act 1, moves on La Haye Sainte in act 2, flees in act 3 (`Rout`). Must not take it for the player. | Targets on the way. | `goal.centre`; `story`. |
| `guard` "Imperial Guard" (ally) | Went up late and was repulsed. | Held back until act 3, goes up, then breaks. | Targets. | `act.home` "The Guard goes up. It will not come back." |
| `oldguard` "Old Guard" (ally) | Last squares covered the retreat (unsure). | Holds near the inn road; no attack. | Targets. | `hint.home` "Leave a rearguard..." |
| `wellington`, `hougoumont` | Held the farm all day. | Stays at the farm; sorties only when shot at, and returns. | Targets. | `goal.farms` "Drive off the guard, put 8 units around Hougoumont"; `hint.answer`; `brief` "Wellington waits on the ridge". |
| `wellington`, `lahaye` | Held until about 6 pm, then lost. | Holds the farm; sorties only when shot at. | Targets. | `goal.centre` "Take La Haye Sainte". |
| `wellington`, `ridge` | Waited on the ridge; general advance after the Guard was beaten. | Holds the ridge (answering fire) until act 3, then attacks. | Targets. | `brief` "Wellington waits on the ridge"; `hint.answer` "Fire on their lines and they come out at you." |
| `prussians`, `bulow` (act 2, r.14 at the latest) | Attacked Plancenoit, took and lost it. | Makes for the town, not the houses before it; in act 3 hunts freely. | Way; targets. | `act.centre` "the Prussians are in your flank"; `lose.2`; `goal.flank`. |
| `prussians`, `blucher` (act 3; smaller if the rider reached the mill) | Blücher's main body arrived; Grouchy did not. | Attacks from arrival. | Way and targets. | `hint.grouchy` "Grouchy then holds back some Prussians" (game as a choice). |

## Eisenhower

History rests on `research/09-ww2.md` (which covers little of the fighting) and the pages linked; anything else is `(unsure)`.
"Arrives r.N" = warning in the trigger's round, on the map two rounds later.

### ike_01, Torch (November 1942)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `vichy` "Vichy garrison" (enemy, later allied) | Resisted briefly; Algiers gave in on 8 November; Darlan ordered a ceasefire on the 10th. ([page](https://en.wikipedia.org/wiki/Operation_Torch)) | Holds town and fort, fights when struck; after the deal (act 2) stops at once and holds; does not win the fight for the player. | Targets; after the deal, short blows at the column. | `brief` "held by the army of Vichy France. Vichy's Admiral Darlan may deal with you"; `goal.harbour`; `hint.fleet`. |
| `axis` "Relief column" (act 2) | No German column marched on Algiers; Axis troops were flown into Tunisia (game). | Comes from the east and attacks at once. | Way and targets. | `brief` "A relief column will follow"; `goal.road`. |

### ike_02, The Race for Tunis (November 1942)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `corps` "Panzer corps" | Germans first held, then counter-attacked and pushed the Allies back. ([page](https://en.wikipedia.org/wiki/Run_for_Tunis)) | Holds beyond the pass until the player crosses it or shoots at it, then counter-attacks. | Targets; which part moves. | `brief` "Tunis is close"; `hint.home` "anti-tank guns belong in the pass". |
| `corps`, group `guns` | Anti-tank guns stopped US tanks near Djedeida (same page). | Stay at the pass while nothing has happened. | Following the counter-attack (today they do). | `hint.home`. |
| `field` "Airfield guard" | Airfield defended; a tank raid got onto it, no lasting capture (same page). | Stays on the airfield. | Targets; short sortie. | `goal.airfield` "Take their airfield". |
| `paras` "Paratroopers" (act 2, round the player's city) | German drop behind the Allies here: nothing recorded (game). | Land by the city and attack it at once. | City, farms or commander first. | `brief` "watch your rear"; `goal.rear`, `goal.city`. |

`brief` "In reality this push failed" stays true whatever the sides do.

### ike_03, Kasserine (February 1943)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `africa` "Panzer Army Africa": columns and tanks (r.3) | Attacked through the passes, was halted at Thala and Sbiba, then broke off. ([page](https://en.wikipedia.org/wiki/Battle_of_Kasserine_Pass)) | Advances from arrival through the gaps; does not break off before the tanks are beaten (the goal needs them). | Which gap; targets; order of the columns. | `brief` "Rommel is coming through the pass"; `story` "he turns on your untried Americans"; `goal.turn` "Destroy 8 of his tanks". |
| `british` "British reinforcements" (ally, act 2) | British armour, infantry and guns helped stop the attack (same page). | Come from the rear and attack; do not beat the tanks alone. | Way and targets. | `brief` "when the British reinforcements arrive, strike back". |

### ike_04, The Tunis Pocket (April 1943)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `hill` "Hill garrison", groups `north`/`south` | Held the hill positions hard until the breakthrough in May (unsure). | Stay at their fort; counter-attack only when struck. | Targets. | `brief` "Take the two forts that guard Tunis"; `goal.hills`. |
| `reserve` "Tunis reserve" (after the first fort falls) | Reserves were shifted to block breakthroughs (unsure). | Comes from the north and attacks at once. | Way and targets. | No text names it. |
| `ships` "Evacuation ships" (same moment) | No evacuation fleet: the army group was trapped and surrendered (unsure; game). | Sail in towards the coast without fighting; stay within reach of the player's ships and bombers. | Where along the coast. | `brief` "then sink their ships"; `goal.sea` "Destroy their evacuation ships"; `hint.sea`. |

### ike_05, Sicily (July 1943)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `italy` "Italian Sixth Army" | Coast units gave way quickly in places; towns further in were defended (unsure). | Holds the town; fights out when struck. | Targets. | `goal.town`; `story` "Italian and German troops defend it". |
| `axis`, `counter` (on landing, r.8 at the latest) | German and Italian armour counter-attacked the beaches at Gela and was beaten off with naval gunfire (unsure). | Rolls at the beach at once, within reach of the ships. | Targets; north or south first. | `brief` "An armoured counter-attack rolls toward the beach"; `goal.beach`; `hint.ships`. |
| `axis`, `drop` (player 4 units inland) | German paratroopers flew in to reinforce the eastern front, not behind the beaches (unsure; game). | Land in the rear and on the home airfield, attack at once. | Targets. | No text names them. |

### ike_06, Salerno (September 1943)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `italians` "Italian hill guard" (turns r.8) | The armistice was announced on the eve of the landing; Italian units did not join the Allies on this beach (unsure; game). | Holds the hill; after the armistice stops fighting the player. | Whether it strikes German units nearby. | `brief` "the garrison on the hill may join you". |
| `panzer`, `thrust1` (r.6) | German counter-attacks nearly split the beachhead (unsure). | Attacks the beach at once. | Targets. | `goal.first`; `hint.air`. |
| `panzer`, `thrust2` (r.14) | As above; the Germans then withdrew north (unsure). | Waits inland until r.20 or shot at, then attacks. | Targets. | `brief` "their armour comes twice. Break both thrusts"; `goal.second`. |
| `panzer`, `raid` (player inland) | Nothing recorded (game). | Comes behind the army and makes for the library. | Way. | `lose.1` "Your library on the beach is taken". |

### ike_07, The Air War (Spring 1944)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `coast` "Coast fighters", two fields | German fighters rose against the raids and were worn down (unsure). | Stay over their fields; flak stays by the field. | Intercepting; a strike when the field is hit. | `brief` "Destroy their two airfields"; `hint.fighters`. |
| `battery` "Coastal battery" | Coastal guns stayed in their positions (unsure). | Never moves. | What it fires at. | `goal.battery`; `brief` "the coast must be blind". |
| `boats` "Fast boats" (after the first field falls) | E-boats raided Allied shipping (unsure). | Come by sea for the harbour. | Targets on the way. | `brief` "their fast boats will come for it"; `lose.1`, `lose.2`. |

### ike_08, The Decision (June 1944)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `boats` "Channel boats" (`wave1`, `subs`) | Hardly any naval opposition on 6 June: a few German torpedo boats (unsure; game). | Comes into the lane and attacks the fleet; fewer if ordered before r.12; does not hide from it (goal needs them). | Targets, approach. | `brief` "clear the lane"; `hint.tower` "Before round 12: fewer ships. Later: more ships and help for you."; `goal.lane`. |
| `battery` "Coast battery" | Coastal batteries were bombed and shelled that morning (unsure). | Stays at the coast. | Firing; (today it leaves its post when shot). | `goal.coast`; `brief` "silence the coast". |

### ike_09, The Night Before (5-6 June 1944)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `division` "Coastal division", `north`/`south` | Scattered fighting against the airborne landings near the crossings (unsure). | Guard the towers and their side; fight when struck while the towers are theirs; stay back afterwards; must not wreck a tower cheaply at the start. | Targets. | `brief` "take both towers... and hold them"; `goal.take`; `lose.2` "A tower is destroyed". |
| `panzer` "Panzer reserve" (act 2) | A panzer division counter-attacked on D-Day (unsure). | Attacks the held towers at once, before the troops from the sea arrive. | Which tower. | `goal.relief` "Keep both towers until your troops reach them". |
| `sea` "Seaborne troops" (ally, two rounds into act 2) | Came inland and linked up with the airborne troops (unsure). | Marches to the towers; 4 must get there; no detours. | Fighting on the way. | `brief` "so the men on the beaches get inland"; `goal.relief`; `lose.3`. |

### ike_10, Normandy (June to August 1944)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `british` (ally) | Landed on their own beaches and advanced slowly against armour. | Waits to r.3, then moves inland on its flank; must not finish the beaches or Falaise alone. | Targets on the way. | `brief` "British, Canadian, French and Polish troops fight beside you". |
| `french`, `polish` (allies, last act) | French and Polish armoured divisions helped close the Falaise pocket. | Move to the gap from arrival. | Targets. | `brief` as above; `goal.pocket`. |
| `beach` "Coast defence" | Held the bunkers. | Stays at the bunkers. | Short sorties when struck. | `goal.beaches`; `hint.ships`. |
| `seventh`, `garrison` | Cherbourg was defended until late June (unsure). | Stays round the fortress. | Sortie when struck. | `goal.port`. |
| `seventh`, `hedge` | Fought a long defensive battle in the hedgerows. | Holds the hedgerows until struck. | Counter-attacks. | `story` "the German army waits". |
| `seventh`, `armour` (act 2) | Armoured counter-attacks (unsure). | Attacks the flank from arrival. | Targets. | `act.port` "Their armour strikes at your flank." |
| `seventh`, `general` | Commanders in the pocket broke out or were relieved (unsure). | Stays back; runs when shot at in the last act. | Way out. | `goal.pocket`. |
| `columns` "Retreating columns" | Fled east through the gap. | Waits; flees in the last act; fights if shot at earlier. | Way out. | `act.pocket` "Their columns are trying to get out."; `goal.columns`. |

## Foundations

Invented: the game's story counts (`campaign:foundations_*`, `ConceptCampaign.md`). All "Did" entries are (game).
"Arrives r.N" = warning in the trigger's round, on the map two rounds later.

### foundations_01, The First Houses (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| none | No computer side. | – | – | – |

### foundations_02, Full Stores (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| none | No computer side. | – | – | – |

### foundations_03, Smoke in the East (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `raiders`, `wave1` (r.5) | Comes through the pass from the east and attacks. | Attacks from arrival (inside the quiet start: needs an order). | Targets. | `brief` "Scouts report smoke beyond the pass"; `hint.pass` "A wall in the pass buys time". |
| `raiders`, `wave2` (r.9) | Comes through the narrow southern path and attacks. | Uses that path; attacks from arrival. | Targets. | `hint.south` "The second wave is coming that way." |

### foundations_04, The Right Weapon (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `camps` "Outlaws": riders, archers, pikemen | Each pair holds its camp. | Stay apart at their camps for the whole mission; no joining up, also after r.8. | Striking what comes near. | `brief` "pikemen stop riders, riders run down archers, archers thin out pikemen"; `goal.riders/archers/pikes` "Beat the camp of ..."; `hint.counter`. |

### foundations_05, The Scholars (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `raiders`, `raid1` (r.8) | One troop through the valley entrance. | Attacks from arrival. | Targets. | place `valley_entrance`. |
| `raiders`, `raid2` (r.16) | Two troops over the other pass. | Comes over that pass; attacks from arrival. | Targets. | `hint.north` "coming over the other pass, not through the valley entrance". |

### foundations_06, The Robbers' Keep (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `robbers`: tower, wall, garrison | Holds its keep behind the wall. | Never leaves it to attack the town. | Targets; a step out at a ram beside the wall. | `brief` "The robbers have a house. Take it."; `goal.keep`; `hint.ram`. |

### foundations_07, Three Neighbours (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `millers` "The Millers" (easy, turtle) | A full computer player with a city; open to talks. | Accepts an alliance on reasonable terms. | Building, offers, everything else. | `goal.ally`; `hint.talk` "offer the Millers or the Traders an alliance". |
| `traders` "The Traders" (easy, balanced) | As above. | As above. | As above. | `goal.ally`; `hint.talk`. |
| `wolves` "The Wolves" (medium, rusher) | As above, the dangerous one. | Can be held at peace or pact. | Army, threats, offers. | `goal.wolves` "Be at peace with the Wolves"; `brief` "Words first." |

### foundations_08, Across the Water (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `islanders`: one soldier troop | Stays on the far island. | Stays there; does not destroy the landing settler before a player can react. | Striking what comes near. | `brief` "Beyond the water..."; `goal.colony`. No text names the islanders. |

### foundations_09, The Broken Realm (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `raiders`, `raid` (r.10, from east and west) | Raids the border during the hard years. | Attacks from arrival. | Targets (farms, workers). | `story`/`brief` "Your cousin ruled. Now clean up."; `goal.drought`. |
| `raiders`, `last` (second stage) | One last raid from the east. | Comes to the player, so it can be beaten and the land cleared. | Targets. | `goal.last` "Beat the raiders' last attack"; `goal.clear`. |

### foundations_10, The Rival (a young realm)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `varn` "House Varn" (medium, balanced) | A full computer player with the city of Varnheim; at war from the start. | Keeps Varnheim as its city; fights for the valley. | Everything else. | `brief` "Varn says the valley is his. Ida says otherwise."; `goal.varnheim`; chapter card "The house of Varn wants it too." |

## Elin Varga

Invented: the game's story counts (`campaign:varga_*`, `chapters/10-modern.md`). All "Did" entries are (game).
"Arrives r.N" = warning in the trigger's round, on the map two rounds later.

### varga_01b, Night Raid (First night)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `league`, `boats` (r.3 east, r.4 south) | Drone boats attack the outpost. | Attack from arrival. | Targets. | `brief` "sends drone boats out of the dark at your outpost"; `goal.boats`; `hint.helicopters`. |
| `league`, `raid` (r.5) | Marines land behind the base. | Come from the west and attack the base. | Tower, commander or troops first. | `brief` "a raiding party may land"; `goal.raid`; `lose.1`. |
| `league`, `sub` (two rounds into act 2) | A submarine comes in from the north edge. | Comes within reach of the destroyers. | Targets. | `brief` "hunt the submarine that follows"; `goal.sub`. |

### varga_02, The Radar Island (Weeks later)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `garrison` "Island garrison" | Holds the station; attacks troops near it; pulls back from naval fire. | Stays on the island round the station. | Counter-attacks; where to stand. | `brief` "Korr's radar station... Land by boat and take it"; `goal.radar`; `hint.flak`. |
| `korr` "Korr's fleet" (when the station falls) | Turns for the island. | Attacks from arrival. | Targets. | `brief` "sink the fleet that turns for the island"; `goal.fleet`. |

### varga_03, Eyes and Swarms (That spring)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `ridge` "First column" (r.3) | Drives on the city from the east. | Advances from arrival. | Valley, targets. | `brief` "Two armoured columns are coming down the valleys toward your city". |
| `ford` "Second column" (r.6, with flak) | As above. | As above. | As above. | `brief` "beware of their air defences"; `hint.flak`. |
| `third`, `breakout` (when both are beaten) | Third column breaks out in the east. | Attacks from arrival. | Way, targets. | `goal.breakout` "Destroy the third column". |
| `third`, `raid` (a round later) | Raiders at the western edge for the headquarters. | Go for city and commander. | Way. | `brief` "Guard your commander against raiders."; `lose.1`, `lose.2`. |

### varga_04, Silent Depths (Early summer)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `pack` "Submarine pack" (r.3, r.8) | Hunts the supply ships. | Comes west and attacks. | Targets, ambush. | `brief` "Korr's submarines hunt your supply ships"; `goal.hunt`; `hint.sonar`; `lose.1`. |
| `boomer` "Missile sub" (r.18) | Takes station in the north; turns on whoever shoots it. | Surfaces where it can be found and sunk; does not leave the map area. | Firing position. | `brief` "be quick when a missile submarine surfaces"; `goal.missile`. |
| `boats` "Drone boats" (r.18) | Rush the ships. | Attack from arrival. | Targets. | `goal.drones`. |

### varga_05, The Wrong Strike (Midsummer)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `town` "Market town": house, two farmers (at peace) | Civilians, nothing. | Never declares war, never moves to fight. | Nothing that matters. | `brief` "Intelligence says the launchers are in the market town"; `hint.town`; `lose.1` "You attack the market town". |
| `launchers` "Launcher group" | Hidden in the hills with air defence. | Stays hidden and in place; does not drive up to the player before the look at the town. | Firing at what reaches it. | `brief` "find the real ones"; `goal.real` "destroy the 4 real launchers"; `story` "Rockets have hit your harbours". |
| `screen` "Guard detail" | Guards in the east. | Stays. | Counter-blows. | `brief` "find the real ones". |
| `flank` "Flank column" (after the look) | Attacks the player. | Attacks from arrival. | Way, targets. | `goal.flank`. |

### varga_06, Blind Sky (Late summer)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `ambush` "Ambush teams", relay tower | Lie in wait in the forest. | Stay until troops enter or they are shot at. | Timing of the strike. | `brief` "Take the relay tower"; `goal.relay`. |
| `jammer` "Jamming post" | Holds its post. | Stays; comes out only when struck. | Targets. | `goal.post`. |
| `brigade`, `brigadeGroup` (when the tower falls) | Armoured attack from the east. | Attacks at once. | Way, targets. | `brief` "as soon as you can see, they attack"; `goal.post` "and the brigade". |
| `brigade`, `west` (same moment) | Party from the west edge for the headquarters. | Makes for the headquarters. | Targets there. | `lose.2` "Your commander falls". |

### varga_07, The Strait (Autumn)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `boats` "Drone boats" (r.3) | Block the strait. | Come down the strait and attack. | Targets. | `brief` "closed the strait with batteries and drone boats". |
| `batteries` north and south | Fire from the shores. | Never move. | What they fire at. | `brief` "Take out the batteries from the air"; `goal.batteries`; `hint.air`. |
| `second` "Second fleet" (when a battery is beaten) | Comes out against the supply ships. | Attacks from arrival; does not flee. | Targets. | `goal.ships` "Sink the fleet, get 3 supply ships through"; `lose.1`, `lose.2`. |

### varga_08, Ninety Minutes (Late autumn)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `screen` "Blocking force": tower, air defence, guards | Holds the compound. | Stays at the compound. | Targets. | `brief` "behind his air defences... marines storm the tower"; `goal.compound`; `hint.walk`. |
| `pursuit`, `chasers` (when the compound falls) | Chases the rescued. | Attacks from arrival. | Way; soldiers or workers. | `goal.out`, `goal.workers`; `lose.1`. |
| `pursuit`, `reserve` (five rounds later) | Closes the valley from both sides. | Comes late, not earlier; attacks at once. | Way. | title "Ninety Minutes". |

### varga_09, The Task Force (Winter)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `militia` (ally, turns at r.10 or act 2) | Grumbles on the quay, then goes over and attacks. | Stays on the quay until it turns, then attacks. | Targets. | `brief` "The unpaid militia grumbles." |
| `base`, `baseShips` | Guard their harbour; answer fire. | Stay until shot at. | Pursuit distance. | `goal.strike`. |
| `base`, `baseGuard` | Hold the harbour; pull inland under naval fire. | Stay by their harbour. | Where to stand. | `goal.strike` "Take the harbour". |
| `fleet`, `wave1` (r.6) and `wave2` (r.16) | Attack from north and south. | Attack from arrival; wave2 does not flee. | Targets. | `goal.strike` "sink the second fleet"; `lose.2`. |
| `landing` "Landing force" (r.10 at the latest) | Lands in the south, marches on the city. | Attacks from arrival. | Way. | `hint.wing` "enemies also come by land"; `lose.1`. |

### varga_10, Port Ambry (Late winter)

| Side | Did | Must stay true | Free | Texts at risk |
|---|---|---|---|---|
| `ambry` "Coast Defence" (ally) | Holds the port. | Stays at the port; does not win the siege alone. | Targets. | `goal.port` "bring 3 units to the allies". |
| `radar` "Radar stations" with air defence | Hold the sea line. | Never move. | Firing. | `brief` "Blind his radar"; `goal.blind`; `hint.stealth`. |
| `navy` "Korr's fleet" (act 2: `armada`, `swarm`) | Attacks from south and north while the boats leave. | Attacks at once. | Boats or warships first. | `act.corridor` "Korr's fleet is coming"; `goal.corridor`; `goal.people`; `lose.1`. |
| `siege`, `ring` | Besieges; comes for the beach 12 rounds into act 3, or when shot. | Holds the ring until then; flees under 14. | Targets. | `goal.siege` "Put the siege army to flight"; `story` "Korr has held Port Ambry in his grip". |
| `siege`, general and staff | Far behind, in the fortress. | Stays. | Firing. | `act.port` "Korr's general holds the fortress behind his army." |
| `battery` "Rocket battery" | Stands behind the lines, threatening the port. | Stays at the launcher site. | Firing. | `act.port` "the rocket launchers are getting ready"; `goal.port`. |
| `convoy` "Retreating column" | Leaves south when the landing begins. | Flees without attacking, so it can be spared. | Way. | `goal.spare` "Let the retreating column go". |

## Already wrong today (nothing changed, for the owner of the missions to decide)

Places where the mission code or a player text of today differs from history or from itself. Many are likely deliberate game
design. Points marked (unsure) rest on background knowledge. A change of a text or screen needs the UX expert first.

**A text says something the code does not do**
- `alexander_01` brief "Your father leads the right wing and watches": the side attacks.
- `alexander_06` brief "Lead your riders to the far side … the Persians follow": no order makes them follow.
- `caesar_10` `hint.bogud` "until Bogud attacks the camp": his order keeps him away from it.
- `caesar_19` brief "Vercingetorix waits on the heights": there is no commander up there.
- `genghis_05` brief has the Naiman khan hesitating: they advance in round 3.
- `genghis_09` brief "reed beds": the map has only forest.
- `napoleon_03` `hint.train` "from round 8, or if shot at": the train also starts once the three charges are broken.
- `napoleon_05` `hint.bait`: the rule of under 16 units holds only after the centre left the heights.
- `napoleon_06` brief "before the second hears the guns": the second corps marches from round 1.
- `napoleon_07` `hint.horse` "goes for your rear": the side has only the assault role.
- `ike_07` brief "fast boats": the units are warships and submarines.

**Differs from history, the player reads it**
- `alexander_08` "Catch Spitamenes at his camp": he was beaten by Coenus and killed by nomads.
- `frederick_05` "throw back the Saxon sortie": there was none, the Saxons surrendered.
- `foch_04` a British corps holds the Yser line: there was none there.
- `foch_06` "Your British ally is pinned between two lines": the British were attacking.
- `foch_08` "Fall back over the river": the Germans crossed the Aisne the first day and were stopped on the Marne.
- `foch_09` "cut the crossing behind them", "Destroy the trapped spearhead": the Germans got away.
- `caesar_05` final sally and storming: the town surrendered. `caesar_06` "Corfinium you have to attack": it gave up.
- `napoleon_01` "Throw the landing back into the sea": there was no landing; the allies left by sea.
- `napoleon_06` Rüchel comes up behind the player: he came from Weimar towards the fighting.
- `napoleon_10` "Drive off the guard" at Hougoumont: it held all day (unsure).
- `hannibal_07` Mago waits "beyond the river": his hiding place was on Hannibal's side (inferred).
- `hannibal_08` the Romans hold the towers above the road: the heights were Hannibal's.

**Differs from history, in behaviour or set-up**
- `alexander_10` Porus stays behind a fortress: he fought and surrendered wounded.
- `frederick_01` the star keeps the king at the line: he left the field. `frederick_02` losing Chotusitz loses the mission: the
  village was burnt and the battle still won. `frederick_03`, `frederick_04` the Austrians attack: they stayed on the defence.
- `caesar_19` the heights never counter-attack; the Aedui fight Caesar there.
- `genghis_07` the Jin centre charges first (unsure). `genghis_10` the enemy outnumbers the player; the Mongols were the larger side.
- `napoleon_04` Desaix's division leaves the field; only Desaix fell (unsure).
- `foch_03` the player takes a village held by Germans, who were the attackers. `foch_10` the Argonne group attacks before
  Amiens is settled, and a last wave goes for Amiens, which did not happen.
- `ike_01` an Axis column marches on Algiers; `ike_04` an evacuation fleet with warships; `ike_05` German paratroopers behind
  the beaches; `ike_06` an Italian garrison changes sides; `ike_08` strong naval opposition: none of these happened (unsure).
  `ike_10` the American and British sectors are the wrong way round (unsure).

**Generals who got away can die today:** Pompey (`caesar_07`), Gnaeus (`caesar_10`), Scipio (`hannibal_06`), Jalal al-Din
(`genghis_10`); for Pompey and Scipio the next mission's story then does not fit.
