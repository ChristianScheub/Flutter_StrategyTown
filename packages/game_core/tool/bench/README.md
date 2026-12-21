# Benchmark and behaviour lock

Two things that belong together when the game is made faster:

1. **Benchmark**: how long the computer players and the engine take, printed
   as tables, comparable with a stored baseline.
2. **Behaviour check** (the "lock"): proof that the game still plays *exactly*
   as before. Fixed games are replayed and a fingerprint of everything that
   happened (every command of every player, every round, the whole state) must
   be identical to the stored one. In test jargon: a golden-master / snapshot test.

A speed-up is only a speed-up when the check holds.

## Run it

From `packages/game_core` (needs the Dart SDK):

```bash
bash tool/bench/run.sh            # quick benchmark, compiled: tables + comparison with the baseline (~3 min)
bash tool/bench/run.sh golden     # does the game still play exactly as before? (~1 min)
bash tool/bench/run.sh modules    # only the time per AI module (military, hunt, diplomacy ...), ~1.5 min
bash tool/bench/run.sh check      # both: what to run before a pull request
bash tool/bench/run.sh ab main    # your checkout (uncommitted changes too) against main, side by side: speed AND identical play
```

Without the script: `dart run tool/bench/bench.dart` (JIT numbers; fine to look
around, not for comparisons). Other commands: `list`, `run --suite full --reps 5
--only a,b --out result.json`, `compare base.json head.json`, `golden --suite full`.
Leave the machine alone while it measures; one process runs at a time.

## What the tables say

* **Games**: whole games, or stretches of one, played by the computer players.
  `ms` is the sum of the end-of-round times (the only thing that is timed; the
  checksums and hashing run outside the clock), best of N repetitions.
  `spread %` is how far the repetitions were apart: a difference to the
  baseline smaller than 4 % (or 1.5 x the spread) is marked `~`, i.e. noise.
  `ms/round` p50/p95/max show the typical round and the spikes (a big battle).
* **Time per AI module** (`military`, `hunt`, `diplomacy`, `plan`, `economy` ...,
  all of them): summed over all games, then game by game, from a separate
  profile run (the per-module clocks slow the game a little, so read it for
  shares and for changes, not as a total). With a baseline (or with `ab`) every
  module is compared, for the games that play the same in both; `~` means
  within 5 %, or less than 25 ms apart, or too little time to say. `bash tool/bench/run.sh modules
  [--only lvl-hardRules]` prints just these tables in about a minute. A
  module's time includes the commands it runs (state copies, rules, path
  searches), not only its thinking.
* **Work counters**: path searches, tiles expanded by them (`pathNodes`),
  reach searches, tiles reached (`reachNodes`, the start included), the work
  of `GameState.isGameOver` (`gameOverRuns`) and ids drawn. They are exact and
  have no noise on an idle machine: they only change when the code does more
  or less work, which makes them the reliable signal on a noisy machine
  (two benchmark processes at the same time can move `reachCalls` of a game by
  a few counts: take base and head one after the other).
* **The fixed calls** (`calls-mid`, `calls-late`, `fixed_calls.dart`): a fixed
  set of reach and path queries and moves on a saved game, no computer player,
  counted exactly. `compare` prints their ratios against the base (tiles per
  search, the share of queries that miss the memos, game-over runs per
  command) and exits 1 when one is over its bound (arsenal concept, N-02).
* **Engine operations**: single operations on a fixed round-125 save (decode,
  save, `validMoves`, commands, end of round without computer players).
  `refused` means the command did not apply to this save: the row times only
  the refusal.
* **Behaviour check**: the winner, last round and checksum of each benchmark
  game against `baseline/golden.json`.

The scenarios (`list`) and their saves are fixed. Never change a scenario in
place: a changed one gets a new name, so old results stay comparable (the spec
hash in every result and in the lock catches an accident).

## Reading numbers honestly

* Timings are wall-clock on a machine that is often shared. Take the best of
  several runs, compare runs made **side by side** (`run.sh ab`), and trust a
  change only when it is clearly larger than the `spread %`.
* The committed baseline (`baseline/aot.json`) was measured on one machine
  (the file says which: processor, cpu count, Dart version, commit). Another
  machine, even another cloud instance of the same kind, can be 1.5 times slower:
  the tables then warn, and the `vs baseline` columns say nothing. Make your own
  baseline with `run.sh baseline` first, on the unchanged code (~12 min), or
  better compare side by side with `run.sh ab`, which does not depend on a
  stored baseline at all.
* JIT and compiled (AOT) numbers differ; a result file says which it is and the
  comparison warns when they are mixed. The app on phones runs AOT.

## The behaviour lock

`bash tool/bench/run.sh golden` plays fixed games (quick: 13 of them, full: 32;
fog, deep diplomacy, wild events and sky, classic and realistic world, every AI
level including the network, saves with air and sea units, and full 150 to 200
round games with fog, deep diplomacy and big maps) and compares with
`baseline/golden.json`. For each game it stores:

* winner, last round, checksum of the final state, chain of the checksum of
  every round, number of ids drawn: the same numbers as
  `tool/determinism_check.dart` (the harness reproduces its lines exactly),
