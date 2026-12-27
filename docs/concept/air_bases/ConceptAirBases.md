# Air force with home bases

> **APPROVED**: the owner gave the Go on 2026-12-27. Stages 1 to 4 are built and reached `main` together; stage 5 (the
> balance runs) is done and changed no number.

| | |
|---|---|
| **Status** | Accepted |
| **Created** | 2026-12-26 |
| **Last updated** | 2026-12-27 |
| **Implementation** | stages 1 to 4 built (#866 to #879); stage 5 (balance runs) done, no number changed |
| **Scope** | Free game, campaign, computer players, rules engine, UI |
| **Related** | [`docs/air-plan.md`](../../air-plan.md) (the air war as built today), [`docs/design/UX_GUIDE.md`](../../design/UX_GUIDE.md) |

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

Everything that flies, every plane, helicopter and drone and the airship, gets a **home base**: an airfield or a
carrier. It stands on that base and flies **one sortie per round** from it: it attacks, scouts, patrols, moves to another
base, drops paratroopers or airlifts troops, and is back on its base at once; only a patrol stays out until the owner's
next turn. Movement points and fuel disappear for aircraft; each type has a **radius** instead, and the radius is
generous. All of them may be based on carriers as on airfields, there are no naval variants. Because aircraft no longer hang in the air, air defence fires **on
approach**, and fighters intercept only while **patrolling**. An airfield is taken like a tower, and its parked aircraft have to be shot up first. It holds 8 aircraft, one more
per level.
The player sees the radius, the targets and the expected losses before the order, sees the aircraft while they fly,
and sees in the defence view how far own and known enemy air defence reaches. The cost is large: the air rules, the computer players' air force and 19 campaign missions have to change. The
owner has answered the main design questions, confirmed the proposals
([9.2](#92-proposals-confirmed-by-the-owner)) and given the Go to build ([section 16](#16-implementation-plan)).

### 1.2 In plain words

Today an aircraft is a unit like any other that walks over the map and crashes a little if it ends the round too far
from an airfield. Players do not see how far it can go. In the new model an aircraft is something you **send** from a
base: tap the base, pick the aircraft, see the circle it can reach, tap a target, confirm. This is how Conflict of
Nations treats air bases, without its timers.

![Airfield selected: the radius around it and the aircraft based there](images/01-airfield-selected.png)

## 2. Background and motivation

### 2.1 Current state

Checked on 2026-12-26 on `main` at commit `69d8a0f`. "Read" means read in the code, not measured in play.

| Piece | Where | What it does today |
|---|---|---|
| Fuel | [`air_rules.dart`](../../../packages/game_core/lib/src/rules/air_rules.dart) `fuelSlack` (l. 68), `endOfRound` (l. 93) | At the end of the round an aircraft must be within its fuel distance (Manhattan) of an own airfield (plus half the airfield level) or of a free carrier seat, else it loses 50 % of its maximum health (read) |
| Movement | [`movement_rules.dart`](../../../packages/game_core/lib/src/rules/movement_rules.dart) `routeCost` (l. 46) | A step over own land costs half as much as one elsewhere, so an aircraft moves twice its action value over own land and its action value elsewhere (read) |
| Repair | `air_rules.dart` `endOfRound`, `healing_rules.dart` `heal` | An aircraft on an own airfield tile is healed completely; like every unit it also gets the general healing on own land (read). A carrier does not heal |
| Carrier | `unit_spec.dart` `hangar` (l. 103), `air_rules.dart` `carrierSeats` (l. 166) | 5 seats, more with navy mastery; seats are given out automatically (read) |
| Who can hit aircraft | [`combat_system.dart`](../../../packages/game_core/lib/src/models/combat/combat_system.dart) `canHit` (l. 254) | Only units with `hitsAir` hit aircraft; towers of the flak type fire at the end of the turn (read) |
| Capturing an airfield | [`combat_rules.dart`](../../../packages/game_core/lib/src/rules/combat_rules.dart) `fallsByDamageType` (l. 414), `movement_rules.dart` (l. 227) | Like a civilian building: a ground unit that walks onto it takes it over with its level and health, also when aircraft are parked there; a melee unit can also take it with an attack. Units with building damage and towers can destroy it. Towers, fortresses, flak towers and cities are different: below 25 % health first, then a melee unit takes them at half the level (checked with a throw-away test on `main` at `dd2a2af`) |
| Air defence units | `unit_spec.dart` (mobile flak l. 236, flak cruiser l. 210, SAM launcher l. 336) | They shoot only in their owner's turn (read) |
| Aircraft | `unit_spec.dart` | 19 types that are not expendable; today's values in [21.1](#211-todays-aircraft) (read from the engine) |

### 2.2 Problem

- The range is invisible. Fuel is a number in the unit card; the player cannot see which tiles are safe.
- Reach differs from range: aircraft move with actions (twice as far over own land) but are limited by fuel at the
  end of the round. Both numbers mean something different.
- Carriers give out seats automatically; a warning tells the player that one move takes another aircraft's seat.
- Aircraft stay in the air wherever they were left, among troops and buildings.

### 2.3 Why now

The repository owner asked for a better handling of airfields and carriers, like in Conflict of Nations, and decided
to go to the full home-base model at once (see [D-01](#9-design-decisions)). No code is changed before this concept
is approved.

## 3. Goals, non-goals, constraints and principles

**Goals**

- Reach, targets and risk are visible before an order is given.
- An aircraft's place is always clear: it is on its base.
- Airfields and carriers are places that matter and can be attacked.
- Air defence keeps a real effect under the new flow.

**Non-goals** (explicitly out of scope, so nobody has to ask)

- Separate naval aircraft types.
- Travel times, timers or real time.
- Changes to missiles: they start from silos and are not aircraft with a base.
- A new figure style or new 3D models.

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Executed orders cannot be undone | Owner decision, `docs/design/UX_GUIDE.md` section 2 |
| C-02 | Whatever joins later comes from the map edge or over water and is announced two rounds before | Owner decision, `docs/design/UX_GUIDE.md` section 2 (see [Q-03](#15-open-questions)) |
| C-03 | No screen change before the UX reviewer agreed, and no code before that | `CLAUDE.md` |
| C-04 | New player texts go into `translations.json` | `CLAUDE.md` |
| C-05 | The rules stay deterministic (replays, AI comparison) | determinism check in CI |

**Guiding principles**

1. An aircraft belongs to a base and is back on it after its order; only a patrol stays out until the next turn.
2. One order per aircraft and round; what happens is shown before it happens.
3. The preview never tells the player something he has not seen.
4. A tap that does nothing says why.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | Every aircraft has a home base: an airfield or a carrier | MUST | D-01, D-05 |
| R-02 | An aircraft gets at most one order per round; after it, it is on its base, only a patrol stays out until the owner's next turn | MUST | D-01 |
| R-03 | Every aircraft type, helicopters and drones included, may be based on a carrier as on an airfield | MUST | D-02, D-05 |
| R-04 | Each order checks the radius from the base and closed land, and names the reason when refused | MUST | D-15, D-19 |
| R-05 | Air defence fires against aircraft along the whole flight, before they strike | MUST | D-16, D-23, D-38, D-39 |
| R-06 | A lost base never leaves an aircraft in an undefined state | MUST | D-18 |
| R-07 | Range, targets and known defence are shown before confirming | MUST | UX review |
| R-08 | Air fights, interceptions and losses appear in the round report with a jump to the place | MUST | UX review |
| R-09 | The player chooses how many aircraft of a squad fly (default: all) | SHOULD | UX review |
| R-10 | A one-time hint explains that aircraft stand on their base | SHOULD | UX review |
| R-11 | An aircraft is visible on the map while it flies | MUST | D-20 |
| R-12 | Fighters intercept only while on patrol | MUST | D-17 |
| R-13 | From level 8 an airfield has its own air defence | MUST | D-21 |
| R-14 | Fighters of the same base can be added to an attack as escorts | MUST | D-22 |
| R-15 | An airfield is taken like a tower, and its parked aircraft are destroyed by their health, with a strong damage bonus | MUST | D-25, D-26 |
| R-16 | An airfield holds 8 aircraft at level 1 and one more per level | MUST | D-29 |
| R-17 | An airfield with aircraft on it cannot be demolished, and the game says why | MUST | D-27 |
| R-18 | The computer players build air defence to match the enemy aircraft they see | MUST | D-36 |
| R-19 | The defence view shows how far all own and the known enemy air defence shoots and radar sees (which enemies: [Q-15](#15-open-questions)), a selected one shows its own reach, and no reach can be taken for a land | MUST | D-40, D-43, D-44 |
| R-20 | The radius grows with the air mastery, not with the level of the airfield | MUST | D-41 |

Non-functional requirements:

| ID | Requirement | Priority |
|---|---|---|
| N-01 | Same input, same result: fixed order of emplacements, interceptors and hit targets | MUST |
| N-03 | Phone screens in portrait and landscape, 360×640 to 844×390, font scale up to 2.0 | MUST |
| N-04 | Targets of 48 dp, text of at least 12 sp, no information by color alone | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Aircraft | Everything that flies and is not a missile: every plane, every helicopter (attack, ASW, transport), every drone (recon, combat, swarm) and the airship, the 19 types of [21.1](#211-todays-aircraft) |
| Base | An airfield or a carrier where aircraft stand |
| Sortie (order) | The one thing an aircraft does in a round |
| Radius | How far from its base an aircraft can act, in tiles along the flight path (around closed land) |
| Squad | Aircraft of the same type on one base that fly together |
| Emplacement | Whatever on the ground or at sea can hit aircraft: a unit, a flak tower or an airfield with its own flak |
| Interceptor | A fighter on patrol that hits incoming aircraft |
| Airfield flak | The air defence built into an airfield from level 8 |
| Escort | A fighter flying with the attackers |
| Emergency flight | The forced flight of a patrolling aircraft to another base when its own one is lost |

## 6. The concept

### 6.1 Overview

The player opens a base, picks aircraft, gives an order, sees the preview and confirms. The engine resolves the
flight at once: air defence and interceptors hit on the way, the survivors act, everybody is on the base again. Only
patrols stay out until the owner's next turn. There is no fuel to watch.

### 6.2 Rules

**Orders** (one per aircraft and round)

| Order | Who | What happens |
|---|---|---|
| Attack | Armed aircraft | Tap a target, "Angreifen" (attack) in the combat preview: the hits land at once, the flight returns in the same turn |
| Scout | Scout plane, recon drone, AWACS, airship, helicopters, combat drone | Reveals the area around the target until the owner's next turn (today's vision value: scout plane 8, AWACS 14) |
| Patrol | Fighters, AWACS, maritime patrol bomber, ASW helicopter | Until the owner's next turn. Fighters intercept in an area of radius 3 (proposal); only a patrolling fighter intercepts. AWACS finds stealth aircraft and ASW aircraft find submarines with their own detection reach (AWACS: 9 against stealth bombers), measured from the centre of the patrol, not from the base (proposal) |
| Relocate | Every aircraft | Another own airfield or carrier up to twice the radius (proposal); it becomes the new home |
| Jump | Transport plane | Paratroopers land on visible free tiles within the radius and act in the next round |
| Airlift | Transport helicopter | Picks up at most 2 units within the radius and sets them down within the radius, onto a visible free tile as in a jump |

- An aircraft has "ready" or "flown" instead of action points.
- Aircraft of one type on one base can fly as a squad. The player picks the number; those left at home stay parked and are repaired.
- New aircraft are trained at an airfield as today and stand there. They reach a carrier by relocating.

**Base**

- An aircraft stands on its base tile. The map shows no figure for a parked aircraft but a badge with the count on the
  base.
- While an aircraft flies, its figure **is** shown: the flight from the base to the target and back is animated, for own
  flights and for enemy flights the player can see, and a patrolling aircraft stays visible over its patrol area
  (the last part is the author's reading of D-20). Undetected stealth aircraft are not shown.
- An airfield has 8 seats at level 1 and one more per level, 17 at level 10 (D-29). Training, relocating to it and an
  emergency flight need a free seat, and a full airfield says so. Only an announced arrival of a
  mission may put more on it; nothing new joins until it is below the limit (proposal).
- A parked aircraft on a **carrier** can only be hit by units and towers that can hit aircraft; others hit the carrier.
  A parked aircraft on an **airfield** is a ground target (see below).
- A parked aircraft sees only as far as its base; seeing farther needs an order.
- A patrolling aircraft is not parked: it keeps its base and its seat and moves with its carrier, but for sight,
  detection, interception and being shot at it is at its patrol centre, and it cannot be hit at its base. Units that can
  hit aircraft can attack it there in their own turn (proposal).
- Patrols and reveals end when their owner's next turn begins, not at the round end. Computer players move after the
  human, so the engine needs a step at the start of each player's turn, which it does not have today.

**Airfield**

- It is attacked and captured **like a tower or flak tower** (D-25): enemy units cannot walk onto it, own units may
  stand on it; below 25 % of its
  health a melee unit takes it over at half its level, with half the health; everything else destroys it at 0. An
  airfield captured in combat therefore has at most level 5 and no airfield flak. One handed over with a fallen city or
  capital keeps its level, as today.
- **Parked aircraft do not vanish with it: they have to be destroyed by their health** (D-26). Every unit that can attack
  the airfield can hit them, also one that cannot hit flying aircraft, and does strongly more damage to them: a parked
  aircraft cannot act and is easy prey. The bonus is a counter like the others (D-46, 6.3), and the combat preview shows
  it. It belongs to the parked target: what an aircraft does to anything else does not change because of it, so a bomber
  that bombs a legionary does the damage it does anyway.
- Order of the hits (proposal): troops standing on the airfield, then the parked aircraft, then the airfield; towers,
  fortresses and missiles follow it too. Damage beyond what a parked aircraft has left goes on as the unused share of the
  attack, as a tower's shot does on a stack, so the counter does not carry over to the airfield. The nuclear blast works
  as today.
- The defence bonus a tower gives its garrison is not part of this (the author's reading of D-25).
- Upgrading gives it more health, as today: 20 % per level (100 at level 1, 120 at level 2, 360 at level 8, 518 at
  level 10).
- From level 8 it has its own air defence, the airfield flak (6.3).
- Where it may be built stays as today (D-33): by an architect outside city tiles, on own or unclaimed land, as many
  as wanted.

**Carrier**

- **Every aircraft may be based on it, as on an airfield** (D-02, D-05): the attack, ASW and transport helicopter, the
  recon drone, combat drone and drone swarm, and every plane and the airship, the heavy bomber, AWACS and transport
  plane included.
- 5 seats, more with navy mastery, as today. A full carrier is greyed out when relocating.
- Aircraft move with the carrier. Moving the carrier first and flying then extends the reach, and that is intended.
- The radius is the aircraft's own value plus the air mastery bonus, the same as from an airfield (D-41).
- A carrier trains nothing and takes no land units. Paratroopers already aboard a transport plane can jump from it;
  boarding is only possible at an airfield.
- A parked aircraft is not cargo: it stays attackable, and a parked transport plane keeps its passengers. A unit that
  can hit aircraft hits them before the carrier, as today.
- Two own carriers may not end on the same tile, or the base of an aircraft would be unclear (proposal). Parked aircraft
  are never expelled from closed land by themselves; they move with their carrier.
- The automatic seat assignment and the warning that a move takes another aircraft's seat go away.

**Air defence** (the order of one flight)

All of this is resolved at once, inside the order and so inside the acting player's turn: an aircraft that is shot
down on the way does not strike. This is new: today towers and flak towers fire only when the round ends. The shots
an emplacement has used come back when the round ends. **Only players at war with the aircraft's owner fire**, as today;
the exception is a detected stealth aircraft over closed land (P-16).

1. The whole flight counts, not only the target (D-38). Every emplacement whose reach the flight path crosses and
   that has shots left this round fires at the flight, in the order in which the path enters their reach: one aircraft
   per shot, a different one for each shot as far as there are. It uses all the shots it has left, so nothing more
   happens on the way back. Flak towers get more range and more shots with their level (6.3). The airfield flak counts as
   a flak tower of level 1 to 3: one shot and the base range, only its attack grows. Mobile flak, SAM launchers and flak
   cruisers are units without levels and have one shot per round, shared by this, the fire at the round end and their own
   attack on aircraft (proposal).
2. Every patrol whose area the path crosses, the target included (for patrols this is the author's reading of D-38):
   each patrolling fighter hits one aircraft, once per round. A fighter that is parked does not defend.
3. Escorts are hit first. Each surviving escort then hits one intercepting fighter once, with its normal attack
   (proposal). When attacking, fighters of the same base can be added to the flight; this is their order for the round.
4. Those that survive carry out the order, and all survivors are back on their base. A squad strikes one after another;
   when the target is gone, the rest hit the next target on that tile, else nothing, and count as flown (proposal).

- Hit order is fixed: escorts first, then the attacker with the most health.
- The path is the one the radius counts (the shortest one around closed land, with a fixed tie-break); the player does
  not pick it (proposal). The preview shows all air defence on it that the player knows of.
- **A stealth aircraft is shot at only where the defender's side sees it and the air defence reaches it** (D-39): radar
  and air defence have to overlap. Detection works as today. A stealth bomber or fighter is found by a flak tower or
  an airfield from 3 tiles with the radar technology (which flak towers and mobile radar need anyway) and from 6 with
  AESA radar; by a mobile radar from 5 and 8 (D-42); by an AWACS, which needs AESA radar, from 9; SAM launchers, mobile
  flak and flak cruisers find nothing themselves and need one of these. A stealth drone is found from farther (5 tiles
  by a flak tower with radar, 8 with AESA radar).
- The same happens to attack, scouting, jump and airlift flights. Relocating between own bases is not shot at.
- A patrol is shot at on its way out like every other flight (D-38).
- Airlift (proposal): pick-up and drop must each be within the radius of the base; the drop needs a free tile that the
  player sees, like the jump, else the order is refused; air defence fires along base, pick-up,
  drop; the passengers are lost only if the helicopter is shot down after the pick-up; both units stand on one tile.
- Jump (proposal): all paratroopers aboard jump; the order is refused when there are not enough visible free tiles;
  boarding does not use the plane's order.
- A stealth strike exposes the attacker for two rounds, as today; it shows then, in flight and on its base badge.
- Emplacements with shots left shoot at parked and patrolling aircraft in reach at the end of the round, as towers do
  today; for units that fire by themselves this is new.
- **Round end**, in this order (proposal): the shots left fire; aircraft that did not fly are repaired; shots and orders
  come back.
- A transport that is shot down takes what it carries with it, as today.

**Repair**

- Only an aircraft that did not fly this round is repaired: 35 % at an airfield, 15 % on a carrier. A patrol is a
  flight, so a fighter has to choose between guarding and healing.
- This is its only repair: aircraft are left out of the general healing of units, and whether one flew is read before
  the orders are reset for the next round.

**Loss of a base**

- One central rule, for every way to lose a base (destroyed by bombs or tower fire, captured, fallen city, handed over
  or retaken capital, carrier sunk):
  - A **parked** aircraft on an airfield has to be destroyed in combat before the airfield can be hit (D-26). Where a base
    is lost without such a fight (fallen city, hand-over, carrier sunk), parked aircraft are lost with it, as is what a
    parked transport plane carries. An aircraft that is back from an attack or a scouting flight counts as parked (the
    author's reading of D-18).
  - A **patrolling** aircraft flies an emergency flight to the nearest own base with a free seat, at most twice its
    radius, and loses half its maximum health; otherwise it is lost. Aircraft are handled in the order of their unit ID.
    The distance is measured from the patrol centre along the flight path (proposal).
- An own airfield with aircraft on it cannot be demolished: they have to be relocated first. The game shows a clear
  warning with that reason (D-27).

**Closed land**

- Peaceful land that is closed to the player cannot be overflown, as today; the radius counts the way around it.
- Exception: aircraft with stealth (stealth fighter, stealth bomber, recon drone, combat drone) may fly over all of
  it, also over that owner's buildings (D-37). Undetected, nothing happens. When the owner's side detects one on the
  way, its air defence there fires at it, and an incident is recorded as for a covert move today (that it fires also
  without war is the author's reading of D-37).

### 6.3 Numbers and tuning values

| Value | Today | With this concept |
|---|---|---|
| Radius | the fuel value of the type | generous (D-15). Start value per type: today's fuel value or twice today's actions, whichever is larger (proposal), see [21.1](#211-todays-aircraft): for example fighter 14, bomber 12, jet fighter 18, stealth bomber 18 |
| Radius bonus | `level ~/ 2` of the airfield added to the fuel range | none from the airfield level; +1 per 2 levels of air mastery, at most +5, for every aircraft, from airfields and carriers (D-41); the owner's mastery level counts, also for types that belong to no mastery line |
| Patrol radius | none | 3 (proposal) |
| Relocation range | movement | twice the radius (proposal) |
| Emergency flight (patrolling aircraft only) | none | up to twice the radius, half health |
| Repair | airfield: full; carrier: none | only if not flown: airfield 35 %, carrier 15 % |
| Flak tower shots per round | 1 | 1 at levels 1 to 7, 2 from level 8, 3 from level 15, as a tower's (D-16) |
| Flak tower range | 6, plus research | 6, plus research, +1 from level 8, +1 from level 15 (proposal) |
| Flak tower attack | 18 × (1 + 0.3 × (level − 1)) | unchanged |
| Mobile radar detection, base value | 5 (3 tiles against stealth fighters and bombers with radar, 6 with AESA radar) | 7: 5 tiles, 8 with AESA radar (D-42) |
| Airfield seats | no limit | 8 at level 1, +1 per level (D-29) |
| Airfield flak | none | from airfield level 8; at levels 8, 9 and 10 like a flak tower of level 1, 2 and 3 (proposal) |
| Carrier seats | 5 + navy mastery | unchanged |
| Parked aircraft | hit by towers at the end of the turn | at the end of the round by emplacements with shots left (6.2); on an airfield also by every attacker (next row) |
| Damage to a parked aircraft on an airfield | only units that can hit aircraft, normal damage | every attacker, with a counter against parked aircraft (D-46): factor 2.5, the highest the counter table allows (`CounterTable.maxMatchup`), and the aircraft's own defence does not count. Both belong to the parked target; what an aircraft does to other targets is unchanged |
| Capture of an airfield | walk onto it, level and health kept | as a flak tower: below 25 % health, a melee unit, half the level (D-25) |

These are start values. A few balance runs after the merge (stage 5, D-34) checked D-35 and changed none of them
(result in [section 16](#16-implementation-plan)). A normal tower's range does
not grow with its level today (5, plus research); the range steps of the flak are new.

### 6.4 User interface and interaction

- **Map.** Parked aircraft have no figure; their base carries a badge with the number of aircraft. A filled dot means at least one is ready, an empty ring
  means none is. Figures appear only in flight (6.2). The badges do not overlap city names or unit counters; enemy badges are shown only where the player
  sees. The form `3/8` is used only when relocating and in the airfield or carrier card, the map always shows the plain count.
- **Reach of air defence and radar** (D-40). The defence view (the "Abwehr" button; today towers, fortresses and flak
  towers only) shows for everything of one's own:
  - **what hits ground troops**: towers and fortresses as today;
  - **what hits aircraft**: flak towers, and new the airfield flak, mobile flak, SAM launchers and flak cruisers;
  - **how far radar sees**: flak towers, airfields (also without flak), mobile radar and a patrolling AWACS, as far as
    they find a stealth bomber or fighter (proposal). Where this overlaps the reach against aircraft, a stealth aircraft
    can be hit.
  Selecting one of them shows its own reaches, as a tower does today. The message of the view counts all of them, not
  only towers. Reuse `flutter_app/lib/ui3d/render/defense_view.dart`; it draws rings for buildings today and has to take
  units too. The codex says the radar reach against stealth, not only the base value, from which the stealth of the
  target is subtracted (proposal). Known enemy air defence shows in the preview of a flight.
- **The enemy's reaches** (D-44; as agreed with conditions by the UX review). The same view also shows how far the
  enemy's air defence and towers shoot and his radar sees, as far as the player knows them: buildings he has seen and
  units in sight, never an undetected stealth unit, so that the view gives nothing away. Proposals: of players one is at
  war with, as today's danger tiles ([Q-15](#15-open-questions)); a tap on a known enemy one shows its reach.
  - **Look:** the same patterns in amber, the colour of enemy fire, the hatching the other way, so that both show where
    they overlap. Not by colour alone, as a land can be amber too (R-19): the enemy's areas have a dark double rim, the
    ground area a fine dot grid, and its radar dots are diamonds.
  - **With an own unit chosen** the enemy's areas keep only their edges, so that the striped danger tiles of today, the
    same amber, stay clear on top.
  - **Legend:** a column for one's own and one for the enemy, the enemy's only when something of his is on the map. With
    fog of war it adds "Nur Bekanntes, mehr ist möglich", so that no amber area is not read as "safe".
  - **Folding the legend** (UX review): a tap folds it into a button "Legende" (at least 48 dp) at the same place, a tap
    on that opens it. It is open the first time, afterwards as the player left it. At font scale 2.0 on 800×330 nothing
    is cut off; if need be it scrolls, with a visible mark.
  Drawn in [images 13 to 16](#7-visuals-mockups-and-screenshots), the folded legend is not drawn.
- **Look of the reaches** (D-43; the look itself as agreed with conditions by the UX review; today's towers get it with
  the implementation of this concept, not before, D-45). A reach must never be taken
  for a land, so today's tower reach (the owner's colour, like a border) changes too:
  - against ground troops: a calm ice-blue tint with a thin light edge;
  - against aircraft: diagonal hatching in the same ice blue; where both overlap, both show;
  - radar: a dotted magenta line with a dark rim, unlike the dashed lines of a mission goal, a patrol or a flight radius;
  - one's own colours belong to no player and are neither gold nor amber (proposal: `#9EF2FF` and `#FF7AE0`);
  - a legend names only the looks that are on the map, at least 12 sp: bottom left above the bar in portrait, bottom
    right in landscape. With a card open there is no legend; the lines of the card carry the same small patterns.
  The line of a patrol gets a dark rim like the radar dots, or it pales over the hatching.
  Both map styles need it (`ui3d/render/scene_painter.dart` and `ui_scene/overlays/defense_plan.dart`). Images 9 to 12
  draw the classic style only. Realistic screenshots can be made in the cloud
  (`docs/pr-screenshots/map/city_names_realistic.png`), by a way the repository has no script for.
- **Flight radius, patrol area and targets** are dashed lines, never drawn like country borders; targets carry a crosshair.
  Running patrols stay visible.
- **One flow for both bases:** base, type, squad size and order (images 1 and 2). Image 6 draws the orders in the
  hangar card of a carrier; a carrier also has "Bewegen".
- **Selecting.** A tap on the badge opens the hangar (48 dp hit area). If other things are on the tile, the tile
  selection has an entry "Flieger (6)". The army overview and the button for waiting units find aircraft with their
  base.
- **Portrait:** the sheet stays below 45 % of the height. **Landscape:** one row; the aircraft chips scroll
  sideways with a scroll mark, are never shrunk, are at least 48 dp, their text at least 12 sp; the actions are always
  visible.
- **Escorts.** The attack also offers the fighters of the same base as escorts, with their number.
- **Preview.** Scouting, patrol, jump and airlift show the known defence before confirming, like an attack.
  The existing combat preview is extended with the defence, and it **replaces** the aircraft bar: there is
  never more than one sheet with one ✕. It names what is known and ends with "Unbekannte Abwehr ist möglich" when the
  player cannot be sure. It says "Flieger verloren: 0", not "Verluste: keine". In landscape the card is fully visible
  or shows a scroll mark. Targets can only be what the player sees, or a building already known.
- **Confirming.** Every order has a confirm button, active only after a choice. Only ✕ closes. There is no undo (C-01).
- **Round report.** A parked enemy aircraft has no figure and a flight passes in a moment, so the existing report lists
  air fights with a jump to the place. Own losses from own attacks do not appear under "Angriff auf dich" (attack on you). In landscape no
  line is cut without a scroll mark.
- **First aircraft**, shown once: "Flieger stehen auf ihrer Basis. Tippe auf die Zahl mit dem Flugzeug."
- **Refusals** say why.

New and changed texts (German as proposed; English as a first draft, to be reviewed):

| Where | German | English (proposal) |
|---|---|---|
| One-time hint | Flieger stehen auf ihrer Basis. Tippe auf die Zahl mit dem Flugzeug. | Aircraft stand on their base. Tap the number with the plane. |
| Refusal | Außer Reichweite / Träger ist voll / Flugplatz ist voll / Schon geflogen / Friedliches Land: kein Überflug | Out of range / Carrier is full / Airfield is full / Already flown / Peaceful land: no overflight |
| Preview | Unbekannte Abwehr ist möglich / Flieger verloren: 0 | Unknown defence is possible / Aircraft lost: 0 |
| Report | Luftangriff: Panzer −38 LP / Patrouille: Bomber abgefangen (−24 LP) | Air strike: Tank −38 HP / Patrol: bomber intercepted (−24 HP) |
| Orders | Tippe ein Feld an. / Tippe ein freies Feld an (bis {n} Felder). | Tap a tile. / Tap a free tile (up to {n} tiles). |
| Demolish warning | Hier stehen noch Flieger. Verlege sie erst. | There are still aircraft here. Relocate them first. |
| Order buttons | Angriff / Aufklärung / Patrouille / Verlegen / Absprung / Luftbrücke | Attack / Scout / Patrol / Relocate / Jump / Airlift |
| Confirm buttons | Angreifen / Aufklären / Patrouillieren / Verlegen / Abspringen / Ausfliegen | Attack / Scout / Start patrol / Relocate / Jump / Fly |
| Legend of the defence view | Trifft Bodentruppen / Trifft Flugzeuge / Findet Tarnkappe; Spalten „Du“ und „Gegner“ | Hits ground troops / Hits aircraft / Finds stealth; columns "You" and "Enemy" |
| Legend with fog of war | Nur Bekanntes, mehr ist möglich. | Known only, there may be more. |
| Folded legend | Legende | Legend |
| Card of a tower or air defence | Reichweite gegen Flugzeuge: {n} Felder. / Reichweite gegen Bodentruppen: {n} Felder. / Findet Tarnkappe: {n} Felder. | Range against aircraft: {n} tiles. / Range against ground troops: {n} tiles. / Finds stealth: {n} tiles. |

The report texts avoid declension, and a number and "LP" never break apart.

Texts that replace the fuel texts:

| Where | German | English (proposal) |
|---|---|---|
| Airfield, description | Heimat deiner Flieger. Hier werden sie gebaut und repariert, und von hier starten sie. Höhere Stufen bringen mehr Plätze und Leben, ab Stufe 8 eigene Flak. | Home of your aircraft. They are built and repaired here and start from here. Higher levels add seats and health, from level 8 its own flak. |
| Research "Flight" | Schaltet den Flugplatz und den Aufklärer frei. Flieger starten vom Flugplatz und kehren nach jedem Auftrag dorthin zurück. | Unlocks the airfield and the scout plane. Aircraft start from the airfield and return to it after each order. |
| Unit value | Radius | Radius |
| Unit ability | Startet von Flugplatz oder Träger, Radius {{value}} Felder | Starts from an airfield or carrier, radius {{value}} tiles |
| Building value | +{{value}} Platz / +{{value}} Plätze | +{{value}} seat / +{{value}} seats |
| Help, subtitle | Schiffe, Transporte, Flieger und ihre Basen | Ships, transports, aircraft and their bases |
| Help, paragraph | Jeder Flieger gehört zu einem Flugplatz oder Träger. Pro Runde erledigt er einen Auftrag im Radius und kehrt zurück. Repariert wird nur, wer in dieser Runde nicht geflogen ist. | Every aircraft belongs to an airfield or a carrier. Each round it carries out one order within its radius and returns. Only aircraft that did not fly this round are repaired. |
| Building levels | Plätze {{from}} → {{to}} · ab Stufe {{level}} eigene Flak | Seats {{from}} → {{to}} · own flak from level {{level}} |
| Air mastery | Radius +{{value}} für deine Flieger | Radius +{{value}} for your aircraft |
| Selection card | Basis: {{base}} · Radius {{range}} / Keine Basis: Baue einen Flugplatz. | Base: {{base}} · Radius {{range}} / No base: build an airfield. |

The keys these replace in `translations.json`: `building:airfield:details`, `tech:flight:description`,
`codexUnits:stat:fuel`, `codexUnits:ability:fuelLimit`, `codexBuildings:stat:fuelRange`, `codexRules:seaair:*`,
`unifiedActionPanel:fuel*`, `buildingLevelText:airfieldNow/fuelNext/fuelNowStep`.

### 6.5 Computer players and AI behaviour

The rule-based air force is rewritten: choose targets by the same preview the player sees, keep fighters on patrol over
what matters and rest them to repair, move parked aircraft off threatened airfields, relocate towards the front, bring
carriers up. Maritime patrol aircraft patrol where an enemy submarine was last seen, because a parked one detects
nothing. They also build air defence to match the enemy aircraft they see (D-36); today they stop at one
flak tower per city, at most three, and make sure of one SAM launcher. The parts that move aircraft today in the covert, fleet and
explore modules change with it. Positioning and flying home disappear.

The attack helicopter no longer finds submarines: detection works from a patrol, and it flies none (the ASW helicopter does). The neural AI only counts airfields and air
force and needs no rule change, but its training data describes the old game.

### 6.6 Special cases and edge cases

| Case | Behaviour |
|---|---|
| Transport plane | Boarding and leaving only on an own airfield. Passengers fly along when relocating. Only paratroopers can jump; they spread over the chosen tile and free neighbouring tiles, shown in the preview |
| Transport helicopter | Needs no airfield to pick up; units set down act in the next round |
| Scout plane, recon drone, AWACS, transport plane, transport helicopter | Do not attack |
| Helicopters and drones | Like every aircraft: based on an airfield or a carrier, one order per round, radius from the base |
| Stealth aircraft | Flak and fighters only fight them when detected |
| Combat drone, drone swarm | Like aircraft; the laser defence works as today |
| Missiles | Unchanged: they start from a silo and have no base |
| Airfield attacked with aircraft on it | They are hit first and have to be destroyed (D-26); patrolling aircraft of that base fly the emergency flight if it falls |
| A stealth aircraft, not detected, parked on an attacked airfield | It takes nothing of the attack; if it is the only aircraft there the airfield is attacked directly, and the aircraft is lost when the airfield falls. Fighting it would tell the attacker that it is there |
| Area attack on a parked aircraft | What is left after the aimed aircraft goes through the others parked there; the area then hits those that still stand, like every other unit around the target |
| Carrier sunk | The same as for an airfield |
| Reinforcements from the map edge | Announced two rounds before as today, they fly in and land on an own base (D-28); without an own base they do not arrive and the report says so (proposal) |
| Nearest base full after a loss | The emergency flight takes the next base with a free seat |
| Auto-explore | Works for aircraft too (D-24): an aircraft with the scout order flies one by itself each round, to the target in its radius that uncovers the most. Proposed: it never flies into known air defence, a damaged one rests until repaired, and when nothing safe and new is left it stops and says so |

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Where is an aircraft? | anywhere on the map | on its base |
| Limit | actions and fuel | one order, radius |
| End of a flight | where it was left | back on the base |
| Running out of range | 50 % health every round | cannot happen |
| Carrier seats | automatic | the player relocates |
| Air defence | end of the turn, or own turn | on approach; flak has more shots at higher levels; fighters only on patrol |
| Repair | airfield full | only if not flown, 35 % / 15 % |
| Airfield attacked | walk onto it and it is yours; planes stay and lose health | taken like a tower; parked aircraft are shot up first |
| Range shown | a number | circle, targets and preview |
| Enemy aircraft | figures | badges on seen bases, figures in seen flights, report entries |

### 6.8 Future scope (named, not forgotten)

- A "next ready aircraft" button, if the button for waiting units is not enough.
- Separate naval variants: only if balance asks for them; not part of this concept.

### 6.9 How to extend it later

A new aircraft is an entry in `UnitSpecs` (radius, attack, `hitsAir`, vision, orders it can give). A new air defence
unit is an entry with `hitsAir` and takes part in the approach fire without further code. A new mission places its
aircraft on a base of their owner. A new order is a new command with its own rule and preview.

## 7. Visuals: mockups and screenshots

All images are **mock-ups**: real game screens from a throw-away copy of the app, with areas, badges and new cards
drawn in. Nothing of it is built into the game. Numbers and texts are examples. Each shows portrait (390×844) on the
left and landscape (844×390) on the right, in German.

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | [`images/01-airfield-selected.png`](images/01-airfield-selected.png) | Airfield tapped: radius, aircraft based there, build and upgrade as usual | mock-up |
| 2 | [`images/02-aircraft-selected.png`](images/02-aircraft-selected.png) | Aircraft chosen: squad size and the orders | mock-up |
| 3 | [`images/03-attack-preview.png`](images/03-attack-preview.png) | Combat preview with the defence, replacing the aircraft bar | mock-up, on the real preview card |
| 4 | [`images/04-patrol.png`](images/04-patrol.png) | Patrol area (dashed, gold) before confirming | mock-up |
| 5 | [`images/05-relocate.png`](images/05-relocate.png) | Relocate: bases with free seats and full ones | mock-up |
| 6 | [`images/06-carrier.png`](images/06-carrier.png) | Carrier hangar with a heavy bomber | mock-up |
| 7 | [`images/07-paradrop.png`](images/07-paradrop.png) | Paratrooper jump: the chosen landing tile | mock-up |
| 8 | [`images/08-round-report.png`](images/08-round-report.png) | Round report with air fights and jumps | mock-up, on the real report |
| 9 | [`images/09-defence-view.png`](images/09-defence-view.png) | Defence view on: reach against aircraft (hatched), radar (dotted), a legend | mock-up |
| 10 | [`images/10-flak-tower.png`](images/10-flak-tower.png) | A flak tower tapped: its two reaches, named in the card with the same patterns | mock-up |
| 11 | [`images/11-reaches-crowded.png`](images/11-reaches-crowded.png) | Everything at once: own and enemy land, ground tower and flak overlapping, radar, a patrol and a mission goal | mock-up |
| 12 | [`images/12-reaches-small.png`](images/12-reaches-small.png) | The same on a small phone (360×640, font 1.3) and a flat landscape (800×330) | mock-up |
| 13 | [`images/13-enemy-reaches.png`](images/13-enemy-reaches.png) | Defence view with the enemy's reaches in amber next to one's own; legend with two columns | mock-up |
| 14 | [`images/14-unit-chosen.png`](images/14-unit-chosen.png) | An own unit chosen: the enemy's areas keep their edges, the danger tiles lie on top | mock-up, danger tiles drawn as today |
| 15 | [`images/15-amber-land.png`](images/15-amber-land.png) | An enemy tower's reach on an amber land | mock-up |
| 16 | [`images/16-enemy-small.png`](images/16-enemy-small.png) | 13 to 15 on a small phone (360×640, font 1.3) and a flat landscape (800×330) | mock-up |

![Aircraft selected: squad size and orders](images/02-aircraft-selected.png)

![Attack preview](images/03-attack-preview.png)

![Patrol](images/04-patrol.png)

![Relocate](images/05-relocate.png)

![Carrier](images/06-carrier.png)

![Paratrooper jump](images/07-paradrop.png)

![Round report](images/08-round-report.png)

![Defence view with air defence and radar](images/09-defence-view.png)

![A selected flak tower](images/10-flak-tower.png)

![All reaches next to lands, a patrol and a mission goal](images/11-reaches-crowded.png)

![Small screens](images/12-reaches-small.png)

In the pictures 9 to 12 the radar technology is researched: flak tower and airfield flak shoot 8 tiles, the ground tower
7, mobile flak 3; against a stealth bomber or fighter, tower and airfield see 3 tiles and the mobile radar 5. The blue
and red areas with a zigzag border in the player's colour are lands, not reaches.

![Own and enemy reaches](images/13-enemy-reaches.png)

![An own unit chosen](images/14-unit-chosen.png)

![An enemy reach on an amber land](images/15-amber-land.png)

![The enemy's reaches on small screens](images/16-enemy-small.png)

The spread of several paratroopers over neighbouring tiles (6.6) is
**not** drawn yet. The airlift of the transport helicopter works like the jump and is not drawn either. Images 1 to 8
do not draw the flight figures (D-20) or the airfield flak (D-21), and the UX reviewer has seen no drawing of these.

## 8. Where the content of this document lives

| Looking for | Section |
|---|---|
| The idea in a few lines | 1 |
| Every rule: orders, bases, airfield, carrier, air defence, repair, loss of a base, closed land | 6.2 |
| All numbers | 6.3, today's aircraft and start radii in 21.1 |
| Screens, the defence view, texts and translation keys | 6.4 |
| Computer players | 6.5 |
| Special cases per unit | 6.6 |
| Mock-ups | 7 |
| What the owner decided, and what still needs a confirmation | 9.1, 9.2 |
| Open questions | 15 |
| Stages, gate and pull requests | 16 |
| Tests and checks before the merge | 17 |
| What is affected: code, AI, campaign, tests | 11, 13 |
| Alternatives, reviews, history | 10, 18, 19 |

## 9. Design decisions

The valid state is 9.1. What was replaced on the way is in 9.3; the IDs stay, the reviews refer to them.

### 9.1 Decided by the repository owner

**Bases**

| ID | Decision | Rationale |
|---|---|---|
| D-01 | The full home-base model at once, not only a better range display | The owner prefers how Conflict of Nations solves it |
| D-05 | Everything that flies needs a base: planes, helicopters, drones and the airship | One rule instead of two |
| D-02 | All of them can land on and be based on carriers; no naval variants | No extra naval aircraft |
| D-20 | No figures for parked aircraft, but aircraft are seen while they fly | Owner |
| D-29 | An airfield holds 8 aircraft at level 1 and one more per level | Limits stacking in the rear and the shield of D-26 |
| D-33 | Where airfields may be built stays as today: outside city tiles, on own or unclaimed land, any number | Owner |
| D-27 | An airfield with aircraft on it cannot be demolished; the game shows a clear warning | Owner |
| D-28 | Reinforcements from the map edge fly in and land on an own base | Nothing appears out of nowhere |

**Orders and flights**

| ID | Decision | Rationale |
|---|---|---|
| D-04 | No undo; every order has a confirm button | Executed moves cannot be taken back |
| D-15 | A radius per type, rather large (the part about the airfield level is replaced by D-41) | Aircraft must be worth it compared with motorised troops |
| D-41 | The airfield level adds no radius; the air mastery does, +1 per 2 levels and at most +5, and it may get more expensive if needed | A high airfield would make carriers almost superfluous |
| D-12 | Paratroopers jump only from the plane, onto visible free tiles within the radius, and act next round | Fits the radius |
| D-22 | Fighters of the same base can be sent along with an attack as escorts | Owner |
| D-24 | Auto-explore works for aircraft too | It makes sense there as well |

**Air defence and stealth**

| ID | Decision | Rationale |
|---|---|---|
| D-16 | Air defence fires on approach, once per round, and is staggered by level like the tower: more range and more shots, more shots from every 7th level on | Owner |
| D-38 | It can shoot at an aircraft during the whole flight, not only at the target | Owner |
| D-23 | It also fires at scouting, jump and airlift flights and at patrols, not at relocation | Owner |
| D-17 | Fighters intercept only on an active patrol; those that rest at the airfield heal | Owner |
| D-10 | Repair only when not flown: airfield 35 %, carrier 15 % | Full repair would make air defence almost useless |
| D-39 | A stealth aircraft can only be shot at where radar sees it and air defence reaches it | Owner |
| D-37 | Stealth aircraft may fly over everything; one that is detected is shot at | Owner |
| D-42 | The mobile radar finds stealth aircraft from farther: base 7 instead of 5, so 5 tiles with radar and 8 with AESA radar against a stealth bomber | Owner |
| D-36 | The computer players build air defence to match the enemy aircraft they see | Owner |

**Losing an airfield or a base**

| ID | Decision | Rationale |
|---|---|---|
| D-25 | An airfield is attacked and captured like a flak tower or tower | Owner |
| D-26 | Parked aircraft do not die with the airfield by themselves: they have to be destroyed by their health, with a strong damage bonus | They are easy prey |
| D-46 | That bonus comes through the counter types: factor 2.5 and no own defence, only against the parked aircraft. An aircraft's attacks on other targets stay as they are | A parked aircraft cannot act |
| D-21 | An airfield at 0 health is destroyed; upgrades give it more health; from level 8 it has its own air defence | Owner |
| D-18 | Only aircraft in the air fly an emergency flight; a parked one is lost with its base (on an airfield it is first fought, D-26) | As in reality |

**Seeing the reaches**

| ID | Decision | Rationale |
|---|---|---|
| D-40 | The reach of air defence and radar is shown in the game, simply, like a tower's, reusing what exists | Owner |
| D-43 | It gets its own look, so that it is clearly told from the land | Owner |
| D-44 | The defence view also shows the reach of the enemy's air defence | Owner |
| D-45 | Today's towers get the new look together with the implementation of this concept, not before | Owner |

**Campaign, saves, balance, process**

| ID | Decision | Rationale |
|---|---|---|
| D-30 | Missions with more aircraft than seats get a higher airfield level | The simple solution |
| D-32 | Modern mission 3 gets a second airfield | Level 10 holds only 17 of its 20 aircraft |
| D-31 | Old save games need no consideration | The game is not live yet |
| D-34 | Only a few balance runs, and only after the air force is built cleanly and merged, while the owner tests it | Owner |
| D-35 | Numbers change only if a defender with fitting air defence and a similar investment has no chance; a side without air defence may well lose | Owner and author |
| D-03 | Concept first, no code changes before approval | Owner |

**Approval**

| ID | Decision | Rationale |
|---|---|---|
| D-47 | Go: the concept is built completely (2026-12-27) | Owner |
| D-48 | The defence view shows the enemy's reaches only of players one is at war with ([Q-15](#15-open-questions)) | Owner |
| D-49 | The proposals and readings of 9.2 apply ([Q-16](#15-open-questions)) | Owner |

### 9.2 Proposals, confirmed by the owner

These come from the author and the reviewers. The owner confirmed them with the Go: they apply ([Q-16](#15-open-questions)).
P-14 was dropped, it contradicted D-38.

| ID | Proposal | Where |
|---|---|---|
| P-01 | A patrol of fighters intercepts in a radius of 3; AWACS and ASW aircraft measure their detection reach from the patrol centre | 6.2 |
| P-02 | Relocation up to twice the radius | 6.2, 6.3 |
| P-03 | Start radius per type: today's fuel value or twice today's actions, whichever is larger | 6.3, 21.1 |
| P-04 | Flak range +1 from level 8 and from level 15; airfield flak like flak level 1, 2, 3 at airfield level 8, 9, 10 | 6.3 |
| P-05 | Order of the hits on an airfield: troops, parked aircraft, airfield, with overflow, also for towers, fortresses and missiles | 6.2 |
| P-06 | A flight takes the shortest path; the player does not pick it | 6.2 |
| P-07 | After an announced arrival a base may be above its limit; nothing new joins until it is below | 6.2 |
| P-08 | Auto-explore never flies into known air defence, rests a damaged aircraft and stops when nothing is left | 6.6 |
| P-09 | The radar reach is drawn and named in the codex as far as it finds a stealth bomber or fighter | 6.4 |
| P-10 | A tap on a known enemy air defence shows its reach | 6.4 |
| P-11 | Colours `#9EF2FF` and `#FF7AE0`; the German texts as written, the English ones as first drafts | 6.4 |
| P-18 | Two own carriers may not end on the same tile | 6.2 |
| P-19 | Mobile flak, SAM launcher and flak cruiser have one shot per round, shared by approach fire, the round end and their own attack on aircraft | 6.2 |
| P-20 | Order at the round end: shots left fire, repair, shots and orders come back | 6.2 |
| P-21 | Each surviving escort hits one interceptor once; a squad whose target is gone hits the next target on that tile | 6.2 |
| P-22 | Airlift: pick-up and drop within the radius, air defence along base, pick-up, drop, passengers lost only after the pick-up, both from one tile | 6.2 |
| P-23 | Jump: all aboard jump, refused without enough free tiles, boarding does not use the plane's order | 6.2 |
| P-24 | Units that can hit aircraft can attack a patrol at its centre | 6.2 |
| P-25 | The emergency flight is measured from the patrol centre | 6.2 |
| P-26 | Reinforcements for a player without an own base do not arrive | 6.6 |

Where a decision left something open, the author read it like this:

| ID | Reading | Of | Where |
|---|---|---|---|
| P-12 | A patrolling aircraft stays visible over its patrol area | D-20 | 6.2 |
| P-13 | An aircraft back from an attack or a scouting flight counts as parked | D-18 | 6.2 |
| P-15 | "Like a tower" does not include the defence bonus of a garrison | D-25 | 6.2 |
| P-16 | A detected stealth aircraft over peaceful land is fired at even without war, and an incident is recorded | D-37 | 6.2 |
| P-17 | Patrols hit along the whole path, the target included | D-38 | 6.2 |
| P-27 | The way back adds no fire: the emplacements on the path have used their shots on the way out | D-38 | 6.2 |

### 9.3 Replaced on the way

| ID | What it said | Replaced by |
|---|---|---|
| D-06 | Radius near today's movement reach, +1 per 2 airfield levels | D-15 |
| D-07 | Flak tower, mobile flak, SAM launcher and flak cruiser fire on approach, each once per round | D-16 |
| D-08 | Fighters defend within radius 3 of their base if they have not just flown | D-17 |
| D-09 | A lost base forces an emergency flight for every aircraft | D-18 |
| D-11 | No overflight of peaceful closed land at all | D-19 |
| D-13 | No aircraft figures on the map at all | D-20 |
| D-14 | A bombed airfield goes out of service instead of being destroyed | D-21 |
| D-19 | Only stealth aircraft may overfly peaceful closed land, undetected | D-37 |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Keep today's fuel rules and only show the range better | Much less work | Owner chose the full model (D-01) |
| A-02 | Naval variants for carriers, as in Conflict of Nations | Their model | Owner: no extra naval aircraft (D-02) |
| A-03 | Helicopters stay free-moving | They feel like troops | Everything that flies needs a base (D-05) |
| A-04 | The fuel value as radius | No new numbers | Bombers reach about twice as far over foreign land as today. The owner wants large radii, so it is now the lower bound of the start values (D-15) |
| A-05 | Every emplacement shoots every incoming aircraft | Simple and strong | Air attacks would be pointless against two towers |
| A-07 | Aircraft die with their base | Simple | Harsh and unexplained for the player |
| A-08 | The airfield keeps repairing fully | As today | Every non-lethal hit is gone next round |
| A-09 | Overflight of peaceful land allowed | More freedom | Breaks the closed-land rule |
| A-10 | Jump onto the 4 tiles beside the plane | As today | The plane stays at its base and flies back |
| A-11 | Figures stay next to the base | The player sees what stands there | Would look like units that can be attacked and moved |
| A-12 | Undo for relocate and patrol while nothing was revealed | Forgiving | Owner rule C-01 |
| A-13 | An airfield at 0 health is destroyed as today (emergency flight) | No new state | Destruction chosen by the owner (D-21), without the emergency flight for parked aircraft (D-18) |
| A-14 | Fighters at home defend by themselves (D-08) | Defence without extra clicks | Owner: they have to patrol (D-17) |
| A-15 | An airfield at 0 health goes out of service (D-14) | One strike should not remove an air force | Owner: destroyed; upgrades and its own flak protect it (D-21) |
| A-16 | Every aircraft gets an emergency flight (D-09) | Softer for the player | Owner: parked aircraft are lost, as in reality (D-18) |

## 11. Software architecture

### 11.1 Components and responsibilities

- `rules/air_rules.dart` becomes the home of bases, orders, approach fire, emergency flight and repair.
- `models/buildings/flak_tower.dart` gets shots and range by level; the airfield gets its flak from level 8.
- The combat preview gains the known defence of a flight; it must only use what the viewer knows.
- The counter against parked aircraft (D-46) depends on the target being parked, not on a pair of roles. It is applied
  where combat, the preview and the computer players read `CounterTable.matchup`, not as entries of the role table,
  which would also change fights with flying aircraft.
- `movement_rules.dart` no longer moves aircraft (no route cost, no stride); it keeps moving carriers with their
  aircraft.
- The app gets the hangar sheet, badges, dashed areas and crosshairs, the report entries, the hint, the flight animation
  and the reaches in the defence view.

### 11.2 Data model and persistence

A stationed aircraft stands on its base tile; the base is **derived** from the position (ADR-001). New, optional
fields, empty by default:

- whether the aircraft has flown this turn (today's `actionsLeft` can carry it),
- patrols (aircraft, centre) and reveals (player, centre, radius) until the owner's next turn,
- the shots an emplacement has used this round (a new field).

Old saves get no handling: the game is not live yet (D-31). Not stored: seats, ranges, previews.

### 11.3 Interfaces and commands

New commands: attack flight, scout, patrol, relocate, jump, airlift (several aircraft per command). The command
codec, recorder and executor handle them, so replays keep working. `validMoves` for aircraft is replaced by the set of
valid targets per order. The app asks the same rule for the preview that the engine uses to resolve.

### 11.4 Determinism, performance and platform constraints

Integer arithmetic only; fixed order of emplacements (as the path enters their reach, then attack value, then ID),
interceptors (ID) and hit targets
(escorts, then health, then ID); no randomness. The cost per order is emplacements × aircraft, small for the usual
sizes. No web arithmetic issues are expected.

### 11.5 Architecture decision records (ADR)

#### ADR-001: The base is derived from the position

- **Status:** Proposed
- **Date:** 2026-12-26
- **Context:** An aircraft is back on its base after its order, or on patrol from it. A stored base ID could disagree
  with the position.
- **Decision:** A stationed aircraft has the position of its airfield or carrier; no base ID is stored. A carrier
  moves its aircraft with it.
- **Consequences:** Loss of a base is handled by one hook; a tile cannot hold both an airfield and a carrier. A
  patrolling aircraft keeps the position of its base, only the patrol record holds the centre. Two own carriers on one
  tile would make the base ambiguous (P-18).
- **Alternatives:** A home base ID on each unit.

#### ADR-002: Stationed aircraft are units, not cargo

- **Status:** Proposed
- **Date:** 2026-12-26
- **Context:** Cargo cannot be targeted, and a transport plane carries cargo itself.
- **Decision:** Parked aircraft stay ordinary units; only the drawing changes.
- **Consequences:** They remain attackable; every list that skips cargo is unaffected.
- **Alternatives:** Use `state.cargo` for hangars (rejected: two layers of cargo, not attackable).

#### ADR-003: A flight resolves in one step

- **Status:** Proposed
- **Date:** 2026-12-26
- **Context:** Nothing stays in the air between turns except patrols and reveals.
- **Decision:** An order is one command; approach fire, attack and return are resolved together in a fixed order.
- **Consequences:** Replays stay short and simple; the preview is the same function without applying it.
- **Alternatives:** Flights with several turns (rejected: timers, D-01 wants one order per round).

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

```mermaid
flowchart LR
    B[Base: airfield or carrier] --> O[Order with radius]
    O --> P[Preview: known defence]
    P --> C[Confirm]
    C --> R[Approach fire and interceptors]
    R --> E[Effect]
    E --> B
```

Caption: one order from a base and back to it.

### 12.2 Structure (class diagram)

```mermaid
classDiagram
    class AirRules {
        +baseOf(unit)
        +targets(unit, order)
        +preview(command)
        +resolve(command)
        +onBaseLost(position)
    }
    class AirOrder {
        attack
        scout
        patrol
        relocate
        jump
        airlift
    }
    class Patrol {
        aircraftId
        centre
    }
    AirRules --> AirOrder
    AirRules --> Patrol
```

Caption: conceptual only; names are not final.

### 12.3 Behaviour (sequence diagram)

```mermaid
sequenceDiagram
    participant P as Player
    participant A as App
    participant E as Engine
    P->>A: tap base, pick squad, tap target
    A->>E: preview(order) with known defence
    E-->>A: expected hits and losses
    P->>A: confirm
    A->>E: order command
    E->>E: emplacement fire, interceptors, escorts
    E->>E: survivors strike and return
    E-->>A: new state and report entries
```

### 12.4 Life cycle (state diagram)

```mermaid
stateDiagram-v2
    [*] --> Ready: trained at an airfield
    Ready --> Flown: attack, scout, relocate, jump, airlift
    Ready --> Patrolling: patrol
    Patrolling --> Ready: owner's next turn
    Flown --> Ready: next round
    Patrolling --> Flown: emergency flight
    Ready --> [*]: shot down or base lost
    Flown --> [*]: shot down or base lost
    Patrolling --> [*]: shot down or no base in reach
```

### 12.5 Logic (flowchart): a base is lost

On an attacked airfield the parked aircraft are destroyed in combat before this happens (D-26): "parked, lost" applies
to a fallen city, a hand-over and a sunk carrier.

```mermaid
flowchart TD
    L[Base lost] --> P{Aircraft on patrol?}
    P -->|no, parked| X[Aircraft is lost]
    P -->|yes| N{Own base with a free seat within twice the radius?}
    N -->|no| X
    N -->|yes| F[Fly there, lose half of the maximum health]
    F --> Z{Health left?}
    Z -->|no| X
    Z -->|yes| S[Stationed on the new base]
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | Air movement and fuel go, orders and approach fire come; airfields join the buildings that fall by damage (`fallsByDamageType`); the radius bonus moves from the airfield level to the air mastery (`mastery_rules.dart`); `CombatRules.takenOver` needs its own case for the airfield (today's default makes a fortress); a counter against parked targets where the matchup is read (`counter_table.dart`, `combat_system.dart`, `attack_breakdown.dart`); aircraft leave the general healing (`healing_rules.dart`); closed land (`territory_expulsion.dart`, `covert_rules.dart`); a step at the start of each player's turn | Rewrite `air_rules.dart`, change movement, combat, turn service, save model |
| Computer players / AI | Air force behaves differently | Rewrite `air_module.dart` (737 lines), adapt covert, fleet and explore modules |
| Saves | New optional fields | No migration, the game is not live yet (D-31) |
| Replays, commands, determinism | New commands; AI games run differently | Codec, recorder, executor; label `game-change` on the implementing pull request |
| Backend / multiplayer | Sends the same commands | Rebuild against the new engine; not analysed further |
| UI and rendering | Reaches of air defence and radar in a new look in both map styles (today's tower view changes too), badges, hangar sheet, preview, report, hint; figures only in flight, with a flight animation | Screens in [7](#7-visuals-mockups-and-screenshots); the improved faded stealth figures of [pull request 836](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/836) matter for aircraft only while they fly or patrol |
| Balance | Reach and strength of air power change | Balance runs; radii, flak levels, airfield flak, capacity, cheap drones soaking flak |
| Performance | Small | None expected |
| Campaign | 19 of 30 missions of the three modern eras start with 147 aircraft; 133 of them are not on an own base (17 missions), median 3 tiles away, at most 14; one is farther away than its fuel value today | With the limit of D-29, four missions start with more aircraft than room (WW2 mission 7: 14 for 11; modern missions 3: 20 for 13, 5: 17 for 13, 10: 22 for 18): their airfields get a higher level (D-30): WW2 mission 7 level 7 (today 4), modern missions 5 and 10 level 10 (today 6; mission 10 with its carrier). All three are then exactly full. Modern mission 3 needs more than the 17 seats of level 10: it gets a second airfield (D-32). Move them onto bases, adjust goals (mission 5 of the modern era: scouting over the town), rework triggered reinforcements ([Q-03](#15-open-questions)), check the balance of all 19, teach the test bots (`test/support/solutions_*.dart`) |
| Documentation and tests | Help texts and air tests | New texts (6.4); rewrite `air_test`, `carrier_air_test`, `carrier_hangar_test`, `transport_runway_test`, `ai_*` |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Aircraft sit safely in the rear and strike together | medium | high | Capacity per airfield level (D-29); balance runs |
| K-02 | A cheap drone soaks up the shots of the emplacements | medium | medium | Higher levels have more shots; test in balance runs |
| K-03 | The campaign needs much rebalancing | high | high | Move aircraft mechanically first, then check mission by mission |
| K-04 | The computer players are weak or odd with the new air force | medium | high | AI in its own stage with AI games against itself |
| K-05 | The preview reveals hidden units | medium | medium | It reads only what the viewer knows; tests for fog and stealth |
| K-06 | Players miss what enemy aircraft did | medium | medium | Round report entries with jump |
| K-08 | A full airfield is very hard to destroy, because every parked aircraft has to be shot down first | medium | medium | Strong damage bonus and overflow to the next aircraft; the limit of D-29 bounds it; check in balance runs |
| K-09 | Large radii make air power dominant | medium | high | Balance runs tune the start values |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Should an airfield bombed to 0 health go out of service instead of being destroyed? | D-14 or A-13 | | | Closed: destroyed (D-21) |
| Q-02 | Do airfields get a capacity per level? | none (today) or a limit | | | Closed: 8, one more per level (D-29) |
| Q-03 | How do announced reinforcements from the map edge (modern mission 6, WW2 mission 8) fit, when every aircraft needs a base (C-02)? | (a) they fly in and land on an own base; (b) they stand on a base from the start | | | Closed: (a) (D-28) |
| Q-04 | Radii for all 19 types | per type | Start values in 21.1, tuned in the balance runs | Stage 5 | Closed: rather large (D-15) |
| Q-05 | Does the owner confirm D-05 to D-14? | yes, or the alternative in section 10 | | | Closed on 2026-12-26: D-05, D-10, D-12 as proposed, the others changed (D-15 to D-21) |
| Q-06 | What does auto-explore do with aircraft? | repeat a scouting order, or ignore aircraft | | | Closed: it flies scouting orders (D-24) |
| Q-07 | Are the two jump bugs found during the analysis (the paratrooper jump could not be triggered from the screen; a jump off a ship) still there after [pull request 833](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/833) changed landing? | check | Check before building the jump order | Stage 2 | Open |
| Q-08 | How is an escort ordered? | (a) fighters of the same base are added to an attack; (b) no escorts | | | Closed: (a) (D-22) |
| Q-09 | Does air defence also fire at flights that do not attack, and at patrols in its range? | (a) yes, but not at relocation; (b) only at attacks | | | Closed: (a) (D-23) |
| Q-10 | Demolishing an own airfield with aircraft on it would lose them. | refuse, or allow with a warning | | | Closed: refused, with a warning (D-27) |
| Q-11 | How is an airfield captured? | (a) as today, a unit walks onto it; (b) like a flak tower | | | Closed: like a flak tower (D-25, D-26) |
| Q-12 | Does air defence fire only when it reaches the target, or also at aircraft that pass it on the way? | (a) only at the target; (b) along the whole flight path | | | Closed: (b) (D-38) |
| Q-13 | Is the reach of the mobile radar against stealth aircraft too short? | (a) as today; (b) base 7 | | | Closed: (b) (D-42) |
| Q-14 | A tower's reach looks almost like the area of one's own land. Does the reach of air defence need its own look? | (a) as a tower today; (b) its own look | | | Closed: (b) (D-43) |
| Q-15 | Whose reaches does the defence view show? | (a) only of players one is at war with; (b) of all known players | (a), the UX reviewer agrees. Under (a) the air defence of a player at peace, which fires at a detected stealth aircraft (P-16), shows only in the preview of the flight | Stage 2 | Closed: (a) (D-48) |
| Q-16 | Does the owner confirm the proposals and readings of [9.2](#92-proposals-confirmed-by-the-owner)? | all, or with changes | all | Stage 1 | Closed: all (D-49) |

## 16. Implementation plan

Stages 1 to 4 are built on one feature branch and reach `main` together: shipping only a part would leave the computer
players or the campaign broken. Stage 5 follows after that merge, while the owner tests the game (D-34).

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | Engine rules with tests: bases, orders, approach fire, loss of a base | Engine tests green | Land and sea rules | Go |
| 2 | Screens and texts, with the flight animation and the reaches in the defence view (both map styles) | UX request with real screenshots agreed, including flight figures and airfield flak | Other screens | 1 |
| 3 | Air force and air defence of the computer players | AI games run through | Land and sea AI | 1 |
| 4 | Campaign missions and test bots | All missions winnable by the test bots | Missions without aircraft, except where airfields are captured | 1, 3 |
| 5 | A few balance runs, after the merge | A defender with fitting air defence can hold (D-35) | The rules; only numbers change | 1 to 4 merged |

**Approval gate.** `Approved`. The owner answered the design questions on 2026-12-26 and 2026-12-27 and gave the Go
on 2026-12-27 (D-47), with the answers to Q-15 and Q-16.

**Slicing into pull requests** (against the feature branch):

1. Data model and commands.
2. Orders and approach fire with tests.
3. Loss of a base and repair.
4. App screens and texts.
5. Computer players.
6. Campaign and test bots.

Feature flags and compatibility: none; old saves are not migrated (D-31).

Rollback: revert the merge of the feature branch.

**Result of stage 5 (2026-12-27).** D-35 is met, so no number changed. In a test setup, four bombers (bomber, jet
bomber and stealth bomber, without and with two escort fighters, eight rounds each) lost every bomber against a mixed
defence of patrolling fighters and flak towers of about the same cost, though the city could drop low in the first wave;
without air defence the attacker kept them all. AI games of eras IV to VI ran without errors, and in six games of eras V
and VI (80 rounds) the computer players' air forces were practically as large as before the change. This replaces the
planned comparison of AI games with and without air forces per era.

## 17. Test and validation plan

- Unit tests: seats per airfield level (training, relocation, emergency flight), no demolition
  with aircraft, every aircraft type on a carrier (helicopters and drones included), capture of an airfield as a tower, damage to parked aircraft with overflow, radius and closed land (with stealth overflight), the counter against parked aircraft (with what aircraft do to other targets unchanged), the order at the round end, a
  computer player's patrol lasting through the human's turn, no general healing for aircraft, approach fire order, shots by flak level and along the path, stealth only where detected and in reach, no enemy reach the player does not know in the defence view, airfield
  flak, interception by patrols only, escorts, every way to lose a base with parked and patrolling aircraft, repair,
  preview with fog and stealth.
- Determinism and replay checks: command round trip; the AI comparison is expected to differ (label `game-change`).
- Balance, after the merge and not a condition for it: one round of AI games with and without air forces, per era
  (D-34, D-35).
- UI checks: screenshots at 390×844, 844×390, 360×640 and 800×330, font scale 1.0, 1.3 and 2.0, classic and realistic
  map style; a base with 6 aircraft types; troops on an airfield; the round report.
- Before the stage that draws the reaches is merged, the UX reviewer gets real screenshots of both map styles, with a
  reach against ground troops on one's own land and with hatching over water, the radar colours checked in them.
- Acceptance criteria: a player can tell before the order which targets are in reach and what it will cost; no
  aircraft is ever in an unexplained place; air defence visibly works.

## 18. Review log

The raw reports, in German as received, are in [`reviews/`](reviews/).

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-26 | UX reviewer (AI session), first pass | Working version, 7 sketches | Agreed with conditions, as a concept | See below |
| 2026-12-26 | UX | Access | Badge instead of figures; tap badge opens hangar; tile selection entry; army overview | Accepted (6.4) |
| 2026-12-26 | UX | Layout | Portrait ≤45 %; landscape one row, scrolling chips of at least 48 dp; extend the existing preview | Accepted (6.4) |
| 2026-12-26 | UX | Missing | Squad size, one-time hint, confirm for relocate, no undo, air fights in the round report | Accepted (6.2, 6.4) |
| 2026-12-26 | UX | A to D | Dashed reach and crosshairs; uniform badges; honest preview; no silent taps | Accepted (6.4) |
| 2026-12-26 | UX | E | Old saves not harder | Accepted; later dropped (D-31) |
| 2026-12-26 | UX | F | Du-form, "Transportflugzeug" everywhere, send the fuel replacement texts | Accepted (6.4) |
| 2026-12-26 | UX | G | Later images: 360×640 at font 1.3, base with 6 types, troops on airfield, report, realistic style | Deferred to stage 2 (17) |
| 2026-12-26 | UX | Note to the owner | The visibility of stealth figures just improved (pull request 836) loses its meaning for aircraft; 19 missions are the biggest chunk | Recorded (13) |
| 2026-12-26 | UX, second pass | New version, images 1, 3, 7, 8 | Agreed with conditions | See below |
| 2026-12-26 | UX | 1 | Preview replaces the aircraft bar; no cut-off text in landscape | Accepted (6.4, image 3) |
| 2026-12-26 | UX | 2 | No half line in the report; own losses not under "attack on you" | Accepted (6.4, image 8) |
| 2026-12-26 | UX | 3 | Ready state not by color only | Accepted (filled dot / empty ring) |
| 2026-12-26 | UX | 4 | Texts without declension; fixed help sentence | Accepted (6.4) |
| 2026-12-26 | UX | 5 | "Out of service", if chosen, needs drawings shown first | Deferred (Q-01); not needed, the owner decided destroyed (D-21) |
| 2026-12-26 | Second opinion (AI reviewer, read the code, simulated nothing) | Working version against the engine | With conditions: points 1 to 6 before any code | See below |
| 2026-12-26 | Second opinion | Air defence | 1. Full repair voids air defence | Accepted (D-10, confirmed) |
| 2026-12-26 | Second opinion | Air defence | 2. A heavy bomber destroys an airfield in one strike | Accepted as a proposal (D-14, Q-01); the owner decided destroyed (D-21) |
| 2026-12-26 | Second opinion | Reach | 3. Fuel as radius doubles reach; no capacity | Radii per type accepted (D-06); capacity open (Q-02), later decided (D-29) |
| 2026-12-26 | Second opinion | Air defence | 4. Mobile air defence would never fire | Accepted (D-07) |
| 2026-12-26 | Second opinion | Fighters | 5. Gaps in fighter rules | Accepted (D-08, 6.2); the owner later chose patrols only (D-17) |
| 2026-12-26 | Second opinion | Preview | 6. The preview may leak hidden information | Accepted (6.4) |
| 2026-12-26 | Second opinion | Bases | 7. Many ways to lose a base | Accepted (one central rule, 6.2, 12.5) |
| 2026-12-26 | Second opinion | Campaign | 8. Campaign underestimated | Accepted (13, Q-03) |
| 2026-12-26 | Second opinion | Carrier | 9. Transport on a carrier is double cargo | Accepted (ADR-002, 6.6) |
| 2026-12-26 | Second opinion | Effort | 10. Forgotten work: auto-explore, commands, save fields, more AI modules | Accepted (11, 13, Q-06) |
| 2026-12-26 | Second opinion | Player information | 11. The player needs a round report and patrol marks | Report and patrols accepted (6.4); "next ready aircraft" button deferred (6.8) |
| 2026-12-27 | UX, third pass ([report](reviews/2026-12-27-ux-3.md)) | Images 9 and 10, first drawing | Agreed with conditions; new drawings before any code | See below |
| 2026-12-27 | UX | A1 | Own look by pattern, not color only, also for today's towers | Accepted (D-43, 6.4) |
| 2026-12-27 | UX | A2 | Ground fire and air defence must differ | Accepted (6.4) |
| 2026-12-27 | UX | A3 | Radar as a dotted line, not like the mission goal frame | Accepted (6.4) |
| 2026-12-27 | UX | A4 | Legend only for what is visible; in the card when one is open | Accepted (6.4); the radar line of the card shortened to "Findet Tarnkappe" |
| 2026-12-27 | UX | Images | Both map styles, small screens, lands, goal frame and patrol | Classic style drawn (images 9 to 12); realistic style with the implementation |
| 2026-12-27 | UX, fourth pass ([report](reviews/2026-12-27-ux-4.md)) | Images 9 to 12 | Agreed with conditions for the implementation; real screenshots to the reviewer | See below |
| 2026-12-27 | UX | 1 | The realistic style belongs before the merge | Accepted (17) |
| 2026-12-27 | UX | 2 | The reach against ground troops must show on own land; also hatching over water | Accepted (17) |
| 2026-12-27 | UX | 3 | The patrol line pales over the hatching: dark rim | Accepted (6.4) |
| 2026-12-27 | UX, fifth pass ([report](reviews/2026-12-27-ux-5.md)) | The enemy's reaches, image 13 | Agreed with conditions; new drawings before any code | See below |
| 2026-12-27 | UX | 1 | Own and enemy not told apart by colour alone; lands can be amber | Accepted (double rim, dot grid, diamonds) |
| 2026-12-27 | UX | 2 | Say in fog that only the known is shown | Accepted (legend line) |
| 2026-12-27 | UX | 3 | The danger tiles have the same amber | Accepted (the enemy's areas step back, image 14) |
| 2026-12-27 | UX | 4 | Own radar dots white in images 11 and 13 instead of magenta | Fixed: the colour was lost when the files were shrunk |
| 2026-12-27 | UX | 5 | The two columns on small screens; enemy column only when needed | Drawn (image 16) |
| 2026-12-27 | UX | 6 | "Neither gold nor amber" holds for one's own colours only | Fixed (6.4) |
| 2026-12-27 | UX, sixth pass ([report](reviews/2026-12-27-ux-6.md)) | Images 13 to 16, 6.4 | Agreed with conditions for the implementation only; nothing essential missing in the concept | See below |
| 2026-12-27 | UX | Legend | It takes too much room on small screens: foldable | Accepted (6.4) |
| 2026-12-27 | UX | Implementation | Real screenshots come to the reviewer again, the radar colours checked | Accepted (17) |
| 2026-12-27 | Second opinion, last check ([report](reviews/2026-12-27-second-opinion-2.md)) | The consolidated concept against itself and the code | A1 to A7: would have led to a wrong build | Fixed (2.1, 6.2, 6.3, 11, 12, 13) |
| 2026-12-27 | Second opinion | Gaps | B1 to B17: the implementer would have to guess | Closed as rules or as proposals (6.2, 9.2) |
| 2026-12-27 | Second opinion | Code claims, cosmetics | Stealth drone found from 5 tiles, no "fired mark", button texts, one flow for both bases | Fixed |

## 19. History

| Date | Change |
|---|---|
| 2026-12-26 | Document created from the working version, with both UX reviews and the second opinion worked in. |
| 2026-12-26 | The owner's answers worked in: D-05, D-10 and D-12 confirmed; D-15 to D-21 replace D-06 to D-09, D-11, D-13 and D-14; new questions Q-08 to Q-10. |
| 2026-12-26 | Escorts, fire at flights that do not attack and auto-explore decided (D-22 to D-24); capture of airfields added as Q-11. |
| 2026-12-26 | Airfields are taken like towers and parked aircraft are destroyed by their health (D-25, D-26). |
| 2026-12-27 | No demolition of an occupied airfield, reinforcements land on a base, 8 seats plus one per level, higher airfield levels in full missions, old saves dropped, a second airfield in modern mission 3 (D-27 to D-32). |
| 2026-12-27 | Building airfields stays as today, few balance runs after the merge, the computer matches the air defence (D-33 to D-36). |
| 2026-12-27 | Stealth may fly over everything and is shot at when detected (D-37); air defence along the whole flight, stealth only where radar and air defence overlap, the reaches shown (D-38 to D-40). |
| 2026-12-27 | No radius from the airfield level but from the air mastery, at most +5; the mobile radar reaches farther (D-41, D-42). |
| 2026-12-27 | Reaches get their own look, the enemy's included, today's towers with the implementation (D-43 to D-45); images 9 to 16, third to sixth UX review. |
| 2026-12-27 | Consolidated: decisions grouped, proposals in one list (9.2), replaced ones apart (9.3); helicopters and drones named for carriers; contradictions fixed (parked aircraft, patrol, air defence order, preview, report, glossary); images 1, 2, 5 and 7 show the current numbers. |
| 2026-12-27 | Last check by the second opinion worked in; the bonus against parked aircraft comes through the counter types (D-46). |
| 2026-12-27 | The owner confirmed that counter: factor 2.5 and no own defence, only against the parked target (D-46). |
| 2026-12-27 | The owner gave the Go: enemy reaches only for war enemies (Q-15), the proposals of 9.2 apply (Q-16) (D-47 to D-49). |
| 2026-12-27 | Stages 1 to 4 built; the old movement and fuel of aircraft are removed, an attack helicopter no longer detects submarines. |
| 2026-12-27 | Stage 5: the balance runs meet D-35, no number changed. |

## 20. References

- Code: `packages/game_core/lib/src/rules/air_rules.dart`, `rules/movement_rules.dart`, `rules/combat_rules.dart`,
  `models/units/unit_spec.dart`, `models/combat/combat_system.dart`, `rules/city_fall.dart`,
  `rules/capital_rules.dart`, `rules/build_rules.dart`, `models/buildings/defensive_tower.dart`,
  `services/game/turn_service.dart`, `agents/rule_based/air_module.dart`
- Related docs: [`docs/air-plan.md`](../../air-plan.md), [`docs/design/UX_GUIDE.md`](../../design/UX_GUIDE.md)
- External: Conflict of Nations wiki, [Air base](https://conflictofnations.wiki.gg/wiki/Air_Base) and
  [Field of view](https://wiki.conflictnations.com/Field_of_View)

## 21. Appendix

### 21.1 Today's aircraft

Read from `UnitSpecs` on 2026-12-26. "Actions" are today's movement; "Fuel" is today's range. The last column is the
start value of 6.3: the fuel value or twice the actions, whichever is larger.

| Aircraft | Actions | Fuel | Attack | Building damage | Health | Radius, start (proposal) |
|---|---|---|---|---|---|---|
| Scout plane | 8 | 12 | 0 | 0 | 40 | 16 |
| Propeller fighter | 7 | 8 | 14 | 0 | 80 | 14 |
| Jet fighter | 9 | 12 | 20 | 0 | 90 | 18 |
| Stealth fighter | 8 | 14 | 22 | 0 | 90 | 16 |
| Propeller bomber | 6 | 10 | 12 | 4 | 90 | 12 |
| Jet bomber | 8 | 14 | 16 | 5 | 100 | 16 |
| Heavy bomber | 5 | 12 | 14 | 8 | 140 | 12 |
| Stealth bomber | 7 | 18 | 18 | 5 | 100 | 18 |
| Strike fighter | 8 | 11 | 17 | 3 | 90 | 16 |
| Maritime patrol bomber | 7 | 14 | 14 | 2 | 80 | 14 |
| Airship | 3 | 14 | 6 | 2 | 90 | 14 |
| Transport plane | 6 | 10 | 0 | 0 | 70 | 12 |
| AWACS | 7 | 10 | 0 | 0 | 70 | 14 |
| Recon drone | 8 | 20 | 0 | 0 | 30 | 20 |
| Combat drone | 8 | 10 | 15 | 0 | 40 | 16 |
| Drone swarm | 7 | 8 | 9 | 0 | 40 | 14 |
| Attack helicopter | 6 | 8 | 16 | 0 | 90 | 12 |
| ASW helicopter | 6 | 7 | 10 | 0 | 80 | 12 |
| Transport helicopter | 6 | 6 | 0 | 0 | 70 | 12 |

An airfield has 100 health at level 1 and 20 % more with each level. A heavy bomber does 14 × 8 = 112 damage to a
building.

### 21.2 Campaign numbers

[`analysis/mission_air.dart`](analysis/mission_air.dart) builds all 30 missions of the First World War, Second World
War and modern campaigns and counts their aircraft at the start and the distance to the nearest own airfield or
carrier: 19 missions have 147 aircraft, 133 not on a base (17 missions), every owner has a base, median distance 3,
maximum 14, one aircraft farther than its fuel value today (a drone swarm, 9 against 8). Run it from
`packages/game_scenarios` (copy it into `test/`, then `dart run test/mission_air.dart`).

### 21.3 How the visuals were made

A throw-away copy of the app drew areas, badges and dashed lines over the real map and used the real combat preview
and round report widgets; screenshot tests wrote portrait and landscape images. The copy is not part of the
repository.
