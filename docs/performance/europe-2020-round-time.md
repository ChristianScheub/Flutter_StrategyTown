# Europe 2020: where the time of a round goes

Status: measurement only. Nothing in the game was changed (set-up, buildings, resources and units are as they were); this is the
basis to decide what to optimise. Measured on 2026-12-22 on `main` (`5a5fcde1`), seed 1, human country Germany.

## What was measured

The player lets the computer play their side for 20 rounds ("Run 20 rounds" in the full mode of the autopilot). Each round the app does:

1. the computer logic plays the human's country (`playSide`, level `hardRules`),
2. every computer country moves in turn (35 countries, `TurnOrchestrator.runAiPlayersSteps`),
3. the round ends (`TurnService.finishRound`: towers, resources, research, fog, statistics),
4. waiting: `TurnService.nextTurnAsync` pauses 16 ms before, between and after the 37 steps, and the full mode pauses 600 ms
   between two rounds that run on their own (`modeRunnerProvider`, `pace`).

`packages/game_core/tool/europe_prof.dart` plays exactly that, headless, with the settings of the app (`GameEventLog.enabled`,
the `[AI]` line per computer turn), and times the parts. Its settings are compile-time defines (see the file header), so that
the same file compiles to a native binary (`dart compile exe`) and to JavaScript (`dart compile js`, run under node with
`--cpu-prof` for the function level).

```
cd packages/game_core
dart compile exe -DROUNDS=20 tool/europe_prof.dart -o /tmp/prof            # the start of a game
dart compile exe -DWARMUP=100 -DROUNDS=5 -DSECTIONS=true tool/europe_prof.dart -o /tmp/prof100   # rounds 101-105, parts of the agent turn
dart compile js -O4 --no-minify -DROUNDS=20 tool/europe_prof.dart -o /tmp/prof.js
echo 'globalThis.self = globalThis;' > /tmp/shim.js
node -r /tmp/shim.js --cpu-prof --cpu-prof-dir=/tmp/cpu /tmp/prof.js       # function level
```

## Result 1: how long a round takes

Compute time per round, the part that the machine works (computer countries: `easy` unless noted; fog of war off unless noted).

| Stage of the game | native (AOT) | web (dart2js `-O4`, node) |
|---|---|---|
| rounds 1-20 | 0.48-0.51 s | 1.15 s |
| rounds 101-105 (4 190 units, 22 wars) | 3.0-3.1 s | 8.0 s |
| rounds 201-220 (5 860 units, 21 wars) | 3.8 s | not measured |
| rounds 1-20, level `medium` | 1.3 s | |
| rounds 1-20, level `hardRules` | 1.4 s | |
| rounds 1-20, `easy` with fog of war | 0.92 s | |

(The web build is about 2.4 times the native time; `-O1` is about 3 times.) 20 rounds from the start of a game are therefore about 10 s
native or 23 s in the browser, and 20 rounds around round 100 are about 60 s native or **about 160 s in the browser**.

On top of that the app waits, whatever the compute: 37 x 16 ms = **0.59 s** per round for `nextTurnAsync` and **0.6 s** between rounds of
"Run N rounds" - **24 s per 20 rounds**, which is as much as the whole compute of the first 20 rounds.

## Result 2: which part of a round

| Part of the round | share |
|---|---|
| the 35 computer countries | 85 % at the start, 88-91 % later |
| the end of the round (`finishRound`, new state) | 8 % at the start, 4 % later (fog of war: 14 %) |
| the human's side (`playSide`) | 7 % at the start, 5-6 % later |
| printing the event log and the `[AI]` lines | 8-9 % of the compute (native; the browser console costs more) |

