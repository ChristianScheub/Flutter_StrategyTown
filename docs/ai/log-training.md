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
| Robust training (stall stop, resume, crash restart, background run) | done, merged (PR 150) |
| Analysis of endless games | cause found, see "Why armies do not decide" |
| Fix of the computer players | done, see endless-rounds/findings.md |
| Fix merged (PR 151) | done |
| Base measurement with the new play, then training | started on the owner's Mac, runs on its own |

## Running on the owner's Mac

Started as one detached chain, independent of any session:
`/Users/christianscheub/ClaudeFolderWorking/nn-messung/messung-dann-training.sh`.

1. Base measurement, 120 games (`tool/baseline.dart --to 5`): results in
   `nn-messung/baseline-neu/` (`run.log`, at the end `ergebnis.txt`). The full plan (`--to 100`,
   2,400 games) would take days and was not run.
2. Then the training (`training/1-training-starten.command` in the folder `StrategyTown-Training`,
   results in `nn-training/`). Look at it with `2-stand-ansehen.command`, stop it with
   `5-training-anhalten.command`.

After a restart of the Mac, double click `1-training-starten.command`; finished games are kept.
The network that is trained has today's inputs and outputs; the larger inputs
(`packages/game_ai/lib/src/learning/extended_model.dart`) are not connected yet.

## Why armies do not decide (tool/stall_probe.dart, round by round)

```bash
dart compile exe tool/stall_probe.dart -o /tmp/probe
/tmp/probe --levels hardRules@turtle,hardRules   # --off massArmy,breakPeace for the old play
```

- At war (`turtle` against Hard): every 200 rounds each side trains about 1,700 soldiers and loses
  about 1,700, for 2000 rounds. That is the cap of the training module, 8 soldiers a round, with 19
  to 54 barracks and 350,000,000 food in store. Soldiers cost only food, and the rules allow any
  number a round.
- At peace (`balanced` against Hard): no war after about round 650, both armies grow to their
  target (550 and 650 soldiers) and stay there.

## Fix (only players that play to win: Hard, Very hard, Adaptive)

`massArmy` and `breakPeace`, numbers in [endless-rounds/findings.md](endless-rounds/findings.md).
A tower limit for computer players was measured and dropped (it makes them much weaker); as a rule
for everyone it would be the owner's decision.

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

- `packages/game_ai/lib/src/modules/diplomacy/diplomacy_module.dart`: after peace a war needs a target from ally,
  plan, boredom or revenge; the boredom target needs `armyPower >= 0.7 * defenceOf(target)`.
- `packages/game_ai/lib/src/modules/economy/training_module.dart`: at most 8 new soldiers wished for per round.
- `packages/game_ai/lib/src/planning/ai_plan.dart`: army target and `armyCap`.
- `lib/src/rules/tower_balance.dart`: tower attack grows by 1.3 per level without limit.

Reproduce a game:

```bash
cd packages/game_core
dart compile exe tool/tournament.dart -o build/tournament
build/tournament --games 1 --seed 100001 --players 2 --turns 2000 --distance medium \
  --levels hardRules@turtle,hardRules --fog --deep --quiet --call --census 200
```