* `trail`: a 64-bit hash of **every accepted command in order**, with the round
  marks (so the computer players' decisions, not only their results),
* `stateTrail`: a 64-bit hash of the whole state as JSON, **map and round
  history included**, every 25 rounds and at the end (the checksum leaves
  those out),
* `agentErrors`: how often a computer player crashed. The game catches that and
  carries on, so a crash would otherwise look like a fast turn; it must stay 0,
* `eventTrail` (games with the event log on): a hash of every `[EVENT]` line.

If a game differs, the table names what differed (`final`, `trail`, ...).

**When to update it** (`golden --suite full --update`): only when the game is
meant to play differently (a rule, the AI, a map generator). Say so in the pull
request. A speed-up never needs it; if the lock breaks, the speed-up changed
behaviour.

### Keeping the lock current

`baseline/golden.json` says in its `meta` which commit of the game code it
describes. It is a script, not a pipeline, so nobody is stopped when someone
else changes how the AI plays (as the research-weight change of PR 170 did:
19 of the 27 games differed afterwards, which is exactly what the lock is for).
So **before a round of speed-up work run `run.sh golden` on a clean `main`**: if
it breaks, the game changed since the lock was made; re-anchor it
(`golden --suite full --update`) and the baseline (`run.sh baseline`) on that
`main`, and only then start. Speed-ups are compared with that state.

### Two kinds of change

* **A pure speed-up** (a cache, fewer copies, a better data structure: same
  results, less time). The fingerprint must stay **identical**. If it does not,
  the change is not as neutral as meant.
* **A change that decides differently** (fewer candidates looked at, an
  approximation, an early exit, even floats added in another order when that
  tips a close decision). The AI then plays differently and the fingerprint
  breaks, by design. That is not a failure to hide but a decision to take
  consciously: identical hashes no longer prove anything, so measure that the
  AI is still as strong (`tool/tournament.dart`, `tool/baseline.dart`, see
  `tool/MEASURING.md`: many games, win rates against the same opponents before
  and after), then update the lock on purpose (`golden --suite full --update`)
  and say why in the pull request. Keep such a change apart from pure
  speed-ups, so that each pull request is one kind.

When a game differs, the table says where its command trail first parts from
the stored one (`first differs in rounds 41-50`). A difference in the first
rounds is usually a real change of play; one only in the last rounds is often a
close decision that tipped over, which tells you what to look at.

`run.sh ab <base> [head]` goes one step further: it builds both programs (the
head is this checkout as it is, uncommitted changes included, unless a ref is
given), lets them play the same games and compares their fingerprints with each
other, then runs the benchmark with the two programs alternating and prints the
time ratio of every pair (a change is real when all pairs point the same way,
however small). That is the check for a performance pull request (~35 min). (`tool/speedup_check.sh` and the
`speedup` label of the CI keep working as before.)

`bash tool/bench/run.sh selftest` checks the tool itself (~10 s): a game
fingerprints the same twice and after another game in the same process,
recording changes nothing, and the lock file contains every game with an
unchanged spec.

Everything here is a script to run by hand. Nothing is wired into `dart test` or
into the workflows.

## Files

| file | what |
|---|---|
| `bench.dart` | the program: `run`, `golden`, `compare`, `list` |
| `scenarios.dart` | the fixed scenarios and the games of the lock |
| `sim.dart` | sets a game up like `determinism_check.dart` and plays it (timed, profiled or fingerprinted) |
| `engine_ops.dart` | the single engine operations |
| `report.dart`, `runner.dart`, `golden.dart` | tables and statistics, child processes, the lock |
| `saves/` | the fixed saves (see its README) |
| `baseline/aot.json`, `baseline/golden.json` | the stored baseline and lock |
| `run.sh` | the one-line entry |

Other tools that stay: `tool/ai_prof.dart` (module times as JS for `node
--cpu-prof`), `tool/perf_bench.dart` (the old engine timings), `tool/web_bench/`
(the 3D map in the browser: frame times), `tool/determinism_check.dart` and
`tool/speedup_check.sh` (the CI guard).

## How to speed things up

* **Measure first.** `dart run tool/bench/cpuprof.dart <scenario> --blame` shows
  which function of the game's own code costs the time (library calls below it
  included); `run.sh modules` shows it per AI module. Then change, then
  `run.sh ab <base>`.
* **Same play, or say so.** A speed-up must keep the lock identical (see above).
  For a rewritten search, also compare it directly with the old one on the real
  maps (the saves in `saves/`): same entries, same order.
* **Prefer well-known algorithms and structures to home-made ones**: A*,
  breadth-first search and Dijkstra maps, connected components (union-find),
  spatial grids or hashes, binary heaps, bitsets, and mature packages where they
  are at least as fast. Many people have tuned these for years. A special
  solution only where the measurement says it pays (a heap on plain integers,
  say, can beat a generic one), and then say why in a comment.
* **Look for repeated work before faster work.** Most of the big gains so far were
  the same search asked again and again (see the pull requests of the speed-up
  rounds), not a better inner loop.

## Not covered yet

* The 3D map and the UI (see `tool/web_bench/`); phones; the web build (dart2js
  can rank optimisations differently from the x86 AOT numbers here).
* Memory is only the peak size of the process per scenario.
* The longest single AI step (what the player feels as a freeze in the app's
  stepwise `endTurnAsync`) and the start of a new game (world generation) are
  not timed yet.
* The lock covers what the fixed games reach. A path of code none of them
  reaches is not protected; add a game for it (`lockExtras`). Not fingerprinted
  yet: the network outputs and plans of the AI (only the commands they lead
  to), answers to UI queries (`validMoves`, build options), the stepwise async
  round, a save/load round trip. A coverage run over the lock would list the
  files it never reaches.
* Counting instructions (valgrind is installed here, `perf` is not) would give
  a nearly noise-free signal for small gains; not wired in yet.
