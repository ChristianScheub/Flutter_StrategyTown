# Integrated acceptance measurements

## Naval balance

From packages/game_core, run `dart tool/counter_matrix.dart --pass all --new legionary,warElephant,catapult,galley,partisan,heavyTank,rocketLauncher,lightTank,mechanizedInfantry,selfPropelledGun,marines,carrier`. The [report](acceptance-matrix.md) checks counters, dominance of the named types, detection and both reach strides. Raising galley wood from 90 to 100 reduced qualifying wins from 9/11 to 8/11 on all three passes. The [price table](upgrade-prices.csv) was regenerated with `--prices`. Era research, mastery and the AI counter guide describe the expanded roster, hangar allocation and landings.

## Fixed calls

Run `dart tool/bench/bench.dart run --suite full --reps 1 --no-profile --only calls-mid,calls-late,calls-stride,calls-stride-off,calls-stealth,calls-stealth-air` on 35df7071 and the balance change. All pre-existing counters, accepted commands and checksums matched on each save. The [counter record](acceptance-calls.json) excludes machine timings. The mid and late saves also match the stage 0 baseline. Stride reach costs 2391/718 = 3.33 times the off case. The two stealth workloads inspected 680 and 724 tiles per scan respectively, exactly the bounds for 8 × 85 and 4 × 181. Both made 101 scans over the original list and 100 commands. Other workloads made none.

All six accepted 100 moves, with one game-over cache miss, zero winner evaluations and zero ID draws per workload. GameState tests for any completed AGI II on a cache miss before asking ResearchRules.victors to resolve active winners. The positive control changes only research and observes one winner evaluation. The benchmark gate rejects a nonzero count on these fixed saves. These checks do not measure free-game AI speed.

## AGI payment

One `dart tool/agi_pace.dart --reference --games 1` run on the validation branch (seed 1, three Hard players, 600-round cap, ordinary chapter granted) reached neither payment. The original tool does not log the end round or the binding resource. The 60/150-round AI targets therefore remain unverified.

The new `--economy` diagnostic takes the round-300 treasury, buildings and fixed building income from late_r300, grants all tradable technologies, and projects the payments with no other spending, attacks, growth or trading. It includes the first chapter's research time. Players 1, 3 and 4 project AGI I at 43, 38 and 26 rounds, then AGI II at 141, 141 and 137. Player 2 lacks a library or university. These projections are separate from seeded play. A funded Hard fixture starting at round 320 runs ResearchModule and research ticks through both actual payments and the research victory. This proves the command path, leaving the free-game timing study open.
