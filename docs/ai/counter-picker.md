# The counter picker: what the computer players train against what they see

Since stage 1 of the arsenal concept (`docs/concept/arsenal/ConceptArsenal.md`, 6.5 and ADR-004) the computer players choose the type of the units
they train by what the enemy has in sight. The numbers that make a unit type good or bad against another are in the counter table
(`models/combat/counter_table.dart`, 62 entries over 19 roles, `matchup = min(2.5, domain factor x role factor)`); the AI reads it with
`packages/game_ai/lib/src/analysis/counter_picker.dart`. The balance of the table is checked by `tool/counter_matrix.dart`
(`docs/concept/arsenal/analysis/counter-matrix-stage-1.md`).

## What decides how much of it a level uses

The dial `ArsenalSkill` of the profile (`ai_profile.dart`, `ai_levels.dart`): **Very easy and Easy `none`**, Medium `basic`, Hard, Very hard and
the Adaptive AI `advanced`. `ArsenalSkill.counterWeight` is 0, 0.5 and 1.0. At `none` every module chooses **exactly what it chose before the
concept** (the golden choices of `test/ai_counter_picker_test.dart` are the record and must not be edited) and no id is drawn from `GameRng`.

## The picker

`CounterPicker.rank(view, profile, candidates, {strengthOf, costOf})` orders the **candidates of one class** (the units that the AI can train now),
best first. The modules still decide how much of each class they want (the knobs of the network and the plan); the picker only says which type.
The score of a candidate `c` is

    strength(c) * offence'(c) / exposure'(c) / cost(c) * diversity(c)

- `offence(c)`: the mean matchup of `c` against the visible enemy army, by unit type (0 against an aircraft that `c` cannot shoot at);
- `exposure(c)`: the mean matchup of that army against `c`;
- both blended with 1.0 by the weight `w`: `offence' = (1 - w) + w x offence`, `exposure' = max(0.1, (1 - w) + w x exposure)` (the floor keeps the
  division defined when nothing can hit `c`);
- `diversity(c) = 1 / (1 + 0.5 x ownShare(role))` keeps the AI from building one role only;
- **rich:** a level that plays to win (Hard and up, ambition from 0.8) drops `/ cost(c)` while food and iron hold the dearest
  candidate 40 times over (`CounterPicker.richFactor`). The army is then limited by the recruits a round, not by their price;
  by price it kept training cheap units however full the
  stores were. It applies to land units, ships and aircraft (all go through `rank`);
- equal scores keep the input order. `strengthOf` defaults to the strength of the unit that the factory makes (`UnitFacts`, which draws **one id
  per call whether the answer was cached or not**, so the ids of the units made afterwards do not depend on a cache) and `costOf` to the food cost;
  a module passes the price at its trainer (the sum of the amounts).

## Where it is called

| Module | What the picker orders | At `none` |
|---|---|---|
| `TrainingModule._fighters` | land candidates, strongest first until an enemy army is visible, then ranked by matchup and price until the preferred role covers visible threats | original land roster in strength order, subject to replacement rules |
| `FleetModule._shipOptions` | the armed ships of the harbour | exactly `[galleon, warship]` |
| `AirModule._candidates` | the armed aircraft of the airfield; the wishes (fighters against aircraft, bombers against towers and cities, patrol bombers against ships, two attack helicopters against armour) name a **role** and take the best candidate of that role; the fall-back leaves out the helicopter and the sea hunter, which have a wish and a limit of their own | fighter, bomber, patrol bomber, in the order of the old wishes |
| `ThreatModel.assess` | not a ranking: the strength of the enemy and of mine weighed by `AiView.matchupPower` | plain sums |
| `MilitaryModule._allocate` | how many defenders a threat needs (`matchupPowerOf`: the mix of the threat read once) | plain sums |

`AiView.matchupPower(mine, theirs, weight)` is `powerOf` of each unit times the mean matchup against the opposing mix, blended with 1.0 by the
weight; weight 0 is the plain sum. The matchup here is the table's own (`CounterTable.matchup`): **the zero of the score against aircraft is not used**,
so a land unit without a row against aircraft counts its plain strength against a bomber (as at `none`), and the mobile flak keeps its x2.5. With the zero an
enemy air force in sight alone shrank "my strength" in `ThreatModel` to the towers and the city (Hard: ratio 1, posture defensive, an army target three times
as big) and made Medium pin twice as many defenders (review of stage 1; `test/ai_matchup_air_test.dart`). The `strengthOf` and `powerOf` that the neural network sees are not touched. `AiView.roleCount(role)` counts
my fighting units by role: `AirModule` counts and wishes by role, not by type (two aircraft of the role fighter are two fighters whatever their
type; the patrol bomber, the bomber with a water factor of 2 or more, is counted and wished for on its own; `test/ai_air_roles_test.dart`).

## What to look at

- `dart run tool/ai_units.dart --versus cavalry|armour|air|infantry`: what each level trains against six enemy units in sight (3 rounds, two barracks):
  against cavalry Medium trains pikemen next to machine-gun teams, against armour tank destroyers, against aircraft mobile flak; Very easy and Easy ignore the enemy.
- `dart run tool/ai_units.dart --mix --games 20 --turns 150 --levels veryEasy,easy --compare docs/concept/arsenal/analysis/ai-unit-mix-base.json`:
  the unit mix of the two levels that must not change (every role within 10 points of the stage 0 record).
- The tournament record of stage 1 (`docs/concept/arsenal/analysis/tournament/`, `stage-01-exit.md`): the four pairings of adjacent levels, no loss of the higher level.

## Traps

- A candidate list must hold only what the AI can train now (`ResearchRules.canTrain`): a type that cannot be trained still costs an id draw per call.
- Do not add a type to the lists at `none`: that changes what Very easy and Easy build (the cruiser and the flak cruiser join from `basic` for that reason).
- A new unit type needs a role (`CombatRole`) with rows in the counter table; a role-less unit is invisible to the picker and to `matchupPower`.

## Modern units and carriers

The land picker considers trainable modern units including light and heavy tanks, mechanized infantry, self-propelled guns, rocket launchers and marines. The [research table](../era-research.md) lists the unlocks, splash radius and landing rule. A carrier supports an existing air force. FleetModule keeps it out of ordinary ship ranking. Advanced AI requests one when it has at least four aircraft and no carrier. [Hangar allocation](../military-mastery.md#modern-formations-and-hangars) is deterministic. At every skill level a hidden legacy choice follows its unlocked successor chain.
