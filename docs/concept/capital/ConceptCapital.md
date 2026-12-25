# Capital rule: losing the capital

> **Status banner**
> **IMPLEMENTED** (2026-12-24): approved by the owner on 2026-12-24 and built as described. Measurements from computer games:
> section 21.3.

| | |
|---|---|
| **Status** | Implemented |
| **Created** | 2026-12-24 |
| **Last updated** | 2026-12-24 |
| **Implementation** | 2026-12-24, [PR 648](https://github.com/ChristianScheub/flutter_strategytown/pull/648) |
| **Scope** | free game and scenarios (not campaign missions); engine, computer players, app, codex |
| **Related** | [PR 627 (storage limit, concept)](https://github.com/ChristianScheub/flutter_strategytown/pull/627), [PR 640 (Victory tab)](https://github.com/ChristianScheub/flutter_strategytown/pull/640) |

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

Every player has a capital from the start. Whoever loses it has 15 rounds to take it back or to pay for a new one.
If neither happens, the realm falls to the holder of the old capital: cities, land, buildings and stores change
hands and the soldiers disband. A country can thus be knocked out by one well-placed campaign instead of by taking
every one of its cities. The price of a new capital grows with the era and doubles with every further capital lost.

### 1.2 In plain words

Today a war is over only when nothing of the enemy is left. In a big game that means hundreds of cities, long after
it is clear who has won. With this rule the capital matters: take it and hold on, and the country is yours. The other
side gets a fair chance: fifteen rounds to win it back, or enough savings to move the government elsewhere.

## 2. Background and motivation

### 2.1 Current state

Checked in the code on 2026-12-24 (`main` at e794c68c; the measurements below are a little older, at 9b15bf9).

| Piece | Where | What it does today |
|---|---|---|
| Capital | `rules/city_area.dart` | the city a player named, else its city of level 8; only the capital reaches level 8 |
| Naming a capital | `rules/build_rules.dart` (`moveCapital`) | 200 wood, 200 stone, 100 food; once every 10 rounds |
| Capture | `rules/city_fall.dart` | level halved, 1/N of the stores looted; the victim's capital entry is removed |
| Elimination | `models/game/game_state.dart` (`isEliminated`) | no city centre, settler, barracks or fighter left; or no city and no settler for 10 rounds (`homelessLimit`) |
| Victory | `GameState._conquestOver`, research victory | last player or alliance standing, or AGI II |

Measured with computer players on 2026-12-24 (throwaway probes, not in the repository):

- Europe 2020 with 36 hard computer countries: after 200 rounds 31 to 36 are still in the game and the largest holds
  about 5 % of the cities.
- A capital hardly exists today: none of the 36 countries has one at the start, 2 to 3 have one after 175 rounds.

### 2.2 Problem

The late game drags. It is often decided long before it ends: a player who can field hundreds of soldiers still has to
take every city of every opponent. There is no surrender, no round limit and no other shortcut.

### 2.3 Why now

The owner asked for it on 2026-12-24 after an analysis of the late game.

## 3. Goals, non-goals, constraints and principles

**Goals**

- A war against one opponent can be finished by taking and holding one city.
- The loser gets a real chance to react, and the price of escape grows with the game.
- The computer players use the rule in both directions.

**Non-goals**

- No score victory, no round limit, no dominance threshold.
- No change to towers, training limits or combat (the owner does not see them as a problem).
- No support for saved games made before the rule.

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | All player-visible text lives in `translations.json`. | CLAUDE.md |
| C-02 | Campaign missions play as before. | D-12 |
| C-03 | The same seed and commands give the same game (no hidden randomness, fixed iteration order). | repository rule (determinism) |

**Guiding principles**

1. One city, one countdown: the state of the rule is visible to the player it concerns at all times.
2. A countdown is never shortened by what happens to the old capital.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | Every player has a capital from its first city on. | MUST | D-01 |
| R-02 | Capturing a capital starts a countdown of 15 rounds. | MUST | D-02 |
| R-03 | When it runs out, the holder of the old capital gets all cities, buildings and stores; all units of the loser vanish. | MUST | D-03 |
| R-04 | A change of holder gives the new holder at least 5 rounds to hold; the end never moves earlier. | MUST | D-04 |
| R-05 | Retaking the old capital (by the loser or an ally) or naming a new one ends the countdown. | MUST | D-02, D-05 |
| R-06 | Naming a capital costs wood, stone and iron by the payer's era; it doubles from the second lost capital. | MUST | D-06 |
| R-07 | The 10-round pause between moves does not apply after a capture. | MUST | D-07 |
| R-08 | A player without city and settler has 15 rounds, and never less than a running countdown. | MUST | D-08 |
| R-09 | The computer names a new capital, tries to retake the old one and prefers enemy capitals as targets. | MUST | D-10 |
| R-10 | The app shows the countdown to both sides, the price, and a codex article. | MUST | D-11 |

| ID | Requirement | Priority |
|---|---|---|
| N-01 | The new state is saved, loaded and replayed. | MUST |
| N-02 | No measurable slowdown of a computer round. | SHOULD |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Mission | a scenario with objectives (the campaign missions); "a scenario" without that is Europe and the like |
| Capital | the city a player governs from; only it can reach level 8 |
| Old capital | a captured capital while its countdown runs |
| Claim | the running countdown: whose capital it was, which city, who holds it, when it ends |
| Loser | the player whose capital was captured |
| Holder | the player who owns the old capital now |

## 6. The concept

### 6.1 Overview

Capture of a capital creates a claim. A claim ends in one of three ways: the loser (or an ally) gets the city back, the
loser names a new capital, or the countdown runs out and the realm passes to the holder.

### 6.2 Rules

1. **Capital from the start.** The first city a player owns is its capital: the one it founds, or, for a player that has
   founded none yet, the first one it takes (never the old capital of a running claim: a player whose only city is such
   a capital has none until the claim ends, then that city becomes it). In a scenario that is the real capital of the
   country (the scenario founds it first).
2. **Capture.** When another player captures a capital in round T, a claim starts. Its last round is T + 15 (game
   rounds); the realm passes at the end of that round. Every such capture counts as a lost capital, also when the city
   is taken back later.
3. **Escape.** While the claim runs the loser can (a) retake the old capital, which makes it the capital again, or
   (b) name another of its cities the capital for the price below. Either ends the claim. Peace does not stop the
   countdown; a peace can be broken after its 2 locked rounds.
4. **Change of holder.** When the old capital passes to a third player, the end becomes the later of the current end
   and 5 rounds from the change. Every further change counts 5 rounds anew.
5. **Allies.** Whenever the old capital changes hands, by capture or because a realm passes on, it goes back to the
   loser and the claim ends if the new owner is the loser or its ally. The buildings in the city's core that came with it
   go back too; resources looted stay where they are. Loser and holder cannot become allies while the claim runs,
   neither directly nor by joining each other's alliance.
6. **Expiry.** All cities, buildings and stores of the loser go to the holder, all units of the loser vanish, and the
   loser is out. A transferred city above level 7 falls to level 7 (only the capital may reach level 8). Claims that end
   in the same round are settled in the order in which the capitals were captured, and each settlement changes the
   holders before the next one is looked at.
7. **Out early.** A loser with nothing left (no city, settler, barracks or fighter) is out at once, as today, and its
   realm passes to the holder at the end of that round, unless it has a living ally (who may take the city back). Then
   it stays in until the claim ends. A loser who is only homeless (no city, no settler) is never out before the
   claim ends (R-08).
8. **No demolishing.** Nobody can demolish a capital: neither a player its own nor the holder an old one. While a claim
   runs, the loser cannot demolish anything and cannot give resources away (payments and trade in deals); trades it
   already runs end without counting as a broken treaty.
9. **No free capital.** A player who has lost its capital gets no new one by founding or taking a city or by raising one
   to level 8. While it has none, no city of its can reach level 8. The holder cannot name the old capital of a running
   claim as its own.

Examples for rule 4, counted in rounds since the capture:

| Change of holder in round | Ends after round |
|---|---|
| none | 15 |
| 3 | 15 (the new holder's 5 rounds are over in round 8, so the end stays at 15) |
| 14 | 19 |

### 6.3 Numbers and tuning values

| Value | Now | New |
|---|---|---|
| Rounds of a claim | - | 15 |
| Rounds a new holder must hold | - | 5 |
| Rounds without city and settler | 10 | 15 |
| Price of naming a capital | 200 wood, 200 stone, 100 food | wood, stone and iron by era, below (no food any more) |
| Pause between moves | 10 rounds | 10 rounds, not after a capture |

Price of naming a capital, the same amount of wood, stone and iron, by the highest era the paying player has ever
reached (losing every library forgets the research, but not the price):

| Era | I | II | III | IV | V | VI |
|---|---|---|---|---|---|---|
| Amount of each (proposal, accepted by the owner) | 500 | 4,000 | 15,000 | 30,000 | 60,000 | 400,000 |

The price doubles from the second lost capital on. Multiplier by the capitals a player has lost so far: 0 or 1 → ×1,
2 → ×2, 3 → ×4, and so on. It applies to every move, also a voluntary one, so that nobody moves the capital away just
before it falls.

### 6.4 User interface and interaction

- **Countdown.** A standing panel on the map shows both sides how many rounds are left; the diplomacy window and the
  standings say it too, and so does the Victory tab of the Empire. The old capital is marked in its city panel.
- **Before an attack.** The preview of a capture says that the city is a capital, or what taking it back does.
- **Naming a capital.** The confirmation shows the price of the player's era and, after a loss, that it is doubled.
- **Messages.** The round report names captures of capitals, changes of holder, escapes and realms that pass on.
- **Codex.** A rule article "Capital" explains the rule with the numbers taken from the engine.

### 6.5 Computer players and AI behaviour

- With a claim against it, a computer player names the safest of its larger cities as soon as it can pay. While it
  cannot, but its income would cover the price in time, it holds that amount back.
- The old capital is its campaign goal. At peace with the holder it declares war when it cannot pay, and it neither
  offers nor accepts peace or a pact with the holder while the claim runs.
- When choosing a campaign city, an enemy capital counts as closer than it is (a bonus, like the library today).
- This applies to every computer level.
- A holder the army cannot walk to is not marched on while another enemy can be (D-29).
- The player's autopilots keep the price back from their purchases under the same condition as a computer player, and
  the money order says so (D-27). A purchase by hand is never held back, and buildings on
  self-repair are still paid at the end of the round.

### 6.6 Special cases and edge cases

- **Missions** (section 5) keep today's behaviour entirely (D-12).
- **A city centre cannot be destroyed** (strikes and rams leave it at 1 health) and a capital cannot be demolished, so
  an old capital stays in the game until the claim ends.
- **The holder loses its own realm** to another claim: the old capital passes with it, so the holder changes (rule 4).
- **The loser has no other city**: it can found one with a settler and then name it.
- **The loser is homeless and has a claim**: it stays in the game until the claim ends.
- **Two players take each other's capital:** two claims. The one that captured first wins if both run out in the same
  round: its claim is settled first, which gives it the other's whole realm, its own old capital included.
- **Chains** (A's old capital held by B, B's by C): settled by rule 6; a realm passing on changes the holder of the
  claims it contains, and a change of holder gives 5 more rounds. If C is A's ally, A's capital goes back to A instead
  (rule 5).
- **A game that is won** before a claim ends is over; nothing more passes.
- **A realm that passes to an ally of another loser** gives that loser its old capital back with every building of the
  passing realm on its core, also ones the holder built itself.
- **Duplicate landmarks** after a transfer stay (as after a capture today).

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Finishing an opponent | take every city, building trainer and fighter | hold its capital for 15 rounds |
| Capital | rare (level 8 or named) | every player, from the first city |
| Moving the capital | cheap | priced by era |
| Without city and settler | 10 rounds | 15 rounds |

### 6.8 Future scope (named, not forgotten)

- A dominance victory. (The surrender button named here first was built on 2026-12-24, see 6.10.)
- A round limit with a ranking for the big scenarios.

### 6.9 How to extend it later

The numbers sit in one place (`CapitalRules`), and so does the test that excludes missions.

### 6.10 Giving up

A person can give up from the second round on, computer players never do. The rule is in `SurrenderRules`; the owner
chose its screen flow from three drafts (2026-12-24).

| Case | What happens |
|---|---|
| The only person in the game | The game is over, a defeat. Nothing on the map changes, so the end screen offers **Undo giving up** until the game is left. |
| Other people at the same screen, countdown running | Whoever holds the old capital gets the realm at once, as if the countdown ran out. No undo. |
| Other people at the same screen, no countdown | The computer plays the country on, at the level of the other computer players. No undo. |
| A mission | It counts as failed; "Play again" is on the end screen, and the undo. |

Two ways lead there. **More > Game > Give up…** is always there (the search of More also finds it by "surrender",
"resign" and "quit"). While the own capital is taken, the countdown box has **Options · give up**: a sheet with the
rounds left, how many fighters of the holder stand at the old capital and how many one has, what a new capital costs
and whether it is still to be had, and giving up last. Every way ends in one question whose safe answer is in focus.

While the give-up can be taken back, the statistics of a game with fog of war keep the other armies hidden. Giving up
saves nothing by itself (like any other end of a game). A round that is running, also one the computer plays for the
person, is let finish first.

| The countdown box | The ways out | The question | The end | The More window |
|---|---|---|---|---|
| ![countdown](screenshots/give-up-countdown.png) | ![ways out](screenshots/give-up-options.png) | ![question](screenshots/give-up-question.png) | ![end](screenshots/give-up-end.png) | ![menu](screenshots/give-up-menu.png) |

`GiveUp` is a command like every other one (recorded and replayed). Taking it back is the app's: it restores the state
from before and drops the command from the recording.

## 7. Visuals: mockups and screenshots

No mockups were made. The built screens (from `flutter_app/test/screenshots/capital_screenshots_test.dart`):

| The countdown on the map | The diplomacy window | A new capital | The Victory tab |
|---|---|---|---|
| ![countdown](screenshots/countdown-desktop.png) | ![diplomacy](screenshots/diplomacy-desktop.png) | ![new capital](screenshots/new-capital-phone.png) | ![victory](screenshots/victory-phone.png) |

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
| D-01 | 2026-12-24 | Every player has a capital from the start: the real one in Europe, the first founded city in a free game. | almost nobody has a capital today, so the rule would never apply | Decided |
| D-02 | 2026-12-24 | 15 rounds to retake a captured capital or to name a new one. | the owner's idea: a chance to react | Decided |
| D-03 | 2026-12-24 | Then land, buildings and stores go to the holder; the soldiers disband. | with the soldiers it would snowball and slow the game down | Decided |
| D-04 | 2026-12-24 | A new holder needs 5 rounds; the end never moves earlier. | nobody should be rewarded for snatching the city in round 14 | Decided |
| D-05 | 2026-12-24 | An ally of the loser retaking the capital gives it back. | an ally must not inherit its friend | Decided |
| D-06 | 2026-12-24 | Price by era 500 / 4,000 / 15,000 / 30,000 / 60,000 / 400,000 of wood, stone and iron, doubling per further loss, also for voluntary moves. | today's price is trivial; the ladder rises monotonically | Decided |
| D-07 | 2026-12-24 | No move pause after a capture. | the pause would eat up to 10 of the 15 rounds | Decided |
| D-08 | 2026-12-24 | Without city and settler: 15 rounds, and never less than a running claim. | one number; the homeless rule must not cut a claim short | Decided |
| D-09 | 2026-12-24 | Peace does not stop the countdown. | a peace can be broken after 2 rounds | Decided |
| D-10 | 2026-12-24 | The computer names a new capital, retakes the old one and prefers enemy capitals. | otherwise the rule would work only for the human | Decided |
| D-11 | 2026-12-24 | No game option; old saves are not supported. | the owner has none to keep | Decided |
| D-12 | 2026-12-24 | Campaign missions are excluded. | missions have their own goals; several have no city | Decided |
| D-13 | 2026-12-24 | Naming a new capital stays possible while the old one is occupied. | it is the intended escape | Decided |
| D-14 | 2026-12-24 | The implementation pull request may be merged with a red `determinism` check (an exception the owner gave for this change, beyond the `apk`/`ipa` rule of CLAUDE.md). | the check compares games before and after; a rule change differs by design | Decided |
| D-15 | 2026-12-24 | A capital cannot be demolished, neither by its owner nor, as an old capital, by the holder. | otherwise the holder removes the way back, or an owner sidesteps the rule | Decided (implementer, under the owner's mandate) |
| D-16 | 2026-12-24 | After a loss no free capital: not by founding, not by reaching level 8. | otherwise the price and the countdown can be sidestepped | Decided (implementer, under the owner's mandate) |
| D-17 | 2026-12-24 | Claims that end together are settled in the order of the captures. | the order of the player list would decide arbitrarily | Decided (implementer) |
| D-18 | 2026-12-24 | The price follows the highest era ever reached. | research is forgotten without a library, so the price could be dodged | Decided (implementer) |
| D-19 | 2026-12-24 | No alliance between loser and holder while the claim runs. | an ally would inherit its friend | Decided (implementer) |
| D-20 | 2026-12-24 | When an ally retakes the capital, the buildings taken with it return too. | the loser could never get them back from an ally | Decided (implementer) |
| D-21 | 2026-12-24 | A loser with nothing left is out at once unless it has a living ally. | without any way back there is nothing to wait for | Decided (implementer) |
| D-22 | 2026-12-24 | The first city a player owns is the capital, founded or taken. | a player without one could not be touched by the rule | Decided (implementer) |
| D-23 | 2026-12-24 | While a claim runs, the loser cannot demolish or give resources away. | otherwise the realm can be emptied before it passes | Decided (implementer) |
| D-24 | 2026-12-24 | The holder cannot name the old capital of a running claim as its own. | one city would be in two claims | Decided (implementer) |
| D-25 | 2026-12-24 | Every capture of a capital counts for the doubling, also when retaken. | the literal reading of "every further lost capital" | Decided (implementer) |
| D-26 | 2026-12-24 | The old capital goes back also when a realm passing on brings it to the loser or its ally. | otherwise an ally inherits its friend through a chain | Decided (implementer) |
| D-27 | 2026-12-24 | The autopilots of a player keep the price of a new capital back from their purchases, not from repairs. | otherwise they spend what the one escape needs | Decided (implementer) |
| D-28 | 2026-12-24 | Nothing is held back with no city to name and no settler. | the price cannot be used | Decided (implementer) |
| D-29 | 2026-12-24 | A computer player leaves a holder it cannot walk to while it can fight another enemy. | the army would stand at the shore for the whole countdown | Decided (implementer) |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | The country surrenders at once when its capital falls. | simplest | no chance to react; in computer games capitals fall rarely either way |
| A-02 | Dominance threshold or score victory. | ends games | does not touch the case of many opponents; today's score is mostly economy |
| A-03 | Price derived from the dearest research of the era: half of it, or in eras I to III ten times it. | follows the research tables by itself | half is too cheap early; with ten times in I to III, era III cost more than era IV, so the price did not rise from era to era |
| A-04 | The soldiers change sides too. | more reward | snowball; hundreds of extra units per country |
| A-05 | Whoever holds the city when the 15 rounds end gets everything. | simple | rewards a late snatch |
| A-06 | No new capital while the old one is occupied. | suggested during the discussion | removes the intended escape |
| A-07 | Cap tower damage and training per round instead. | breaks stalemates between computers | the owner breaks towers with mastered units and wants to train many at once |
| A-08 | Derive who held a capital from the capture log. | no new saved fields | the log is bounded and is not rule state (ADR-001) |

## 11. Software architecture

### 11.1 Components and responsibilities

- A new rules file `rules/capital_rules.dart` owns the numbers and the life cycle: first capital, claim on capture,
  change of holder, escape, expiry and transfer, price, and whether the rule applies. Where it does not apply (missions),
  every old behaviour stays: the price of 200/200/100, the pause, naming by level 8, demolishing.
- `CityFall.take` (the one path by which a city centre changes hands) reports captures to it; `TurnService.finishRound`
  lets it settle expired claims before eliminated players are removed; `GameState.isEliminated` asks it about running
  claims.
- `BuildRules` (naming, demolishing, level 8), `DealRules` (giving resources away) and `DiplomacyRules` (alliance) ask
  it what is forbidden.
- A transfer of a realm does what a capture does for each building: self-repair off, silos lost, and units that now
  stand on closed land are moved out.
- The computer players get a small capital module and a target bonus.

### 11.2 Data model and persistence

New in `GameState` (written to the save, part of replays):

- `capitalClaims`: the running claims in the order of the captures: loser, city, holder, last round.
- `capitalsLost`: per player how many capitals it has lost (price, and no free capital again).
- `capitalEra`: per player the highest era reached (price).

The existing `capitals` and `capitalMoved` stay. The new fields join the value comparison and the keys of the caches that
depend on who is still in the game. `rulesVersion` rises, so recordings of the old rules are not replayed. There is no
migration of old saves (D-11).

### 11.3 Interfaces and commands

No new command: retaking is the normal capture, naming a capital is the existing `MoveCapital`.

### 11.4 Determinism, performance and platform constraints

Claims are settled in the order of the captures. The checks run once per capture and once per round end; the
elimination test stays a lookup in an empty list when there is no claim.

### 11.5 Architecture decision records (ADR)

#### ADR-001: A claim is stored state

- **Status:** Accepted
- **Date:** 2026-12-24
- **Context:** who held a city and since when cannot be derived from the buildings.
- **Decision:** store claims and the count of lost capitals in `GameState`.
- **Consequences:** new save fields; the replay fixture and the determinism sets change.
- **Alternatives:** A-08.

#### ADR-002: A fixed price ladder

- **Status:** Accepted
- **Date:** 2026-12-24
- **Context:** research costs rise unevenly from era to era.
- **Decision:** six constants in `CapitalRules`.
- **Consequences:** has to be checked when costs are rebalanced (see Q-01).
- **Alternatives:** A-03.

## 12. UML and other diagrams

### 12.1 Life cycle of a capital (state diagram)

```mermaid
stateDiagram-v2
    [*] --> Held: first city founded
    Held --> Claimed: captured by another player
    Claimed --> Held: retaken by loser or ally
    Claimed --> Held: loser names a new capital
    Claimed --> Claimed: holder changes (end moves only later)
    Claimed --> Fallen: countdown over, or loser eliminated
    Fallen --> [*]: realm passes to the holder
```

### 12.2 End of a round (flowchart)

```mermaid
flowchart TD
    A[towers fire] --> B[next turn]
    B --> C{claim over or loser out?}
    C -->|yes| D[realm to holder, units vanish]
    C -->|no| E[remove eliminated players]
    D --> E
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | new rule, price, elimination | `capital_rules.dart`, capture, round end |
| Computer players / AI | new behaviour in both directions | module and target bonus, tests |
| Saves and migration | three new fields | serialization; no migration |
| Replays, commands, determinism | games differ | re-record the replay fixture; `determinism` red by design |
| Backend / multiplayer | none known | the engine is compiled by the backend check |
| UI and rendering | banner, dialog, city panel, messages, codex | translations |
| Balance | wars can end much sooner | owner plays; numbers in one place |
| Performance | negligible | - |
| Documentation and tests | codex article, unit and widget tests | adjust `city_area_test.dart` |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Taking one capital makes a player much stronger very fast. | likely | medium | soldiers do not change sides (D-03) |
| K-02 | The price blocks every escape late in the game. | possible | medium | ladder measured against stores (section 21.2); numbers in one place |
| K-03 | Computer armies stall in front of towers and rarely take or retake capitals (observed 2026-12-24). | likely | medium | named as a limit; a separate fix of the waiting rule of the computer players |
| K-04 | The player does not notice the countdown. | possible | high | standing banner and messages (6.4) |
| K-05 | Most claims end in a purchase, above all in eras I to III, where most computer countries can pay (21.2), so few realms pass on. | likely | medium | count how claims end in computer games and report it (21.3: most realms do pass on); the ladder is one list of numbers |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | The storage limit of PR 627 (proposal) would put a limit of 1,500 on a store in era III without warehouses, below the price of 15,000. What when it is built? | cap the price by the limit; count warehouses; new ladder | check the ladder together with the limit; keep it until then | before the storage limit is built | Open |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | this concept | reviewed by a second model, merged | - | - |
| 2 | engine, computer players, app and codex in one pull request | checks green (except `determinism`, `apk`, `ipa`), review passed | missions | 1 |

**Approval gate.** `Go: 2026-12-24, the owner: concept, reviews, implementation and merge, without further questions.`

**Slicing into pull requests**

1. Concept (documents only).
2. The rule, complete: a merge to `main` publishes the web version, so no half-built state is merged.

Feature flags and compatibility: none (D-11). Rollback: revert the pull request.

## 17. Test and validation plan

- Unit tests: first capital, capture and claim, escape both ways, ally, change of holder, expiry and transfer, early
  elimination, price per era and doubling, homeless limit, missions unchanged, save round trip.
- Determinism and replay checks: the replay fixture is recorded anew.
- Balance and AI tournaments: computer games must run without errors; how often claims start and how they end is
  reported.
- Scenario test: in every Europe scenario each country's capital is its real one.
- UI checks: widget tests and screenshots of the banner, the dialog and the codex article.
- Acceptance: whoever takes an opponent's capital and keeps it for 15 rounds gets that realm, and both sides are told at each step.

## 18. Review log

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-24 | AI design review (large model), round 1 | rule, code claims, architecture | MUST: same-round expiry by player order; era price dodged without libraries; alliance with the holder; core buildings on an ally's return; "nothing left" against the 15 rounds. SHOULD: first city by capture, pacts, transfer side effects, emptying the realm, one city in two claims, what counts as lost, missions' old price, expected effect, caches | All accepted (D-17 to D-25, 6.2, 6.5, 11, K-05). Not verified: none left open |
| 2026-12-24 | AI design review (large model), round 2 | changed parts | MUST: the old capital could still reach an ally by a realm passing on. Notes: running trades of a loser, the test for a living ally, the era in scenario starts, a player whose only city is a claimed capital | Accepted (rules 1, 5, 7, 8, D-26); with these the reviewer passed the concept |
| 2026-12-24 | AI proofreading (small model) | whole document | 19 points: wording, the elimination row, homeless loser vs. rule 7, price resources and multiplier, mission term, measurement figures, rule 8 not yet decided | Accepted (2.1, 6, 9, 10, 17, 21); the `determinism` exception stays, it is the owner's decision (D-14) |
| 2026-12-24 | AI code review (large model) of the implementation | rules 1 to 9 against the code, ways around them | A computer player could fail to move its capital although it could pay; an offer made before a capture gave resources away after it; an ally without a capital that won one back could never get one; the holder was not told that the countdown was over. Minor: a claimed capital could grow into the holder's, the folded panel, "Eliminated" in the statistics, allies counted as threats | All fixed, with tests |
| 2026-12-24 | AI final review (large model) of both pull requests, with 46 computer games | the merged rule against the owner's intent, autopilots, parallel features, tests | No rule bug, no way around and no stuck state (105 capitals taken, 65 realms passed on, 32 new capitals, 8 retaken). Gaps: autopilots spent the price; "kept your capital" also for a player wiped out at once; a price held with no city to name; tests that did not prove their names; a hidden rival's row turned red; the neural input of the homeless count; a holder out of reach as the only goal | Fixed in a follow-up pull request (D-27 to D-29) |

## 19. History

| Date | Change |
|---|---|
| 2026-12-24 | Document created from the discussion with the owner. |
| 2026-12-24 | Implemented; capture preview added to 6.4; measurements in 21.3. |
| 2026-12-24 | After the final review: D-27 to D-29, the end screen names a kept capital only when the countdown ran out. |
| 2026-12-24 | Giving up (6.10). |

## 20. References

- Code: `rules/city_area.dart`, `rules/build_rules.dart`, `rules/city_fall.dart`, `models/game/game_state.dart`,
  `services/game/turn_service.dart`.
- Related docs: [scenario engine](../scenario_engine/ConceptScenarioEngine.md), [campaign](../campaign/ConceptCampaign.md).
- External: capital capture as a win condition in Advance Wars.

## 21. Appendix

### 21.1 What was measured

The probes were throwaway scripts on a copy of the engine and are not in the repository; the figures were not verified
again after `main` moved on from 9b15bf9.

- Late game (section 2.1): Europe 2020 games with 36 hard computer countries over 200 rounds.
- Stores (21.2): separate runs, Europe up to round 175 and 2-player games up to round 500.

### 21.2 Stores of computer players per era

Measured on 2026-12-24 (`main` at 9b15bf9) with hard computer players: two Europe 2020 games up to round 175 and eight
2-player games up to round 500. No human played them; a human may hoard less.

Share of measured (player, round) samples that could pay the price of section 6.3 from their stores of the moment:

| Era | Price of each | Europe 2020 | 2-player games |
|---|---|---|---|
| I | 500 | 97 % | 21 % (first 25 rounds) |
| II | 4,000 | 84 % | 11 % (rounds 50 to 75) |
| III | 15,000 | 92 % | 73 % |
| IV | 30,000 | 41 % | 62 % |
| V | 60,000 | not reached | 40 % |
| VI | 400,000 | not reached | 11 % |

These stores were taken before any capture. The capture of a capital loots its share of them (half of every store for a
player with two cities), so small realms can pay less often than the table says.

### 21.3 Measured after implementation

Computer games, three players on the highest rule level, seeds 1 to 10, at most 250 rounds (2026-12-24):

| | Without the rule | With the rule |
|---|---|---|
| Games decided | 6 of 10 | 7 of 10 |
| Capitals taken | - | 17 |
| Realms passed on | - | 12 |
| Capitals retaken | - | 2 |
| Ended by naming another city | - | 3 |

The review of the implementation ran two Europe 2020 games with hard computer players (to rounds 81 and 160): 5
capitals taken, 3 ended by naming another city one round later, 1 realm passed on, 1 countdown open at the end. In the
big scenario, where countries are richer, the price of era I ends most countdowns (the risk K-05).

The samples are small and have no human player: they show that the rule is reached and that all three ends happen, not
how it plays against a person.
