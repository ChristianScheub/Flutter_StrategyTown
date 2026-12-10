# Status: auto-harvest standing order

Owner of this file: the auto-harvest work in `flutter_app/`.
Other status files (`STATUS.md`, `STATUS_SPEEDUP.md`, `STATUS_UI.md`) are not touched.

## Goal

The human player can switch a lumberjack, miner or farmer to "auto-harvest".
From then on the unit works by itself every turn: it harvests where it stands
while the tile gives its resource, walks to the nearest tile with the resource
when the tile is empty, and goes on until the player cancels or a stop
condition applies. It saves clicks; it does not change what a unit can do.

Branch `auto-harvest`, pull request #58 (against `main`).

## Where it lives

Everything is in `flutter_app/`. Nothing under `packages/`, `backend_service/`,
`.github/` or `docs/` is changed.

| File | What |
| --- | --- |
| `lib/services/auto_harvest/auto_order.dart` | `AutoOrder` (the resource to harvest), JSON |
| `lib/services/auto_harvest/auto_harvest_service.dart` | the pure planner: state + player + orders -> commands, notices, dropped orders |
| `lib/services/auto_harvest/auto_harvest_runner.dart` | keeps the orders, runs the plan through `dispatch`, watches state changes |
| `lib/services/auto_harvest/auto_harvest_provider.dart` | Riverpod provider, and the hook the game screen calls on every state change |
| `lib/services/auto_harvest/auto_harvest_save.dart` | stores the orders next to a save slot |
| `lib/services/auto_harvest/auto_harvest_messages.dart` | shows the notices as one snack bar |
| `lib/widgets/auto_harvest_toggle.dart` | the "Auto-harvest" chip (with stone/iron choice) and the unit mark |

Small edits to existing files (additive only):

- `screens/game_screen.dart`: hands every game state change to the runner
  from the existing `ref.listen`, wires the messages, passes the switch to both
  panels and the order ids to the 2D map.
