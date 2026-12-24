# UI crawler: an end-to-end test that grows with the app

> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented (a throwaway prototype is in
> [`analysis/`](analysis/README.md)).

| | |
|---|---|
| **Status** | Draft |
| **Created** | 2026-12-24 |
| **Last updated** | 2026-12-24 |
| **Implementation** | not built; needs a Go (section 16) |
| **Scope** | flutter_app (test code, one small entry-point change), CI (one new workflow) |
| **Related** | [Campaign mode](../campaign/ConceptCampaign.md) (section 17), `packages/game_scenarios/test/catalog_test.dart`, `.github/workflows/tests.yml` |

## Table of contents

1. [Summary](#1-summary)
2. [Background and motivation](#2-background-and-motivation)
3. [Goals, non-goals, constraints and principles](#3-goals-non-goals-constraints-and-principles)
4. [Requirements](#4-requirements)
5. [Glossary](#5-glossary)
6. [The concept](#6-the-concept)
7. [Visuals: mockups and screenshots](#7-visuals-mockups-and-screenshots)
8. [Where the content of this document lives](#8-where-the-content-of-this-document-lives)
9. [Design decisions](#9-design-decisions)
10. [Alternatives considered](#10-alternatives-considered)
11. [Software architecture](#11-software-architecture)
12. [UML and other diagrams](#12-uml-and-other-diagrams)
13. [Impact analysis](#13-impact-analysis)
14. [Risks and mitigations](#14-risks-and-mitigations)
15. [Open questions](#15-open-questions)
16. [Implementation plan](#16-implementation-plan)
17. [Test and validation plan](#17-test-and-validation-plan)
18. [Review log](#18-review-log)
19. [History](#19-history)
20. [References](#20-references)
21. [Appendix](#21-appendix)

## 1. Summary

### 1.1 In short

A test that walks the app by itself. It taps whatever it finds and checks rules that must hold on **every** screen. It
does not know the screens, so a new screen, scenario or mission is tested without editing the test. It runs headless
(no emulator, no browser) in its **own workflow**, beside the existing ones. A report on each pull request lists the
changed UI lines it did not run, so its blind spots are visible. A prototype ran 34 runs on the owner's screen sizes in
a little over 3 minutes on 4 cores and executed 67 % of the UI lines. On `main` (`8bde950`) it finds one defect: in an
iPhone browser, in a game without a library, the line saying why a research is locked is cut off (21.3).

### 1.2 In plain words

Give the game to someone who has never seen it and let them press everything, in a new game, in a long game and in
every mission. They cannot say whether a rule is right, but they notice at once when something crashes, is cut off or
shows gibberish. The crawler is that person, on every pull request.

"The test grows with the app" means: **the test code stays the same, what it covers grows**. It finds new buttons at
run time and takes the list of scenarios and missions from the game's own catalogs.

## 2. Background and motivation

### 2.1 Current state (checked on 2026-12-24)

| Piece | Where | What it does today |
|---|---|---|
| Engine tests | `packages/game_core/test/` | rules and AI, no UI |
| Widget tests | `flutter_app/test/` | single screens and flows, with expectations written per screen |
| Catalog smoke test | `packages/game_scenarios/test/catalog_test.dart` | one parametrised test over every scenario, in the engine only |
| Screenshot suites | `flutter_app/test/screenshots/` | pictures for pull requests, not run in CI |
| CI | `.github/workflows/tests.yml` | runs the above; `flutter test` covers `test/` only |
| End-to-end test | none (no `integration_test/` folder) | |

### 2.2 Problem

- Larger changes land often (the encyclopedia and several campaign stages were merged around 2026-12-23/24). Scripted
  click paths would need rework with each of them.
- Widget tests check what their author thought of. Example: the start-flow tests use 1280x720 and 390x844. When the
  Campaign button was added ([#603](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/603)), the start menu
  no longer fitted a 360x640 phone with a saved game; it fitted before (measured on `a35a042b` and `f8c82b9f`).

### 2.3 Why now

The campaign (screens, goal panel, 20 missions) has just arrived and more screens are coming.

## 3. Goals, non-goals, constraints and principles

**Goals**

- New screens and content are covered without editing the test.
- A red run is a real defect and can be repeated with one command.
- It runs independently of the other workflows.
- What it does not reach is visible.

**Non-goals** (explicitly out of scope)

- Whether a rule or number is right (engine tests).
- How a screen looks (screenshots).
- Performance, the realistic (GPU) map, a real browser or device.
- Replacing the widget tests.

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Runs on a Linux runner without an emulator | device builds are too slow to gate on (`CLAUDE.md`) |
| C-02 | No change to the game's behaviour | a test must not move the game |
| C-03 | No change to an existing workflow | owner, 2026-12-24: independent of the other CI/CD |
| C-04 | No GPU: the realistic map cannot be drawn | headless widget tests (1 % of `lib/ui_scene` ran) |

**Guiding principles**

1. The test names no screen. The only button it knows is `continue`, to enter a saved game.
2. Lists of content come from the catalogs, never from the test.
3. Every check holds on every screen.
4. Never test less in silence: a start state that does not show up fails the run.
5. No stored click paths and no list of tolerated findings.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | Finds what can be tapped at run time, without a list | MUST | D-01 |
| R-02 | Starts from engine-made games and from every scenario and mission | MUST | D-05 |
| R-03 | Fails on every finding of the checks in 6.2 | MUST | |
| R-04 | A finding names run, seed, last actions, source line and has a picture | MUST | |
| R-05 | Has its own workflow | MUST | D-02 |
| R-06 | Reports the changed UI lines it did not run | SHOULD | D-08 |
| R-07 | Runs longer with new seeds every night | SHOULD | |

| ID | Requirement | Priority |
|---|---|---|
| N-01 | Same code and seed give the same actions | MUST |
| N-02 | The pull request job ends within 10 minutes on a GitHub runner (proposal) | SHOULD |
| N-03 | No save files or other fixtures that go stale | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Run | one crawl: a start state, a window size, a seed, a number of steps |
| Start state | what is on screen when the run begins: the title, or a saved game made by the engine |
| Check | a rule that must hold on every screen |
| Finding | a broken check |
| Reach | share of the executable lines of `flutter_app/lib` (without `lib/ui_scene`) that the runs executed |

## 6. The concept

### 6.1 Overview

Four parts: a **planner** writes the list of runs from the catalogs; the **explorer** acts on the app; the **checks**
watch after every action; the **reach report** compares what ran with what the pull request changed.

### 6.2 Rules

**One step of the explorer**

1. List the tappable widgets that can be hit now.
2. Name each by key, else tooltip, else text, else icon (ids and numbers folded).
3. Draw one action (6.3). A tap prefers a name not tapped before.
4. Let the app settle with a fixed number of frames (the map animates for ever, so "until idle" would never end).
5. Run the checks.
6. After 30 steps without a new name, go back to the title and, for a saved game, enter it again.

**Checks**

| Check | Catches | In the prototype |
|---|---|---|
| No uncaught exception | crashes of a screen | yes |
| No overflow that costs something: no text less than 85 % visible, no control that does not react where it is drawn | cut-off content | yes |
| No text key on screen | a missing translation | yes |
| No printed `Error…` / `… failed:` | failures the app catches and only logs | yes |
| No computer player threw (`TurnOrchestrator.agentErrors`) | AI crashes, which the round swallows | yes |
| The start state is on screen | a run that silently tests something else | yes |
| Save and load give the same state | a new field that is not saved | yes, as a test of its own |
| Some way out of every screen | dead ends | no |
| A run ends in time | hangs | yes (test timeout) |

The overflow check measures the render tree after every action. It does not count pixels: the warning stripes of the
debug build look the same for 1 px and for 60 px, 2 px of padding lose nothing, and Flutter reports an overflowing box
only the first time. What has to be scrolled to is not lost.

### 6.3 Numbers and tuning values (all proposals)

| Value | Pull request | Night |
|---|---|---|
| Window sizes (D-09, D-10) | iPhone browser 390x675, iPhone 18 Pro 402x874, iPhone 18 Pro Max 440x956 (the two phones with a safe area of 62 above, 34 below), MacBook Air 13.6" 1470x956 | the same |
| Text scale | 1.0 | 1.0 and 1.3 (1.3 reports only, see Q-02) |
| Game runs | new, after 40 rounds, late (up to 150), each in 4 sizes, 200 steps | 600 steps |
| Catalog runs | each scenario and mission, iPhone browser (the lowest window), 60 steps | 200 steps |
| Seeds | 1 | 3, taken from the run number |

The phones get the safe area because without it the test has 96 points more height than the device. The browser on the
phone keeps that area to itself; its window (390x675) is read from the owner's screenshot, and a test at that size puts
the research sheet within 1 point of where the screenshot shows it. A browser window on the MacBook is lower than the
screen too (menu and tab bar); those runs use the whole screen.

Action mix: 10 % a random point (map and anything that is not a button), 8 % scroll, 4 % long press, 5 % a key of the
keyboard, the rest a tap on a control or, when nothing is new, sometimes "back".

### 6.4 User interface and interaction (for the developer)

A red run shows, per finding: the message and source line, the start state and size, the last eight actions, and a
picture. To repeat it:

```bash
flutter test crawler/plan_test.dart
```

```bash
flutter test crawler/generated/after_40_390x675_test.dart --dart-define=SEED=1
```

The job summary holds the reach report, for example:

```
lib/ui3d/hud/mission_panel.dart       37/40   92%
lib/ui3d/hud/round_digest_sheet.dart   0/2     0%
TOTAL 141/168 changed UI lines run (84 %)
```

### 6.5 Computer players and AI behaviour

Game runs start from a game the engine has played: the computer logic plays the human side too
(`TurnOrchestrator.playPlayer`). A change to the AI changes these states and therefore the paths. That is wanted (the
states stay true to the game) and means a run is comparable only on the same code.

### 6.6 Special cases and edge cases

- **Static state of the app.** The save service keeps hooks into the app that ran last. Each run is therefore its own
  test file, so its own isolate (ADR-002).
- **Start-up steps.** `main()` does work before the app (`AppTexts.load`, `Campaign.install`). The crawler must use
  the same function, `bootstrap()`, or it tests an app that does not exist. The prototype missed `Campaign.install`
  at first: the mission panel never ran.
- **Fonts.** The test engine's font is wider than real letters. Every family the app names (`Roboto`, `Georgia`, the
  icons) is loaded; else overflows are invented. A text style that names no family still gets the square test font: the
  notice bar was reported off screen at text scale 1.3, and is not with real letters. The app should name a family
  there.
- **Destructive buttons** (delete a save, leave the game) are fine: the storage is a fresh mock.
- **A finding that is also on `main`.** A pull request with new buttons steers the path elsewhere and may meet an old
  defect. It is still a defect. The report says whether the failing line is part of the diff (proposal).
- **Known findings.** There is no allow list. A check or setting joins the gate only when it is green (D-06).

### 6.7 Comparison matrix

| | Today | Scripted end-to-end paths | This concept |
|---|---|---|---|
| New screen | tested when someone writes a test | needs a new or changed script | found by itself |
| Moved or renamed button | some widget tests change | scripts break | nothing to do |
| Checks what it should do | yes | yes | no, only that nothing breaks |
| Blind spots | unknown | unknown | listed per pull request |

### 6.8 Future scope (named, not forgotten)

- A "war" start state (armies face to face), so that combat verdicts and launches are reached.
- A short smoke test of the built web app in a browser (`deploy-pages.yml` already builds it).
- A second language (the missing-text check then runs per language); right-to-left.
- Loading saves of older versions (needs fixtures, so a test of its own).

### 6.9 How to extend it later

| New | What to do |
|---|---|
| Screen, button, encyclopedia page | nothing |
| Scenario or mission | nothing (catalog) |
| A new catalog | one line in the planner |
| A screen that needs a situation | a start state: a function that returns a `GameState` |
| A new rule for every screen | one check |
| A new font or start-up step | the test config or `bootstrap()` |

## 7. Visuals: mockups and screenshots

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | ![Start menu at 360x640](images/01-start-menu-360x640.png) | The start menu at 360x640 with a saved game: "Options" looks lost under the warning stripes; measured, it is 98 % visible but reacts only in its upper part (21.3; 360x640 is not a target size, D-09) | picture taken by the prototype on `d43f21f` (test renderer) |
| 2 | ![Research detail with the cut line](images/02-research-line-cut-390x675.png) | The defect found on `main`: research "Drill" in an iPhone browser without a library; the red line saying why it is locked is cut off at the bottom | test renderer at 390x675 on `8bde950`, warning stripes switched off |

## 8. Where the content of this document lives

| Looking for | Section |
|---|---|
| What was decided, when and why | 9 |
| What was considered and rejected | 10 |
| Why the software is built this way | 11 (ADRs) |
| Pictures of structure and flow | 12 |
| What is unclear | 15 |
| What reviewers found and what was done | 18 |
| What changed in this document and when | 19 |

## 9. Design decisions

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-24 | A crawler that discovers the app, not scripted click paths | grows with the app without edits (owner: likes that) | Decided |
| D-02 | 2026-12-24 | A workflow of its own, independent of the other CI/CD | owner's request | Decided |
| D-03 | 2026-12-24 | Runtime is headless `flutter test` | seconds per run, no device, real widgets and engine | Proposed |
| D-04 | 2026-12-24 | One isolate per run; run files are generated from the catalogs | static state leaked between runs | Proposed |
| D-05 | 2026-12-24 | Start states are made by the engine, not stored | no fixtures to maintain | Proposed |
| D-06 | 2026-12-24 | No allow list of findings | it would need upkeep and hide defects | Proposed |
| D-07 | 2026-12-24 | The code lives in `flutter_app/crawler/`, outside `test/` | the existing job does not run it; no workflow to change | Proposed |
| D-08 | 2026-12-24 | The reach report informs and never fails a run | a number to chase would invite hollow runs | Proposed |
| D-09 | 2026-12-24 | Window sizes: iPhone 18 Pro, iPhone 18 Pro Max, MacBook Air (13.6"; there is no 14" Air) | the owner's devices; the sizes proposed before were too small | Decided |
| D-10 | 2026-12-24 | The game in an iPhone browser, 390x675, is a further size; the catalog runs use it | the owner plays there; it is the lowest window | Decided |
| D-11 | 2026-12-24 | An overflow counts when a text is hidden or a control does not react, not from a number of pixels | the pixels and the pictures misled twice | Proposed |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Scripted journeys with `integration_test` | precise expectations | rework with every change of the UI |
| A-02 | Maestro, Patrol or Appium on an emulator | real device | slow (C-01) and scripted |
| A-03 | Playwright on the web build | real browser | Flutter draws to a canvas: needs semantics and scripts; kept for a later smoke test |
| A-04 | A crawler that remembers a graph of screens and replays paths | more systematic | more code; random with a preference for new names reaches much already; revisit if reach stalls |
| A-05 | Golden pictures | catches looks | every visual change updates them |
| A-06 | Keep failing paths as regression tests | cheap | they break when the UI changes; the fix gets an ordinary widget test |
| A-07 | A tag inside the existing `flutter-app` job | no new workflow | not independent (D-02) |
| A-08 | Fail only on findings that are new against the base (like the determinism job) | no old defects in the way | base and head walk different paths, so "new" would be noise |
| A-09 | Stored save files as start states | exact | stale with each change of the save format |
| A-10 | A 360x640 phone as a further size | it showed a start menu button that reacts only in its upper part, which none of the chosen sizes shows | the owner chose larger devices (D-09) |

## 11. Software architecture

### 11.1 Components and responsibilities

| Part (in `flutter_app/`) | Responsibility |
|---|---|
| `lib/bootstrap.dart` (new) | everything `main()` does before the app; used by `main()` and the crawler |
| `crawler/flutter_test_config.dart` | texts and real fonts |
| `crawler/plan_test.dart` | writes one file per run into `crawler/generated/` (ignored by git) |
| `crawler/starts.dart` | engine-made games, scenarios, missions |
| `crawler/explorer.dart` | the step of 6.2 |
| `crawler/checks.dart` | the checks, pictures, the findings report |
| `crawler/reach.py` | reach of a pull request from the coverage file |
| `.github/workflows/ui-crawler.yml` (new) | the job |

The prototype's `crawler.dart` is about 250 lines; the built version should stay in that order of size.

### 11.2 Data model and persistence

Nothing new in `GameState`, no change of the save format.

### 11.3 Interfaces and commands

The crawler depends on: `bootstrap()`, `appOverrides`, the `continue` key, `SaveGameService.autoSave`,
`gameStarterProvider`, `TurnOrchestrator.playPlayer`, `ScenarioCatalog.all`, `Campaign.missions`. A change to one of
these breaks the build of the crawler at once, not in silence (the key: the start-state check of 6.2).

The workflow:

```yaml
name: ui crawler
on:
  pull_request:
    paths: ['flutter_app/**', 'packages/**', '.github/workflows/ui-crawler.yml']
  push:
    branches: [main]
    paths: ['flutter_app/**', 'packages/**', '.github/workflows/ui-crawler.yml']
  schedule:
    - cron: '23 1 * * *'
  workflow_dispatch:
    inputs:
      seed: { description: 'seed to repeat', required: false }
concurrency:
  group: ui-crawler-${{ github.ref }}
  cancel-in-progress: true
jobs:
  crawl:
    runs-on: ubuntu-latest
    timeout-minutes: 30
    # checkout (full history for the reach report), flutter, pub get, plan, run with --coverage,
    # reach report into the job summary, upload build/crawler/ when red
```

### 11.4 Determinism, performance and platform constraints

- Seeds fix the explorer and the engine. Four runs of 150 steps, done twice, gave identical action sequences (an
  earlier prototype on `a35a042b`); three runs repeated on `d43f21f` gave the same number of findings. The
  settle step waits 5 ms of real time for file and asset loading; on a slow machine this could break N-01 (K-01).
- 31 runs took 231 s on 4 cores, about 7 s of wall time per run. Each new mission adds that much. If the job passes
  10 minutes, it is split into a matrix.
- Not measured on a GitHub runner, and set-up (Flutter, packages) is not in the 231 s.

### 11.5 Architecture decision records (ADR)

#### ADR-001: the widget-test binding is the runtime

- **Status:** Proposed
- **Date:** 2026-12-24
- **Context:** C-01, C-04; the whole app, engine included, is Dart and runs in a widget test.
- **Decision:** crawl with `flutter_test`, the real app widget, a mocked storage.
- **Consequences:** fast and repeatable; blind to the GPU map, the browser's storage and platform code.
- **Alternatives:** A-02, A-03.

#### ADR-002: one isolate per run

- **Status:** Proposed
- **Date:** 2026-12-24
- **Context:** hooks of `SaveGameService` kept pointing at a disposed app; a second run's save failed with a printed
  line only, and the run silently began as a new game.
- **Decision:** one generated test file per run; inside a run the app is never rebuilt (restart = back to the title).
- **Consequences:** runs are independent and run in parallel; generated files must be ignored by git.
- **Alternatives:** resetting every static by hand (a new one would be forgotten).

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

```mermaid
flowchart LR
    C[Catalogs: scenarios, missions] --> P[Planner]
    P --> R[Runs, one isolate each]
    E[Engine] -->|start states| R
    R --> X[Explorer]
    X -->|actions| A[The app]
    A --> K[Checks]
    K --> F[Findings with pictures]
    R -->|coverage| Q[Reach report]
    D[Pull request diff] --> Q
```

### 12.2 Structure (class diagram)

```mermaid
classDiagram
    class Run {
        +String start
        +Size size
        +int seed
        +int steps
    }
    class Explorer {
        +step()
    }
    class Check {
        +inspect()
    }
    class Finding {
        +String message
        +String line
        +List~String~ lastActions
    }
    Run --> Explorer
    Explorer --> Check
    Check --> Finding
```

### 12.3 Behaviour (sequence diagram)

```mermaid
sequenceDiagram
    participant T as Run
    participant E as Engine
    participant A as App
    participant X as Explorer
    participant K as Checks
    T->>E: make the start state
    T->>A: save it, boot, tap continue
    loop steps
        X->>A: one action
        A-->>K: screen, errors, printed lines
        K-->>T: findings
    end
    T-->>T: fail if there is a finding
```

### 12.4 Life cycle (state diagram)

```mermaid
stateDiagram-v2
    [*] --> Prepare
    Prepare --> Crawl: start state on screen
    Prepare --> Red: start state missing
    Crawl --> Crawl: step
    Crawl --> Title: 30 steps without news
    Title --> Crawl
    Crawl --> Green: steps done, no finding
    Crawl --> Red: steps done, findings
```

### 12.5 Logic (flowchart)

```mermaid
flowchart TD
    S[List tappable controls] --> D{Draw an action}
    D -->|point, scroll, long press, key| G[Do it]
    D -->|control| N{A name not tapped yet?}
    N -->|yes| T[Tap one of them]
    N -->|no| B[Tap any, or go back]
    G --> W[Settle]
    T --> W
    B --> W
    W --> C[Run the checks]
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | none | |
| Computer players / AI | used to make start states | none |
| Saves and migration | none; the round trip is checked | |
| Replays, commands, determinism | none | |
| Backend / multiplayer | none (not crawled) | |
| UI and rendering | `bootstrap()`; defects it finds get fixed | small |
| Balance | none | |
| Performance | none in the app; about 4 min of CI per push, plus set-up | |
| Documentation and tests | a note in `CLAUDE.md` on how to repeat a red run | with stage 1 |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Flaky: real waits make the same seed act differently | low (not seen) | high: the gate loses trust | fixed frames; compare two runs of a seed at night (proposal) |
| K-02 | False alarms from fonts | seen | medium | load every family; a picture with each finding |
| K-03 | Tests less than it says | seen twice | high | start-state check, `bootstrap()`, reach report |
| K-04 | An old defect turns an unrelated pull request red | medium | medium | repeat command, picture, "line in diff" note; Q-01 |
| K-05 | Run time grows with the catalogs | certain, slowly | low | matrix |
| K-06 | Chance misses a path | certain | medium | nightly seeds, start states, reach report |
| K-07 | Green is read as "the feature works" | medium | medium | non-goals; widget and engine tests stay |
| K-08 | A finding is judged by its picture: the warning stripes cover about a tenth of the panel, whatever the overflow | seen | high: false reports | the check measures what is hidden or cannot be tapped (D-11) |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Does a red crawl block a merge? (`CLAUDE.md`: all checks but `apk`/`ipa` must be green, so a new one does by default) | block from the start; report only for two weeks (add it to the ignored jobs) | report only for two weeks, then block | stage 1 | Open |
| Q-02 | Gate text scale 1.3? It finds the research detail hiding the greyed-out "Research" button today (21.3) | now; after they are fixed; never | after they are fixed | stage 3 | Open |
| Q-03 | Who hears of a red night? | the red run only; an issue | the red run first | stage 2 | Open |
| Q-04 | A browser smoke test later? | yes; no | yes, small and separate | after stage 3 | Open |
| Q-05 | Add the height of the game in an iPhone browser as a size? The owner plays there | yes; no | yes | stage 1 | Closed: yes (D-10) |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | `bootstrap()`, explorer, checks, start states, planner, workflow; fix the defects of section 21.3 | green on `main`; the same seed twice gives the same actions; under 10 min on GitHub | game behaviour, other workflows | Go |
| 2 | pictures as artifact, reach report in the job summary, night seeds | a red run can be repeated from its report alone | | 1 |
| 3 | war and late-era start states, the way-out check, text scale 1.3 | reach above 70 % at night (proposal) | | 2 |

**Approval gate.** Nothing is built before an explicit "Go". Not approved yet.

**Slicing into pull requests**

1. `bootstrap()` and the layout fixes.
2. Crawler and workflow (stage 1).
3. Reach report and night run (stage 2).
4. Start states and checks (stage 3).

Feature flags and compatibility: none. Rollback: delete the workflow and `flutter_app/crawler/`.

## 17. Test and validation plan

- The checks are tested with planted faults: a small widget that overflows, throws, shows a key; each must be found.
- Determinism: two runs of one seed, action by action.
- Acceptance: on `main` green; a planted exception in any screen reached is red.
- Done with the prototype: section 21.

## 18. Review log

No review yet.

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| | | | | |

## 19. History

| Date | Change |
|---|---|
| 2026-12-24 | The iPhone browser added as a size (D-10, Q-05); it is 390x675, not the 402x696 named before (the screenshot was read with the wrong width). Overflows are measured by what they cost (D-11). Measured on `8bde950` (21.3). |
| 2026-12-24 | Corrected: the layout findings are far smaller than reported before (21.3, K-08, Q-05), after the owner's screenshot. |
| 2026-12-24 | Window sizes changed to the owner's devices, phones with safe area (D-09); measured again on `e6cdfe8`. |
| 2026-12-24 | Document created, with prototype and measurements. |

## 20. References

- Code: `flutter_app/lib/main.dart`, `flutter_app/lib/screens/start/start_screen.dart`,
  `flutter_app/lib/ui3d/hud/tech_tree_3d.dart`, `packages/game_core/lib/src/agents/turn_orchestrator.dart`,
  `packages/game_scenarios/lib/src/campaign/campaign.dart`
- Related docs: [campaign concept](../campaign/ConceptCampaign.md), [concept rules](../README.md)
- Screen sizes (third-party references, not Apple's pages, read 2026-12-24):
  [iPhone 18 Pro Max viewport](https://getbreakpoints.com/devices/iphone-18-pro-max),
  [its safe area](https://safearea.info/iphone-18-pro-max),
  [iPhone viewports](https://duoresponsive.com/devices/iphone/),
  [MacBook screen sizes](https://picturesizes.com/specs/devices/macbook/). The sources differ on the top safe area of
  the iPhone 18 Pro; 62 is used.

## 21. Appendix

All measured on 2026-12-24 in a Linux container with 4 cores, Flutter 3.50.3. Scripts: [`analysis/`](analysis/README.md).

### 21.1 Reach

| Setup | Commit | Reach |
|---|---|---|
| Taps on controls only, new game, 2 sizes, 600 steps each | `a35a042b` | 45.0 % |
| + random points, scrolling, long press, keys | `a35a042b` | 47.4 % |
| + engine-made games, icon buttons told apart, 6 separate runs of 200 steps | `a35a042b` | 57.0 % |
| The same with 600 steps and 3 seeds (18 runs) | `a35a042b` | 68.9 % |
| Planner: 31 runs with scenarios, missions and 360x640 | `d43f21f` | 62.1 % |
| Planner: 31 runs on the sizes of D-09 | `e6cdfe8` | 65.4 % |
| Planner: 34 runs on the sizes of D-09 and D-10 | `8bde950` | 66.6 % |

Never reached with the 360x640 planner include wall plans, the troop panel, sending a unit to build, the save/load window of
the 3D screen and the nuclear launch.

### 21.2 Does it grow by itself?

Changed UI lines of merged pull requests (lines that still exist) that the 31 runs executed, with no change to the
crawler for them:

| Pull request | Lines run |
|---|---|
| [#567](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/567) encyclopedia | 1694 of 2077 (82 %) |
| [#603](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/603) campaign screens | 141 of 168 (84 %) |
| [#605](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/605) words for refused commands | 7 of 16 (44 %) |

#605 shows the other side: its missed lines are mostly in the deal builder and the round digest, in parts the runs
did not get to.

### 21.3 Findings

On `main` at `8bde950`, normal text size, 2026-12-24: 34 runs, run twice (seed 1, and seed 2 with 250 steps). **One
defect**, at `tech_tree_3d.dart:264`, in the iPhone browser only; nothing else in either pass. Save and load gave the same
state for the free game, both scenarios and all 20 missions.

The research detail, every one of the 122 technologies at 390x675, by geometry:

| State of the game | What is lost |
|---|---|
| No library yet (round 1) | at 72 technologies the red line saying why is cut, at 5 of them it is gone. The line is pinned below the scrolling text, so scrolling does not bring it up |
| With a library: nothing researched; one technology open, with 0 to 3 free universities; open but not affordable | nothing is cut; every button that can be pressed is fully visible |

No finding at 402x874, 440x956 and 1470x956. In the first pass 17 further overflows cost nothing and were not reported.

Extra pass at text scale 1.3, not part of the gate (on the same commit, the browser then taken as 402x696): the same
line, and the greyed-out "Research" button (which cannot be pressed without a library), are hidden.

Measured earlier and not repeated: the start menu at 360x640 with a save (`f3d5b4b`, not a target size) overflows by
29 px; "Options" is 98 % visible, but taps at half and 80 % of its height do nothing.

### 21.4 Other experiments

- Four faults planted in the statistics screen, the diplomacy window, the income view and an encyclopedia page were
  all found by 6 runs of 200 steps in 1 min 47 s (`a35a042b`).
- The overflow check was tried on four cases measured by hand: it reports the dead button and the cut line, and passes
  an overflow of 11 px that loses nothing and a sheet that fits.
- With the test engine's default font, a crawl reported three overflows that vanish with Roboto. With `Georgia` not
  loaded, the start title wrapped and an overflow was reported where there is none (360x640, scale 1.15, no save).
