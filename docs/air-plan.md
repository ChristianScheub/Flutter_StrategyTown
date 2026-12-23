# Air: plan

Status: built (branch `feature-research`), with the deviations listed at the end. It sits on top of the
unit and building tables (`UnitSpecs`, `BuildingSpecs`), the research system and the naval work.

## Goal

Aircraft as a third movement domain next to land and water, with an airfield, scouts, fighters,
bombers, transports, paratroopers, anti-air and a maritime patrol bomber. Era III of the research tree.

## Technologies (already in the tree, shown grey)

| Technology | Needs | Unlocks |
|---|---|---|
| Radar | Electricity | Vision radius +6, shows aircraft |
| Flight | Engineering | Airfield, scout plane |
| Fighters | Flight | Fighter |
| Bombers | Flight, Artillery | Bomber |
| Anti-air | Radar, Flight | Flak tower |
| Air transport | Flight, Shipbuilding | Transport plane |
| Paratroopers | Air transport, Gunpowder | Paratrooper |
| Maritime patrol | Flight, Navigation | Maritime patrol bomber |

The flak cruiser (naval) already exists; its anti-air strength starts to count here.

## 1. A third domain

- `UnitDomain.air` already exists in the table. Aircraft ignore terrain, water, mountains, walls and
  buildings when moving; they cannot be blocked on a tile by ground units.
- Path finding: an air unit needs no route, only reach (Manhattan distance within its actions).
  A new case next to the naval one in `PathFinder` and `MovementRules`.
- Stacking: an aircraft may share a tile with a ground unit or a ship (it flies above). The tile
  lookups (`hostileUnitAt`, selection dialog) must tell the layers apart, so a shot at "the unit on
  this tile" asks for a layer (air, surface). Ground units and ships cannot hit aircraft unless the
  table says so.

## 2. Airfield and fuel

- **Airfield** (building, Flight): built on land by an architect, trains aircraft, is where
  aircraft rest. Capacity in aircraft per airfield (about 4).
- **Range and return.** Aircraft have a fuel radius: they must end the round at an own airfield,
  a carrier-like unit (later) or within their range of one. Aircraft out of range at the end of the
  round crash (lose health / are lost). This makes airfields the base of air power and gives
  the defender something to attack. Value to balance: scout 12 tiles, fighter 8, bomber 10, transport 10.
- Aircraft heal and rearm at the airfield.

## 3. Units (table entries, `domain: air`)

| Unit | Role | Sketch |
|---|---|---|
| Scout plane | Reveals a big area, unarmed | fast, fragile, range 12 |
| Fighter | Wins air battles, hits ground units | strong against air, medium against ground |
| Bomber | Destroys buildings, walls, towers | weak in air battles, strong against buildings and ships; needs escort |
| Transport plane | Carries 4 land units (reuses the cargo system) | slow, fragile |
| Paratrooper | Land unit that jumps out | see 4 |
| Maritime patrol bomber | Sees far over the sea, hits ships especially hard | strong against ships, weak against land |

New fields in `UnitSpec` (not classes): `strongAgainst` (a map from domain or tag to a multiplier)
so "fighter hits air x2, bomber hits ships x1.5" is data, as is the flak cruiser's air bonus.

## 4. Paratroopers and transports

- The existing cargo system (`GameState.cargo`, `Embark`, `Disembark`, capacity in the table)
  works for transport planes: land units board at an airfield tile.
- **Drop:** a new command `Airdrop(unitId, target)`: a loaded transport flies to a tile and
  unloads there at once; ordinary units land with 0 actions. Paratroopers (a land unit built from the
  table) are the cheaper variant: they can be dropped from the transport onto any land tile within
  range and keep half their actions.
- A transport that is shot down loses its cargo (the same rule as a sunk boat).

## 5. Defence

- **Flak tower** (building, Anti-air): fires at aircraft in its range, strong against them,
  ignores ground units. Uses the tower code with a target filter.
- **Fighters** intercept: an enemy aircraft that ends its move within range of an own fighter
  can be attacked as a normal attack (no hidden free shot).
- **Radar** (research): vision radius +6 for the player; without it, aircraft are only seen
  within normal sight. Since the human has no fog of war yet, this affects the AI first (see 7).
- **Flak cruiser:** gets its air multiplier from the table.

## 6. Combat rules

- Add a `layer`/`domain` check to `CombatRules.canAttack`: an attacker can hit a target only if the
  table allows that pairing (ground vs air no, ranged ground vs air only for units tagged anti-air).
- Bombers' damage to buildings reuses `UnitSpec.buildingDamage` (like rams and cannons); they
  cannot capture.
