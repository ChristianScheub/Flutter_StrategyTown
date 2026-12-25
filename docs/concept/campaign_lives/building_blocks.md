# Building blocks for the campaign chapters

What a chapter design may count on. Checked against the code on 2026-12-25. Code: `packages/game_scenarios/lib/src/campaign/`
(content), `packages/game_core/lib/src/rules/objectives/` (goals), `.../agents/scripted/` (computer sides).

## 1. There today

**Mission.** One Dart file: a drawn map, the sides with their units and buildings placed by hand, wars and alliances,
objectives. Everything starts placed; the player chooses nothing.

**Map.** `Sketch`: grass, water, mountain, mountain with iron (walkable), forest, stone, wheat. Any rectangle; keep it at
about 48 x 32 or less (proposal). No roads or bridge tiles: a bridge or ford is a gap of land in water. Terrain gives
**no combat bonus**: high ground, forest and rivers matter only as ways and barriers.

**Sides.** The player, any number of computer sides. A computer side is `guard` (stands, attacks what is in reach),
`assault` (marches on the nearest enemy, breaks walls in the way) or a full computer player (`rival`: builds, trains,
researches). Scripted sides never starve. An allied computer side is an `Alliance` with the player plus a `War` between
it and the enemy (not yet covered by a test).

**Goals and triggers.** Conditions: `Not`, `AllOf`, `AnyOf`, `Buildings`, `Units` (type, count, area, side), `HeldPlace`,
`GroupBeaten`, `RoundReached`, `ByRound` (stars), `StageAge`, `Lasting` (N rounds in a row), `LostAtMost`, `Happened`,
`Researched`, `RelationIs`, `People`, `FoodAtLeast`, `FoodBalanced`, `RuinFound`, `LandClear`. Effects: `Spawn` (units
appear, with a group tag: reinforcements, waves, flank attacks), `SetRelation` (player against a side), `Give`,
`StartEvent` (the random events). Stages (goals one after the other), defeat conditions, round limit, stars, hints,
locks (only techs after the chapter's era are locked). Fog of war per mission.

**Start era.** A side knows the technologies the mission gives it (it then needs a library among its pieces). Any era up to
the Digital Age can be started directly, with matching cities, buildings and stock.

**Rules that matter for design**
- Units march and attack together when stacked; a march stops when enemies come into reach.
- On own land units move twice as far.
- Ranged units damage units and walls, they do not capture or wreck other buildings.
- Air units need an airfield or a carrier in fuel range; without one they are damaged every round. Scripted sides do not
  manage fuel: give the enemy planes only as `guard` next to its airfield.
- Scripted sides never board ships: an enemy "landing" is a `Spawn` on the coast. The player can land (boats, marines).

**Modern kit that exists.** Tanks (light, medium, heavy), anti-tank guns, machine guns, howitzers, gas artillery (area
damage 1 tile), self-propelled guns, rocket launchers, missiles, fighters, bombers, airships, paratroopers and transport
planes, carriers, marines (cheap landing), submarines, stealth units and detectors, drones (recon, combat, swarm, sea),
unmanned submarines, walls, towers, fortresses, flak. **Not there:** trenches as terrain (use walls and towers), smoke,
morale, supply (there will be none).

## 2. Being built (claude/enemy-orders), may be assumed

Names may still change a little; the behaviour will not.

| Block | What it does |
|---|---|
| Order `Hold(area)` | a group stands in an area and attacks what comes into reach |
| Order `Advance(area)` | a group marches to an area, attacking on the way; also works for unarmed carts and columns |
| Order `Protect(group)` | stays next to a tagged unit (the general) and attacks whoever comes near |
| Order `Flee(area)` | marches away to an area without fighting (a feigned flight if a later order turns it round) |
| Conditional orders | any order holds `when` a condition is true: "hold until round 9 or the trigger fired, then assault", guards who leave their post, a side that waits for its cue |
| `GroupIn(group, area, min)` | at least N units of a group stand in an area (arrival, escape, breakthrough) |
| `GroupLeft(group, min)` | at least N units of a group are still alive |
| `Fired(trigger)`, `InStage(stage)` | orders and conditions that follow what has happened |
| Army break | a trigger: general beaten **or** fewer than N left, then `Rout(group)` removes the rest (they flee) |
| `SideRelation(a, b, status)` | war or peace between any two sides (an ally changes sides) |

Orders are memoryless and follow from the game state, so saving and loading changes nothing. An order works on a tagged
group (tags on pieces and in `Spawn`) or on a whole side.

**The great battle in three acts** needs no engine of its own: three stages (deploy: place your wings and reserve by a
round or an area goal; battle: the enemy's orders by section, the allied army with its own order; decision: a flank
attack, the general falls or reinforcements arrive) plus the army break, so nobody hunts the last unit.

## 3. Ask before assuming

Anything else, in particular: new unit types, terrain effects, computer sides that board ships or manage air fuel, a
second human side, new effects on the map. Write it under "New building blocks" in your chapter; the engine session
answers.

## 4. Limits worth knowing

- Sizes: 10 to 20 fighters a side early, 60 against 80 or more in finales is fine. Very large scripted armies cost turn
  time; the engine session measures the finales.
- Every mission is proven by a scripted test player that wins it, and by waiting, which wins nothing.
- A round limit must be generous; without a city the start food must last to the limit.