- `widgets/unified_action_panel.dart`: optional `unitExtra` (shown after the
  unit's actions).
- `ui3d/hud/action_panel_3d.dart`: optional `extra` (shown under the header).
- `widgets/game_map.dart`, `widgets/unit_widget.dart`: optional ids / flag for
  the small mark (top left of the unit, a spot only fighters use otherwise).
- `services/save_game_service.dart`: three calls into `AutoHarvestSave`
  (save, load, delete).

With no order set and no harvesting unit selected the screens are as before.

## How it works

- **Commands.** The planner only returns `MoveUnit` and `Harvest`. It works the
  plan out by asking `MovementRules.moveUnit` / `HarvestRules.harvest` what a
  step would do (they return a new state and change nothing), so it never
  plans a step the game would refuse and never writes to the event log or the
  recording. The runner then gives the commands through
  `GameController.dispatch`, the same path the buttons use: rules, costs,
  events, recording and replays see exactly what a click would give. No new
  command, rule or model field.
- **Generic.** The resources come from the unit (`HarvesterUnit`,
  `getHarvestAmount(type) > 0`), the harvest check is the rule's own
  (`resourceType`, `amount > 0`, `canHarvest(type, tile)`). Boats and aircraft
  are left out (fishing boats are not in scope). A unit with more than one
  resource (miner) gets a choice; stone is the default.
- **Target.** `PathFinder.reachable(state, unit, 12)` (the search behind the
  move preview) gives every tile the unit can walk to within 12 steps with its
  real path length; water, bare mountains, foreign buildings and hostile units
  are already respected there. Candidates are tiles with the resource that the
  unit can harvest, that the player has seen, and that are not in an enemy's
  reach. They are sorted by (path length + 3 if more than 4 tiles from every
  own building, y, x). The walk goes along `PathFinder.path` to the farthest
  tile the move rule accepts this turn.
- **Per turn** each unit gets at most `actionsLeft + 8` commands, and at most
  64 units are planned per turn. The searches are bounded (radius 12 reach,
  2000 nodes for the route). Nothing runs per frame.
- **Trigger.** The runner sees every state change. When the turn number or the
  current player changes and the current player is human, it runs the orders
  of that player once for that (turn, player) — after the AIs have moved and
  the actions are refilled (`TurnService.nextTurn` makes this one state
  change). It runs in a microtask, so not inside the notification. Switching an
  order on runs that unit at once. Turn handling and AI turns are unchanged.
- **Stop conditions.**
  - unit gone (died, disbanded): order removed, "Lumberjack lost: ...";
  - owner changed (captured): order removed;
  - unit moved or used up actions in the same turn while the runner was not
    acting: manual control, order removed;
  - an enemy fighter (a player at war, any unit with combat capability) within
    3 tiles of the unit, or the walk would end within 3 tiles of one: nothing
    this turn, "Farmer stopped: enemy near", order kept;
  - targets within 3 tiles or within (moves + attack range) of an enemy fighter
    are skipped; if only such targets exist: "stopped: enemy near";
  - nothing in reach: "Miner: no stone in reach, waiting", order kept;
  - a command the game refuses: rest of that unit's steps dropped, order kept;
  - the player switches the chip off.
- **Only the human player.** The planner and the runner act only for the
  current player, only if human, and only on units that player owns. Orders
  for other players' units cannot be set and are never carried out.

## Decisions

- **Enemy = at war.** Everybody starts at peace in this game; counting every
  foreign fighter at peace would stop workers near any neighbour all game.
- **"Territory".** The game has no territory or borders, so "home" is within
  4 tiles of one of the player's own buildings; tiles farther away count as 3
  steps farther. Foreign buildings are never entered (the reach search already
  forbids it).
- **Fog of war.** The main map has no fog; the mini map's `ExploredArea` is used
  as "seen" (it always covers 12 tiles around the player's units, so within
  the search radius everything is seen in practice).
- **Hot-seat with several humans.** Orders run for whichever human player is
  current when a turn starts or the player is switched, once per (turn, player).
- **Loaded games** run their orders from the next turn on (the load itself does
  not start them).
- **Save layout.** Orders go under `auto_harvest_<save key>` in
  SharedPreferences, beside the slot; the slot's JSON is not changed and a save
  without orders writes no extra entry. On load, ids not in the game are
  dropped. A new game (turn going back, another map seed or player count)
  clears the orders.
- **Backend.** The app has no client for `backend_service` (`utils/http_utils.dart`
  is not used anywhere); all commands are local. Nothing to do there.
- **3D.** The 3D action panel shows the same switch under its header (and the
  classic panel under "Details" has it too). The 3D map does not draw the
  small unit mark; the panel shows whether the order is on.
- **Milestone commits.** The 3D panel hook landed in the UI commit (milestone 3)
  because both panels use the same widget; milestone 6 adds its test.

## Tests

`flutter test test/auto_harvest/` (only the new tests were run locally, as
asked; CI runs the rest):

| File | Tests |
| --- | --- |
| `planner_lumberjack_test.dart` | 17: harvest, empty -> next, far walk, nothing in reach, path vs. straight line, tie order, home preference, determinism, enemy near, peace, threatened targets, dead unit, AI and foreign units untouched, wrong resource, no actions, which units qualify |
| `planner_kinds_test.dart` | 28: the shared behaviours for lumberjack, miner (stone), miner (iron), farmer; miner choice, bare mountains block, emptied iron mountain |
| `runner_test.dart` | 11: starts on switch-on, several turns until empty then walks on, manual move / harvest cancel, death, capture, enemy pause and resume, refused command keeps order, AI player never acts, new game clears, end turn through the real `GameController` |
| `toggle_test.dart` | 4: chip on/off, miner stone/iron choice, no chip for foreign or non-harvesting units, unit mark |
| `panel_3d_test.dart` | 1: the switch in the 3D panel |
| `save_load_test.dart` | 5: orders survive save/load with stale ids dropped, save without orders unchanged, old save loads unchanged, delete, unreadable orders |

All 66 pass. `flutter analyze` reports nothing for the new files; the
warnings left in `game_screen.dart`, `save_game_service.dart` and other files
were there before.

## Travel orders ("Send to…")

Branch `auto-travel`. A second kind of standing order on the same runner,
store and save slot: a unit walks to a chosen tile over as many turns as it
takes.

- **Order.** `AutoOrder.travel(destination)` next to `AutoOrder(resource)`; one
  order per unit (a travel order replaces auto-harvest). JSON
  `{"travel": {"x": .., "y": ..}}`; the old `{"resource": ..}` still reads.
- **Planner** (`auto_travel_service.dart`). Each turn one `MoveUnit` to the
  tile the rule-based AI would pick: `MapScan.stepToward` (shortest route as
  far as the action points go; without a complete route the reachable tile
  closest to the goal). `MapScan` is imported from `game_core/src` (read only,
  `implementation_imports` ignored on that line); if its signature changes, CI
  shows it here.
- **Danger.** Civilians (settler, workers) use the AI's danger filter: tiles in
  reach of an enemy at war are not ended on (the destination excepted). Like
  the AI, the unit walks its route as far as it is safe and waits there
  ("Settler stopped: enemy on the way"); an enemy within 3 tiles pauses it.
  Fighters ignore the filter but stop when an enemy is within their reach
  (moves - 1 + attack range, as the AI reckons it): the player decides.
- **End.** Arrival removes the order ("Knight arrived at (x, y)"). Manual
  control, death and capture remove it as before. Three turns in a row with
  the way blocked: the order is given up with a message (waiting for an
  enemy does not count).
- **Refused destinations** (with a message): not the player's unit, aircraft
  (fuel) or a unit on board, a tile the unit can never stand on (water for
  land units, land for boats, bare mountain, foreign building), farther than
  500 tiles (Manhattan), the unit's own tile.
- **UI.** "Send to…" chip in the unit panel (2D and 3D); while it waits, the
  next tap on the map (tile, unit or building) is the destination. The
  message gives the turns (from the path finder's route, the first turn with
  the actions left). While travelling the chip shows destination and turns;
  its cross stops the trip. The 2D map shows a flag on the destination and a
  small flag on the unit. The 3D map shows neither (the panel does).
  (Superseded below: both maps now show the planned way.)
- **Tests.** `travel_test.dart` (11) and `travel_ui_test.dart` (5): long trips
  arrive in the estimated number of turns, ways round water for settler,
  lumberjack, farmer and knight, determinism, refusals, enemy pause, waiting
  at the edge of enemy reach, passing an enemy off the route without ending a
  turn in its reach, manual cancel, death, AI never moved, unreachable island
  given up, replace and save/restore, chip, cancel, map flag and badge. With
  the auto-harvest tests: 82, all passing.

## Long trips and the planned way

Branch `claude/gallant-ritchie-dnijrw`.

- **Range 60 -> 500 tiles.** The AI's own searches stop at 4000 to 8000
  nodes, which found no route beyond about 250 tiles. Travel orders now search
  the whole route once with `PathFinder.path(..., maxNodes: 200000)` (the
  same `game_core` function with a larger budget; no change there) and keep it
  in `TravelRoutes` (in memory, per unit). Measured on generated maps: 400
  tiles found in 5 to 30 ms (worst seen about 160 ms, once per route).
- **Waypoints.** Farther than 40 tiles from the goal, the unit heads each
  turn for the tile 30 steps ahead on the kept route; the AI's step logic
  (`MapScan.stepToward`, danger filter included) walks it there. Within 40
  tiles it heads for the goal itself, as before. Off the kept route (it went
  round something) the route is searched again; a route that was not found is
  searched again every 5 turns (meanwhile the unit heads for the goal as the
  AI does). Routes are not saved; after loading they are worked out again.
- **Turns.** The chip's "~N turns" counts from the kept route; turn 1 uses
  the actions left now, then the unit's full moves per turn.
- **The planned way on the map.** For the selected own travelling unit both
  maps draw the route: a yellow dashed line from the unit to the flag, and a
  numbered marker where the unit should stand at the end of each turn (1, 2,
  ...; the last one at the flag). In 2D only the part on the screen is built
  and it takes no taps (`travel_route_layer.dart`, a small hook in
  `game_map.dart`). In 3D the line, the markers and a flag on every
  destination are painted on the ground by the scene painter (additive fields
  on `SceneOverlay` and `GameMap3D`, filled by `GameMap3D.fromGameMap`). Only
  the selected unit's way is shown so a turn start with many travellers does
  not search many long routes at once. The way is a forecast: enemies, a
  unit in the way or a changed map can make the real walk differ.
- **Tests.** `travel_test.dart`: trips of about 400 tiles on generated maps
  (seeds 1 to 3) arrive in exactly the estimated turns (133 to 135);
  destinations up to 500 tiles are accepted, farther ones refused.
  `travel_route_view_test.dart` (9): turn stops agree with the estimate,
  route kept and shortened as the unit walks it, no route at the goal or when
  boxed in, the runner's route only for travelling units, 2D line and
  numbered markers, 3D map paints the route without errors.

## Tried in the browser; review of the screenshots

The web build was played in a headless browser (2D, 3D, phone size,
diplomacy) and the screenshots reviewed by two more models. Changed after
that:

- **One turn count.** The message after sending said one turn more than the
  chip (it counted before the first steps). Message, chip and the numbered
  stops now all come from the planned route (`AutoHarvestRunner.travelTurns`).
- **Stop button.** The chip's small cross is now a separate stop button
  (44 x 44, stop icon, unlike the panel's close cross); the chip shows a flag
  instead of a check mark.
- **Choosing a destination** shows a hint ("Tap the destination on the map
  (up to 500 tiles away)") with a Cancel button; the hint lies over the
  panel, so it cancels itself.
- **Travelling units** carry a larger flag badge in the route's yellow on the
  2D map (the destination flag was there already).
- **3D far zoom:** turn markers keep a readable size on the screen and, where
  they would overlap, only every n-th turn is numbered, as in 2D.
- **Diplomacy (2D):** the AI level sits next to the name, 12 px, in its own
  colour (it looked like the status chip).
- **Bug found (pre-existing):** zoomed far out, the 2D map's coloured-square
  terrain was centred on the map area while units, move marks, taps and the
  route use the screen centre, so the terrain lay many tiles off (a route
  seemed to cross lakes). The terrain now uses the screen centre too.

Not done (larger, left for later): a route preview before confirming, a
"frame the route" button, routes on the mini map, the ETA as an absolute
turn, the 2D/3D diplomacy button order and the German "(kostenlos)" label in
the action panel (not part of this work).

## AI level in the diplomacy views

The classic diplomacy screen and the 3D diplomacy view show the level each
computer player plays on ("AI: Medium (enhanced)", the level's description as
tooltip), taken from `GameState.aiLevels` (saved with the game), else from the
controller (`aiDifficultyOf`). Human players get none. In 3D it is a line of
its own under the name so long names still fit a phone. Tests:
`test/diplomacy_ai_level_test.dart` (3).

## Open points

- Web, iOS and Android builds were not run locally (heavy); the CI builds web
  and Android.
- The 3D map has no mark on units with an order (the 3D panel shows it); destination flags and the planned way are drawn.
- Civilians do not plan a way round an enemy's reach; they wait at its edge (the AI's behaviour). A route that avoids danger would need a path search with a danger cost, i.e. a change in `game_core`.
