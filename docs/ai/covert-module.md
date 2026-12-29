# Stealth and the covert move (arsenal concept, stage 2)

What the rule-based computer players do with stealth units (submarines today) and with detectors. Minimum scope of stage 2 (decision D-14);
the rules are in `docs/concept/arsenal/ConceptArsenal.md` (6.2.2, 6.2.3, 6.5), the code in `packages/game_ai/lib/src/modules/arsenal/covert_module.dart`.

## The dials (`ArsenalSkill`)

| Level | `crossesCovertly` | `wantsDetectors` |
|---|---|---|
| Very easy, Easy (`none`) | no | no |
| Medium (`basic`) | no | yes |
| Hard, Very hard, Adaptive (`advanced`) | yes | yes |

## What the module does

- **Only `advanced` sends `MoveUnit(covert: true)`.** In the attack phase against a target, an own stealth unit that can act moves to the
  reachable tile (planned with `PathFinder.reachable(..., covert: true)`) that is nearest to a city of the target and is not a building tile,
  without a declaration of war. Outside the attack phase it moves only when no detector that the AI can see covers the way
  (`StealthRules.detectionRisk` on its own perception is 0). An exposed unit on closed land (or any covert unit on closed land outside the
  attack phase) walks back out over the open tiles with the flag. Below `advanced` nothing is sent, so a computer player of Very easy to Medium
  creates no `covertIntrusion` incident by itself (20 Medium games of `tool/border_incidents.dart`: none).
- **`AiMemory.stealthSeen`** is the round of the last sighting of a foreign stealth unit (one that the perception holds) or of a covert
  intrusion suffered. For 60 rounds a level from `basic` wishes for a destroyer (`FleetModule`, at most two) and the research moves
  `submarines`, `naval_mines`, `steel_hulls` and `sonar` into the list (place of `anti_air`); an `advanced` level moves `submarines` and
  the two technologies it needs to the place of `navigation` without a sighting (`CovertModule.researchWish`). These technologies are not
  on `ResearchModule.priority`, which the unlisted ones leave to the end, so a bonus on the score would not move them.
- The module draws no random number.

## Not done

- The other modules (military, fleet movement, training) treat a stealth unit that stands on closed land like any unit; an ordinary move
  there is refused by the rules (6.2.3 rule 9). Planning around such a unit (concept 6.5) is not part of stage 2.
- The two places of the list, the number of destroyers and the 60 rounds are first values;
  the tournament of the gate (`analysis/stage-02-exit.md`) did not tune them.

## How it is tested

`test/ai_covert_module_test.dart` (the dial, nothing below `advanced`, the approach with the flag and never onto a building tile, the
detector in view, walking out, `stealthSeen` and the destroyer wish, the research wishes), `test/ai_levels_test.dart` (the getters).