A single country is small (12 ms at the start, 80-100 ms around round 100); it is the 35 of them that add up. The countries that take
most are the large ones with many units (Slovenia, Hungary, Ireland: 8-10 % each of the countries' time around round 100).

### Parts of the agent turn (all countries, native, the nested parts are counted twice)

| | rounds 1-20 | rounds 101-105 |
|---|---|---|
| research (home buildings, sites, research) | **35 %** | 10 % |
| economy | 23 % | 5 % |
| upgrade | 12 % | 2 % |
| diplomacy | 12 % | **41 %** |
| military | 1 % | **39 %** |
| expansion | 10 % | 1 % |
| hunt / training / plan | 2 % / 1 % / 5 % | 3 % / 2 % / 2 % |

## Result 3: the functions (JavaScript profile, `-O1`, inclusive times)

Rounds 1-108 (a whole game start; the later rounds dominate):

| Where | share | what it does |
|---|---|---|
| `DiplomacyModule._planTarget` -> `AiPlan.decide` | **47 %** | the diplomacy module works out the whole plan (once per country turn, from round 40) with a *planning* view, which counts every country that is not an ally or a pact partner as a possible opponent: 30 and more owners instead of the few at war that the agent's own plan looks at (that one is 2 % of the countries' time) |
| ... `ThreatModel.assess` | 28 % | per other country: `anyVisibleEnemyBuilding` (19 %: scans every visible building for a barracks of that owner) and a path probe every 5 turns (6 %) |
| ... `AiView.weakestNeighbour` / `attackTargetOf` | 13 % | per other country x per own city: filters the units and buildings of the world (`AiView._part`, `_filtered`) |
| `_attack` (military) | 11 % | group allocation and attack run |
| `executeCommand` | 17 % | of which `_bordersSettled` -> `Territory.of` 8.6 % (the territory is built again after every command that changes the building list) and `GameEventLog.record` 0.5 % (5 % at the start of a game) |
| `ResearchModule._buildHome` -> `_citySite` | 8 % | per candidate tile `score` runs over **all** buildings of the map (16 500) inside a sort comparator |
| `PathFinder.path` | 8 % | |
| `is`/`as` checks in predicate closures | 17 % + 8 % self | dart2js type tests in the loops above; a good part is gone in `-O4` |
| garbage collector | 5 % | |

Rounds 1-20 only: `executeCommand` 29 % (of which `_bordersSettled` 15 %, event log 5 %), `_buildHome` 27 % (`_citySite` 14 %: the sort
comparator 40 %, `BuildRules.zoneError` 34 %), `PathFinder.path` 10 %, `_offerPactsAndAlliances` 10 % (60 % of it a sort whose comparator asks
`_opinion` for every pair), `finishRound` 6 %.

## What follows (candidates, not yet done)

Ranked by the share they could save; the first group keeps the game byte-identical (the determinism checks must stay green), the
second needs a decision because the plan's memory moves on with each call.

Same result, less work:

1. **`anyVisibleEnemyBuilding` in `ThreatModel.assess`**: the barracks of every owner from one index per view instead of a scan of all buildings per owner (up to 19 % late). The cost grows with the square of the number of countries, which is why it is a Europe problem (36 countries) more than one of a game of four.
2. **`AiView._part` / `_filtered` and `weakestNeighbour`**: units and buildings grouped by owner once per view, `attackTargetOf` answered from the groups (up to 13 %).
3. **`ResearchModule._citySite`**: the neighbour score from a position index instead of a scan of all buildings per comparison (up to 14 % early).
4. **`Territory.of` after a build command**: extend the territory by the new source instead of building it again (up to 15 % early, 8 % over a game).
5. **The log in the app**: the `[AI]` line (it filters all units and buildings per country, three times) and the event lines are built even though nobody reads the console; only on when a debug switch asks (8-9 % native, more in the browser).
6. **Waiting**: yield to the screen after a time slice (for example 8-12 ms of work) instead of after each of the 37 steps, and a shorter `pace`: up to 24 s per 20 rounds.

Needs a decision:

7. **The planning pass of the diplomacy module** (`_planTarget`): it works out a whole plan over all countries before the diplomacy, besides the plan of the turn. Dropping or sharing it would save up to 40 % of the late game, but `AiPlan.decide` smooths the threat level in `AiMemory`, so one call more or less changes what the agent remembers; the replay fixture and the determinism gates would change. Items 1 and 2 make the same pass much cheaper without that decision. Alternatively look at the plan only when the module needs it (it is asked from the war and pact passes from round 40 on) and every other round, as its own comment says.

Not measured here: drawing the 3D map between the steps (the web benchmark of `tool/web_bench` does that), the autopilot areas of the selective mode (`flutter_app/lib/services/autopilot`), and the saved game of a real player.

## Caveats

- One seed, one container (4 cores, timings vary by about 10 % between runs); shares matter more than milliseconds.
- The profile of the stage around round 100 comes from the `-O1` build and a warm-up that is part of it; the section times of the same stage (native) agree with it (diplomacy 41 % and military 39 % of the countries' time).
- Native and JavaScript runs of the same seed do not play the same game (4 190 and 4 300 units at round 101).