- Paratroopers and cargo reuse `canCapture`.
- Events and logs already cover the new commands (`[EVENT]` lines, printed by the app with `--dart-define=EVENT_LOG=true`).

## 7. The rule AI

The AI has to meet air at least halfway, or it is simply helpless:
1. **See aircraft** as threats (threat model counts them by strength and reach of airfields).
2. **Build flak towers and fighters** when it sees enemy air or an enemy airfield.
3. **Use** its own aircraft for scouting first (cheap, finds targets), later fighters and bombers.
4. **Research** (see the separate AI research task): without it none of this applies. Air only matters
   for the AI once it builds a library, universities and researches at all.

## 8. Order of work

1. Domain: air movement in `PathFinder` and `MovementRules`, layers in targeting, `strongAgainst` in the table.
2. Airfield, scout plane, fuel and return rule. Research: Flight.
3. Fighter, flak tower, interception. Research: Fighters, Radar, Anti-air.
4. Bomber and maritime patrol bomber. Research: Bombers, Maritime patrol.
5. Transport plane, paratrooper, `Airdrop`. Research: Air transport, Paratroopers.
6. UI: air layer on the map (aircraft above units), airfield panel, fuel/range display,
   Airdrop targeting.
7. AI: threat model and counters, then own use.
8. Tests along the way (rules first), then a headless benchmark with aircraft against the fortress save.

## Open decisions

- Fuel: hard (lose the aircraft) or soft (damage)?
- Can ground units ever hit aircraft (musketeers, archers with a small chance)? Proposal: only
  tagged anti-air units and towers.
- Number of aircraft per airfield, and whether airfields can be upgraded for more.
- Carriers: out of scope for now, possible later through the same cargo/domain system.

## What was built, and how it differs from the plan

- **Domain, layers, fuel:** `UnitDomain.air`; aircraft fly over everything and only block other aircraft
  (`PathFinder`, `CombatRules.blockingUnitAt`). Ground units and ships hit aircraft only if the table says so
  (`UnitSpec.hitsAir`: fighter, flak cruiser). `UnitSpec.strongAgainst` holds the multipliers.
- **Fuel is soft:** an aircraft that ends a round farther than `UnitSpec.fuel` from its own airfield loses half its
  health (it falls at 0). On the airfield it is repaired fully. Capacity per airfield is not limited.
- **Units:** scout plane, fighter, bomber, transport plane (4 passengers, the cargo system), maritime patrol bomber,
  paratrooper (`dropRange` 4: steps off a transport that far away; no separate `Airdrop` command).
- **Buildings:** airfield (Flight) and flak tower (Anti-air, fires at aircraft only; an ordinary tower never does).
- **Radar** is not a vision radius (there is no fog of war): it adds +1 range to towers and flak towers, and it
  opens Anti-air and Air defence at sea.
- **Not built:** carriers, scouting by the scout plane (no fog), maritime patrol for the AI, `Airdrop` as a command.
- **Tests:** `test/air_test.dart` (rules), `test/ai_sea_air_test.dart` (AI behaviour and a whole game).
  `tool/air_demo_save.dart` builds a save for trying the aircraft by hand.

## The Easy AI at sea and in the air

- Harbour (once fishing is researched, on the coast), up to two fishing boats per harbour when fish are near, and
  a few warships (one per eight soldiers, at most three) that the military module moves like the army.
- Airfield at the front city, flak towers once it has seen enemy aircraft, fighters and bombers in a mix (bombers
  go for towers). Aircraft only strike from tiles within fuel range, wait at the edge of it, avoid enemy flak and
  go home when hurt.
- Research and these buildings are now paid before soldiers are trained, and the air force saves iron for its
  next aircraft; otherwise the soldiers eat all the iron.
- **Airlift:** when the way by land to the target is shut (walls, water) or a long detour (more than 1.4 times the
  straight distance plus 6, e.g. around a mountain range), it trains a transport plane and paratroopers, loads them at
  the airfield, flies within fuel range and drops them within 3 tiles of the target, out of tower reach where it can.
  The airfield is built as near the target as its cities allow (another one if none reaches it).
- **Scouting:** one scout plane flies as far toward the enemy as its fuel allows; the AI sees 8 tiles farther from it
  (towers, flak, armies), which matters for its siege planning.
- **Sea landings:** when the land way is shut or long and a coast lies near the target, it trains a transport boat
  at the harbour, soldiers walk to it and board, it sails to a water tile beside a free shore near the target and
  the soldiers step ashore (`FleetModule.seaLift`).
- It does not use mines. Research now takes shipbuilding, fishing, flight, air transport and paratroopers early,
  but flight still needs the second age (about 40 technologies), so in normal games it arrives around round 110 to 140.
