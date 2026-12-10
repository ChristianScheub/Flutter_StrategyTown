# Status: building levels that do something

Many buildings could be upgraded without end although their level had no
effect (only +20% health and 1 point). Decided with the owner:

| Building | Highest level | What a level gives |
|---|---|---|
| Mill, sawmill, mason's lodge | 3 | 15% at level 1, +5% at each of levels 2 and 3 (up to 25% per building); the best three of a kind count |
| Barracks | 10 | training cheaper evenly up to 50% at level 10 (about 5.6% per level); before it was 10% per level without limit, free units from level 11 |
| Harbour | 10 | boats trained in that harbour 5% cheaper per level above 1, 45% at level 10 |
| Airfield | 10 | +1 tile of aircraft fuel range for every two levels around that airfield (+5 at level 10) |

The harbour and airfield designs were worked out independently by two
reviewers (they agreed on the shape; the harbour uses 5% a level, 45% at
most, just below the barracks' 50%):

- **Cost, not movement, for boats.** Movement would need per-unit state or a
  "home harbour" for each boat; a discount applies only when training, needs
  no new field and nothing for captured or destroyed harbours.
- **Per building.** The harbour that trains decides the price; each airfield
  covers its own radius (`fuel + its bonus`), so a far upgraded airfield can
  reach where a near plain one does not. Nothing is stored on units: a
  destroyed or captured airfield takes its radius along at once.
- **Fuel** is checked only at the end of a round (`AirRules.inFuelRange`, now
  via `fuelSlack`); healing still needs the airfield tile itself.

## How

- `maxBuildingLevels`, `Building.maxLevel`, `atMaxLevel`, `effectiveLevel`
  (`building.dart`). `BuildRules.upgradeBuilding` refuses at the cap with the
  new `ActionError.maxLevel` (added at the end of the enum; errors are passed
  by name). `Building.upgrade()` itself has no cap: loading replays it, so an
  older save keeps a higher level; every bonus reads `effectiveLevel`.
- `ResearchRules.yieldMultiplier` / `bonusBuildingsShare`; research boosts
  of the bonus buildings still add per building as before. With all bonus
  buildings at level 1 the result is exactly the old one.
- `Barracks.trainingDiscount`, `Harbour.boatDiscount` (in
  `getTrainingCost`, so the rules, the AI and both panels see one price),
  `AirRules.fuelBonus` / `fuelSlack`.
- UI: the upgrade button shows the next level's effect ("Boats 5% → 10%
  cheaper") and, at the highest level, "Max level (N)" with the current
  effect instead of the button (2D and 3D, `building_level_text.dart`). The
  3D panel now shows the upgrade cost after the research discount (it showed
  the raw cost). The aircraft fuel line says how many tiles are left.

## AI

The rule-based AI never upgrades harbours, airfields or bonus buildings, and
upgrades barracks only to level 5 or 8: no cap is reached. Its barracks get
cheaper more slowly than before (level 5: 22% instead of 40%). Its planes
still keep within the plain fuel range (stricter than the rule, so it never
loses one; it does not use the extra range).

## Tests

`packages/game_core/test/building_levels_test.dart` (14): caps and refusal
without payment, older saves above the cap, bonus buildings (levels, best
three, kinds), barracks discount and never free, harbour prices per level
and per training harbour, airfield bonus table, far upgraded airfield,
destroyed airfield, healing, save and load. `flutter_app/test/
building_level_text_test.dart` (2). The air, naval, research, rules,
upgrade-cost and AI sea/air tests pass; the whole game_core suite runs in CI.

## No upgrades; up to three libraries (follow-up)

- Library, university, market, dam and warehouse: their level has no effect,
  so they cannot be upgraded any more (`maxBuildingLevels` = 1; the upgrade
  is refused with `maxLevel`, the panels show "No upgrades"). Older saves
  keep their levels.
- Libraries: a player may build up to three
  (`BuildRules.maxPerPlayer`); a fourth is refused with `alreadyBuilt`.
  Before, only one was allowed, so losing it lost all research. The rule is
  the same as before ("without a library everything is forgotten"), but now
  it bites only when the last one is gone. The research views show
  "Libraries: n of 3".
- AI: unchanged. It builds a library only when it has none and only
  upgrades buildings with a yield gain.
- Tests: `research_test.dart` (third allowed, fourth refused, other players'
  libraries do not count, knowledge kept while one remains and lost with the
  last), `building_levels_test.dart` (the five types refuse upgrades),
  `building_level_text_test.dart` ("No upgrades").

## Not changed (open)

- The warehouse as a whole does nothing.
- Farms, camps and mines from level 7: the upgrade cost is based on
  `getProduction`, which counts the level twice, so it is about three times
  the real gain.
