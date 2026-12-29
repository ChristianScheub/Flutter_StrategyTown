# Progress of the central AI

The log of the work described in [ConceptCentralAi.md](ConceptCentralAi.md), section 16. A new coordinator takes over from these two files.
Updated with every step, and by each pull request before it is merged: what is done, what comes next. Decisions are rows in section 9 of the concept, marked "coordinator".

**Go given:** 2026-12-29, by the owner, for everything up to the last merge (D-39). Nobody waits for them until the overall acceptance is done.

## Now

| | |
|---|---|
| **Pull request** | 1 Preparation |
| **Branch** | `claude/central-ai-1-preparation` |
| **Session A** | comparison of moves: Hard with Very hard, missions, combat autopilot, `playSide` |
| **Session B** | check of the speed (`--no-slower 15`), tool for the table per chapter |
| **Open decision** | none |

## Pull requests

| # | Name | Status | Pull request | Merged as |
|---|---|---|---|---|
| – | Stage 0, low levels | merged | #895 | |
| 1 | Preparation | in work | [#898](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/898) | |
| 2 | Untangling | in work | | |
| 3 | The move | – | | |
| 4 | Orders | – | | |
| 5 | Pilots | – | | |
| 6 | Chapters, first half | – | | |
| 7 | Chapters, second half | – | | |
| 8 | The end | – | | |

## Steps

Newest first: date, step, commit, result of the checks, who reviewed it.

| Date | Step | Commit | Checks | Review |
|---|---|---|---|---|
| 2026-12-29 | 2a: strength, `MapScan`, the flood check, score, statistics and the end of a round are rules of the engine; `models`, `rules`, `commands` import nothing from above (A) | eb16cf5b3..d53213bf0 | game-core, game-world, game-scenarios, flutter-app, web-build, architecture, backend-service green; determinism identical before and after the rebase on 2b (123 games); speed: see below | – |
| 2026-12-29 | 2b: levels, doctrines, handicap and `AiSetting` in `models/ai`; `StartedGame.profiles` gone (B) | 62f6fb1d7 | game-core, game-scenarios, flutter-app, architecture green, backend analysed; determinism identical to the step before (123 games) | – |
| 2026-12-29 | 1: label `mission-change` (A) | 75710d422 | game-core, game-scenarios, flutter-app, architecture, determinism green; a changed script AI is red in `missions` only and passes with `MISSION_CHANGE=1`, a changed rule AI stays red with it | – |
| 2026-12-29 | 1: determinism sets `hard`, `missions`, `combat`, `full` (A) | e98bf09ec | as above; head twice identical (123 games); `missions`, `combat`, `full` are compared from the next pull request on | – |
| 2026-12-29 | 1: turn of the combat autopilot in `game_core` (A) | 254f33ec5 | as above | – |

## For the owner's list

What the owner gets to read at the end: decisions made for them, missions that stayed as they were, things to look at while playing.

- (empty)
