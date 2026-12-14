# Log: endless games and retraining the network

Running log, newest state first. Everything needed to take over is here and in
[`training/ANLEITUNG.md`](../../training/ANLEITUNG.md) (how to start the training by double click).

## Plan and rules

1. Make the training robust and easy to start (branch `training-robust`).
2. Find out why many computer games never end, and fix it.
   - A fix of the computer players only (they make war again, train more soldiers) may be merged.
   - A change of the game rules (for example a tower level limit) is opened as a pull request and
     **not** merged. The game must stay playable without end; human players may drag a game out.
   - Very easy, Easy and Medium must not change.
3. Only after the fix is merged: start the training.

## State

| Step | State |
|---|---|
| Robust training (stall stop, resume inside a generation, crash restart, background run) | built, being tested on `training-robust` |
| Analysis of endless games | first findings below |
| Fix of the computer players | not started |
| Training | not started |

## Findings so far

Setup: two-player games unless noted, fog, deep diplomacy, map generator `WorldStyle.realistic`,
limit 2000 rounds. Measurement stopped after 79 games, numbers from the first 69.

- 30 of 69 games reached round 2000 without a winner and took 92 % of the compute time.
- Far starts: 15 of 19 open. Near starts: 5 of 27.
- Median length 356 rounds; games are decided early or not at all.
- Adaptive against Hard on the same maps: +8 points ± 8 (30 pairs), no clear difference.

Two open games replayed (seed 100001, `--distance medium`):

- `hardRules@balanced,hardRules`: war from round 40, peace before round 601, never war again.
  Both about 50 cities, research complete, food in the hundreds of millions, towers level 39.
- `hardRules@turtle,hardRules`: war the whole game, cities taken 258 times. Wanted army about 950
  soldiers, actual 125 to 275. Estimated enemy defence 181,000 to 290,000 against an army of
  7,000 to 13,000. Towers level 37.

Code that matters:

- `lib/src/agents/rule_based/diplomacy_module.dart`: after peace a war needs a target from ally,
  plan, boredom or revenge; the boredom target needs `armyPower >= 0.7 * defenceOf(target)`.
- `lib/src/agents/rule_based/training_module.dart`: at most 8 new soldiers wished for per round.
- `lib/src/agents/rule_based/ai_plan.dart`: army target and `armyCap`.
- `lib/src/rules/tower_balance.dart`: tower attack grows by 1.3 per level without limit.

Reproduce a game:

```bash
cd packages/game_core
dart compile exe tool/tournament.dart -o build/tournament
build/tournament --games 1 --seed 100001 --players 2 --turns 2000 --distance medium \
  --levels hardRules@turtle,hardRules --fog --deep --quiet --call --census 200
```
