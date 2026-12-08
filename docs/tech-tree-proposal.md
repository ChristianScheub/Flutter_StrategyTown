# Technology tree: proposal

Status: proposal only. Nothing here is implemented yet; the tree in the game is empty.

## Structure (modelled on Civilization VII)

- Three eras, each with its own tree: I Antiquity, II Exploration, III Modern.
- Four to five branches per era: Economy, Science, Land military, Defence, and from era II Naval and from era III Air.
- A technology needs its prerequisites. Each era has a key technology; the next era opens when
  at least about 60% of the current era is researched and its key technology is done.
- Older eras stay researchable later (catching up).
- Optional later: "mastery". A researched technology can be researched a second time (about 1.5x the
  duration) for a small extra bonus, as in Civ VII.
- Duration per research: era I 3-6 rounds, era II 6-10, era III 9-14. Cost in resources grows with the era.
  A game of about 100 rounds should reach era II around round 40-50 and era III around round 80+.

## Era I - Antiquity

Economy
- Tools (3): +10% output of all farms, lumber camps and mines.
- Sawmilling (4, Tools): unlocks the **sawmill**. Each sawmill gives +15% wood from all lumber camps (max 3).
- Milling (4, Tools): unlocks the **mill**: +15% food from all farms (max 3).
- Quarrying (4, Tools): unlocks the **mason's lodge**: +15% stone and iron from all mines (max 3).

Science
- Writing (3): universities research 1 round faster (minimum 2).
- Mathematics (5, Writing): buildings cost 10% less to upgrade.
- Medicine (4, Writing): wounded units heal 30% per round instead of 20%, also next to barracks.

Land military
- Bronze weapons (4): soldiers +15% attack.
- Archery (4): archers +15% attack.
- Horseback riding (5): unlocks the **rider** (fast scout cavalry, 4 actions, weak).
- Mercenaries (5, Bronze weapons): unlocks the **mercenary**. Trained in a city centre without a barracks,
  immediately, but expensive (iron and food).
- Siege engineering (6, Bronze weapons + Mathematics): unlocks the **battering ram**. Slow. Damages walls
  and buildings strongly, cannot capture. This is the answer to walls and towers.

Defence
- Masonry (4, Quarrying): walls +30% health, 20% cheaper.
- Watchtowers (5, Masonry): tower range +1.
- Ironworking (6, Bronze weapons + Quarrying) **era key**: all soldiers +15% defence.

## Era II - Exploration

Economy
- Crop rotation, Deep mining, Forestry (7 each, the matching era I technology): the mill, mason's lodge and
  sawmill bonus rises from 15% to 25%.
- Trade (7, Mathematics): unlocks the **market**: exchange resources at 2:1.

Naval
- Shipbuilding (7, Forestry): unlocks the **harbour** (on the coast) and the **boat** (carries 4 land units).
- Fishing (6, Shipbuilding): unlocks the **fishing boat**: food from water tiles.
- Navigation (8, Shipbuilding): unlocks the **warship** (ranged, attacks ships and the coast).
- Naval supremacy (10, Navigation + Gunpowder): unlocks the **galleon** (strong warship, bombards buildings).

Land military
- Gunpowder (8, Ironworking): unlocks the **musketeer** (replaces the soldier line: better and ranged).
- Cavalry tactics (8, Horseback riding + Gunpowder): unlocks the **dragoon** (mounted infantry: moves 3,
  fights well, can capture).
- Artillery (9, Gunpowder + Siege engineering): unlocks the **cannon** (range 4, strong against buildings).
- Standing army (7, Ironworking): barracks train two units per round.

Defence
- Fortification (8, Watchtowers + Masonry): unlocks the **fortress** (tower, garrison and barracks in one;
  walls +40% health).
- Engineering (8, Artillery + Trade) **era key**.

## Era III - Modern

Economy and science
- Electricity (10, Engineering): +20% output of all production; needed for radar.
- Modern medicine (10, Electricity): units heal everywhere; the university heals fully.
- Radar (11, Electricity): vision radius +6, detects aircraft.

Land military
- Combustion engine (11, Engineering): unlocks the **tank**.

Air
- Flight (12, Engineering): unlocks the **airfield** and the **scout plane** (reveals a large area).
- Fighters (12, Flight): unlocks the **fighter** (air and ground).
- Bombers (13, Flight + Artillery): unlocks the **bomber** (destroys walls, towers and buildings).
- Anti-air (11, Radar + Flight): unlocks the **flak tower** (only fires at aircraft, strongly).
- Air transport (12, Flight + Shipbuilding): unlocks the **transport plane** (carries 4 units).
- Paratroopers (12, Air transport + Gunpowder): unlocks the **paratrooper**: lands anywhere within reach
  of an airfield.

## What the implementation needs (so the effort is clear)

1. **Effects layer.** A technology has effects: unlock unit, unlock building, percentage bonus to output,
   percentage bonus to unit stats, tower range, healing and so on. Production, combat, healing and training
   read them from the player's completed technologies.
2. **New buildings** as bonus buildings: sawmill, mill, mason's lodge, market, harbour, airfield, fortress, flak tower.
3. **New units:** mercenary, rider, ram, musketeer, dragoon, cannon, tank, boats, aircraft, paratrooper.
4. **Naval and air movement.** Boats move only on water, aircraft ignore terrain. Both need new rules in
   path finding and combat, and an AI that can use them.
5. **AI.** The rule AI chooses research, builds library and universities and uses the new units.

Suggested order: 1 and the era I economy and military (small, useful at once), then siege (it answers
the fortress problem), then era II land, then naval, then air.
