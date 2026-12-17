# Training the Adaptive AI

```
dart compile exe tool/training/train.dart -o /tmp/train
/tmp/train --out <dir> --generations 40 --workers 7
```

A run in the same `<dir>` goes on where it stopped. It starts from the weights
built into the game and never changes them; `<dir>` holds `state.json`,
`best.json` and `history.jsonl`.

For the double-click way on a Mac see `training/ANLEITUNG.md` (German).

| File | What it does |
|---|---|
| `train.dart` | trains |
| `status.dart` | shows the progress of a run |
| `check.dart` | the trained and the built-in network play the same games against every kind of opponent |
| `install.dart` | writes a trained network into the game |

## Games

`game_mix.dart` draws them:

| Opponent | Share |
|---|---|
| Hard with a fixed play style (six styles) | 36 % |
| erratic Hard with a random play style | 12 % |
| Very hard | 12 % |
| Hard | 10 % |
| the built-in network | 10 % |
| Medium | 5 % |
| berserker | 6 % |
| bunker | 3 % |
| tycoon | 6 % |

Half of the play-style and erratic opponents get the head start of Very
hard. 2 to 8 players (large games are rare; with 4 players a game gets two thirds of the rounds, with
5 and more a third), fog of war and deep diplomacy in 75 % of the games,
random events in 30 %, current maps only, at most 600 rounds and every eighth
generation 1000 (long games cost many times as much); a decided game
ends early (`../early_call.dart`).

## Evolution strategy

Every generation tries `--pairs` mirrored changes of the weights, all on the
same `--games` games, ranks them and takes an Adam step; `--decay` pulls the
weights back towards the start. The unchanged weights play the same games as a
control. Every `--validate-every` generations the network plays fixed
validation games that training never uses, compared game by game with the
start network (`gain`, with its standard error).

## Still to do

The network trained is the current one (54 inputs, 14 outputs). The inputs
(`lib/src/agents/neural/features.dart`) and the shape of the extended network
with a second net per rival (`extended_model.dart`) exist and are tested; what
its new outputs do in the game is still to be built, so no player uses it yet.

`../train_es.dart` is the previous trainer (Medium-based opponents, no fog).

## Robustness

- A stuck game (no city founded, taken or razed for 300 rounds, from round 500 on) ends and counts
  by the standing (`StallWatch`).
- Finished games of the current step are kept in `part-*.jsonl`; a stopped run plays only the rest.
- A crashing game counts as even; with more than a tenth crashing the run stops.
- `training/1-training-starten.command` runs the trainer in the background (`training/_lauf.sh`),
  which starts it again if it dies.

An open or lost game is scored by the share of the game's points (cities, buildings, economy, army,
research), see `pointsStanding`. Games run to 600 rounds, every 8th generation to 1000.

Most games start near (60 %, medium 30 %, far 10 %) and 45 % have three players: games between
equals that start far apart often never end. Besides the play styles there are three opponents with
fixed dials, only for training (`fixed_opponents.dart`): berserker, bunker and tycoon.

The rules that end a game early (a side far ahead, or nothing moving) are made for 600 rounds and
apply in proportion to games with a shorter limit. `games.jsonl` in the run folder holds every
training game with its players, result, rounds and computing time.

## Phase 1: a fixed frame

`--mix fixed` (what the double click starts, with `--games 10`, in `lauf2`): only Hard and Very hard
with the balanced style, two players on the small map, no events. A change of the network shows more
clearly there than in the mix. Phase 2 goes back to the mix, starting from what was learned.

`--mix stepped`: the same frame, but 60 % a step between Hard and Very hard (`hardRules@balanced+res`,
only the double start resources) and 40 % Very hard. The double click uses it with `--sigma 0.1 --lr 0.02`
(larger trial changes and steps) in `lauf3`.
