# Can the computer players use several cores? (study, 2026-12-24)

Result: **not worth building now.** A prototype with 4 long-lived isolates is slower than one core.

Setup: Europe 2020, seed 1, all `hardRules`, rounds 81-130 (~9 500 units, ~17 600 buildings), AOT, 4-vCPU VM.
Tool: `packages/game_core/tool/parallel_study.dart`, a prototype that is not merged; it and the
`AgentSession.observer` hook it needs are on the branch `claude/perf-parallel-study`.

## Where a round goes (sequential, 2.26 s)

- computer turns 2.20 s, round end 0.05 s; 6 300 commands a round
- the same commands without any deciding: 0.84 s (37 % of the round)
- modules (ms a round): military 1056, diplomacy 322, upgrade 205, training 125, economy 91, hunt 87, plan 83
- countries: largest 6 % (Italy, 132 ms), 36 countries between 27 and 132 ms; 2 workers would need 1105 ms for the turns,
  4 workers 557 ms (balanced perfectly), waves of 4 in turn order 914 ms, waves of 8 675 ms

## Identical results

No usable way found. Every country reads the whole state, so which countries "cannot affect each other" is not known before
they have decided. Deciding from the round's start state gave the same orders for 151 of 360 country turns (42 % of the time),
but nothing tells which without running them again.

## Deciding side by side from one state

Orders applied in turn order, rejected ones dropped. Rejected: 3.1-5.5 % of all, 18 % of attacks.

Prototype (replicas replay the accepted commands; all replica checksums equal the main one):

| | ms a round |
|---|---|
| sequential | 2 140-2 260 |
| 1 worker | 3 340-3 800 |
| 2 workers | 3 080 |
| 4 workers | 2 810-3 290 |

Why, although the paper limit is 0.56 + 0.84 + 0.06 = 1.45 s:

- isolates of one group share the heap: every young-generation collection stops all of them (about a quarter of the wall time
  with 4 workers, from `--verbose_gc`);
- the VM's cores slow each other: four independent processes each took 3.1 s a round against 2.14 s alone;
- every replica has to apply every command (0.8-1.7 s a round).

Not built: replicas fed with a per-round difference instead of commands. On paper about 0.9 s (the main isolate's 0.84 s of
applying is then the floor); with the two penalties above an estimate of 1.2-1.6 times faster, unmeasured.

Memory (old generation after mark-sweep, x64 VM): about 0.55 GB sequential, about 0.2 GB more for each replica.
Start of the workers: about 1 s each (copy of game and computer memory).

## Playing strength (rounds 1-100, 8 seeds, the two halves swapped)

| stale half decides from | share of score | cities | army | games ahead (score) |
|---|---|---|---|---|
| the round's start | 50.3 % | 50.5 % | 50.4 % | 9 of 16 |
| the start of its wave of 4 | 49.9 % | 49.7 % | 49.9 % | 8 of 16 |

No loss seen. This compares score, cities and army at round 100, not wins.

## A real version would also need

- ids: blocks per country, so that recordings (which only skip forward) still replay;
- the web build has no isolates: it would run the same rule on one core (about 0.8 s a round more, applying twice; estimate
  from the replay figure) or play differently from the apps;
- phones have few fast cores (not measured here).

Worth measuring again only when applying a command no longer copies the unit and building lists.
