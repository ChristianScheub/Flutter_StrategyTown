# game_ai: the computer players

Everything that thinks for a side of the game: the computer players of the free game, the two autopilots of the app that
think, and (until stage 8 of the [concept of the central AI](../../docs/concept/central_ai/ConceptCentralAi.md)) the
scripted sides of the missions. It holds **no rules of the game** (they are in `game_core`), **no screen** and **no
missions** (`game_scenarios`). How the players think and how strong they are: [docs/ai](../../docs/ai/README.md).

## Who knows whom

```mermaid
flowchart TD
  app[flutter_app and backend_service] -->|game_ai.dart| ai[game_ai]
  app --> core[game_core]
  ai -->|ai_support.dart| core
  core -.->|port ComputerPlayers| ai
  scenarios[game_scenarios] --> core
  core --> world[game_world]
```

The engine asks for one turn of one player through the port `ComputerPlayers` and hands over the `PlayerSession` of
that turn. Commands given to the session are the only way a computer player changes the game. The package sees the
engine through `package:game_core/ai_support.dart`, which hands on no service. A program uses `game_ai.dart`; tests and
tools use `internals.dart`, which hands on everything.

## How to use it

Register the computer players once at the start of a program, as for the missions. A level and a play style are chosen
through the engine.

```dart
CentralAi.install();
final container = ProviderContainer();
container.read(initGameForGuiServiceProvider).initSinglePlayerGame();
final notifier = container.read(gameStateProvider.notifier);
notifier.setAiSetting(const AiSetting(AiDifficulty.hardRules, style: 'turtle'));
container.read(gameControllerProvider).endTurn();
```

Tools and tests reach further: `notifier.centralPlayers` (their memory and plans), `setAiProfile` and
`setAiPlayerProfile` (hand-made dials; in play there are none). They last until a new or loaded game, or until a tool
drops them (`forgetDials`); choosing a level does not. These extensions of the notifier lie in `learning/`, the one
folder that may see the services of the engine, although they train nothing.

## Kinds of building blocks

A turn is one flow in one direction: **look → judge → remember → plan → act**. Each folder of `lib/src` is one layer and
one kind. A folder imports itself and the folders above it in this table.

| Folder | Job | Must not |
|---|---|---|
| `dials/` | fixed values: level, style, profile, what a level accepts in a deal | look at the game |
| `perception/` | answers what is on the map, and keeps the answers while the state is the same | remember beyond the turn |
| `analysis/` | judges without a memory: same question, same answer | remember |
| `memory/` | what one player knows from round to round | judge |
| `planning/` | judges with a memory and makes the plan of the turn | write into what belongs to a module |
| `session/` | what belongs to one turn | decide anything |
| `actions/` | one act of one unit | know a plan or a module |
| `modules/` | acts in one field, one folder per topic | keep anything beyond the turn, take up a new other topic |
| `orders/` | carries out what a mission orders | use a module |
| `agents/` | puts a turn together: which steps in which order | hold rules of its own (`ErraticAgent` errs on purpose) |
| `learning/` | trains the network; tools only, the only part with state management | be imported by anything else |

No topic of `modules/` imports another: what two of them share lies in a layer above (the hunt and the army share the
strike of one soldier, `actions/`).

## One turn

```mermaid
sequenceDiagram
  participant E as ComputerRound (engine)
  participant C as CentralPlayers
  participant A as RuleBasedAgent
  participant M as modules
  participant S as PlayerSession (engine)
  E->>C: playTurn(session, setting)
  C->>A: DirectedTurn: playTurn(session, directive) with the dials of the level
  A->>A: dials, TurnContext and AiDirective of the turn
  loop one list of steps
    A->>M: the step runs if the directive allows it and its moment has come
    M->>S: issue(command)
    S-->>M: result
  end
  C-->>E: the turn is over
```

The turn is one list in `RuleBasedAgent`: a decision an event asks for, look, diplomacy, leaving foreign land, the
capital, the plan, then the modules in a fixed order. Each `Step` says
what it needs of the `AiDirective` (economy, expansion, diplomacy) and when it runs (level, plan, events). The combat
autopilot walks the same list with a directive that needs none of the three.

