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

- A side that history had holding a position needs an order (`Stand` or `Hold`) for the whole mission, not only the quiet
  start: after round 8 a free side may leave the post.
- Arrivals that a text announces need `Assault` from the moment they appear.
- An ally who opened the battle needs its order from round 1.