Every command, of a module or of an order, goes the one way of `PlayerSession.issue`: the lock is asked, then what the
session permits, then the command is sent.

A side that its mission directs is played like any other, after `DirectedTurn` has carried out its orders (`OrderExecutor`)
and locked those units (not one that is aboard: the boat stays free to land it). While the units without an order are not
free, the lock also holds what is trained in the turn. With every unit bound and nothing to build or negotiate the player is
not asked. A scripted side of a mission is played by `ScriptedAgent` in place of the rule-based one. The combat autopilot
(`playCombatTurn`) plays the same agent through `DirectedTurn` with a `CombatSession`, which allows only fighting; the
settler autopilot is `SettlerPilot`.

## Map of the folders

| Folder | Main classes |
|---|---|
| `dials/` | `AiProfile`, `AiLevels`, `AiDials`, `DoctrineDials`, `ArsenalDials`, `FortDials`, `DealPolicy`, `StrategyKnobs` |
| `perception/` (`grid/`, `land/`) | `AiView`, `UnitPlaces`, `CellIndex`, `LandField` |
| `analysis/` | `Tactics`, `CounterPicker`, `RingPlanner`, `FarmWork`, `EventOutlook`, `ResearchWishes` |
| `memory/` | `AiMemory` (one per player) with its parts `PlannerMemory`, `HuntMemory`, `FortMemory`, `AirIntel` |
| `planning/` | `AiPlan`, `AiThreat`, `IdleArmy`, `DoctrineChooser`, `chooseDials`, `PurchaseGuard` |
| `session/` | `TurnContext`, `AiDirective`, `Step`, `CombatSession`, `PlayerAgent`, `AiTiming` |
| `actions/` | `BuildHelper`, `Engagement`, `March`, `BreakJudge`, `landedStrike` |
| `modules/` | `AiModule` (the base), `army/`, `sea_air/`, `arsenal/`, `safety/`, `economy/`, `expansion/`, `defence/`, `diplomacy/` |
| `orders/` | `DirectiveReader`, `DirectedTurn`, `OrderExecutor`, `ScriptedAgent` |
| `agents/` (`network/`) | `CentralAi`, `CentralPlayers`, `AiInsight`, `RuleBasedAgent`, `ErraticAgent`, `SettlerPilot`, `NeuralAgent` |
| `learning/` | `GameEnv`, episodes and features of the training |

## Recipes

- **A new module:** a file in the folder of its topic under `modules/`, a `base class` that extends `AiModule` and takes
  the `TurnContext` in its constructor (`session`, `memory`, the dials of the turn, the `plan`), and one `Step` in the
  list of `RuleBasedAgent`, at the place of the turn where it belongs. What it has to remember goes into `AiMemory` when
  it counts in later turns, into the `TurnContext` when only in this one (`drafted`, `homeBusy`). What it shares with
  another topic lies further down.
- **A new level or style:** the name in the engine (`models/ai/`), the dials in `dials/`; then
  [docs/ai](../../docs/ai/README.md), which says how strength is measured.
- **A new question of a screen:** answer it in `AiInsight`, then ask `services/computer_players.dart` of the app.

## Rules that CI checks, and how to test

The tests lie in `test/`, in the folders of `lib/src`; helpers that need the computer players and that several of them
use lie in `test/support/`. Small worlds that tests of the engine use too are in the engine's test library
(`package:game_core/testing/<name>.dart`, for `test/` and `tool/` only). No test imports another test. Tests of the
engine that only play against the computer players stay in `game_core`.

The job `architecture` (`tool/arch`) refuses: an import upwards between the folders, an import cycle, a file outside the
folders, an import between topics of `modules/`, a module used by `orders/`, an import of the
engine past `ai_support.dart`, a command or a state written past the session, a new static variable, a screen that
imports this package.

```bash
dart test                                                              # here; the job game-ai
tool/check.sh game-ai architecture determinism                         # from the root of the repository
bash packages/game_core/tool/determinism_base_vs_head.sh HEAD <base>   # did a move of a computer player change?
bash packages/game_core/tool/speedup_check.sh --no-slower 15 HEAD <base>
```
