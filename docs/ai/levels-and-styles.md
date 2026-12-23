# Levels and styles

Design: [../ai_levels.md](../ai_levels.md). All values: `lib/src/agents/rule_based/ai_levels.dart`.

## Measured gaps between levels (fog, share of the stronger level)

| Pair | 250 rounds | 1000 rounds |
|---|---|---|
| Easy against Very easy | 60 % | 83.8 % +/- 5.8 |
| Medium against Easy | 87-88 % | 97.5 % +/- 2.5 (too far apart) |
| Hard against Medium | 66.5 % +/- 4.7 | 100 % (24 of 24 decided) |
| Very hard against Hard | 70.5 % +/- 4.6 | 62.5 % +/- 7.7 (head start fades) |
| Very hard against Medium | | about 87 % of cities, 100 % of wins (49 games) |
| Adaptive AI against Hard | 60.5 % | 51.2 % +/- 7.9 |

Very hard has the head start plus one tile of sight; Medium has the head start without sight.
Levers that do nothing measurable: coordination and tactics. Levers that work: the ambition
packages (strategic army from 0.5; land grab, tower extras, keep up, war aims at 0.8) and the head start.

## Coalition against the leader

On for Hard, Very hard and the Adaptive AI (`AiProfile.coalitions`), and only in a game with the match option
`coalitions` (on by default for new games, off for saves made before it). Rules: `rules/coalition_rules.dart`;
what the computer players do with them: `diplomacy_module.dart`. Why and how:
[the decision note](../decisions/2026-12-23-coalition-against-the-leader.md).

## Styles (doctrines)

Any rule level can play any style (menu), except the Adaptive AI which chooses itself. A chosen style
holds for the whole game; the style mode `adaptive` changes the doctrine with the game.

| Menu name | Doctrine | What it does |
|---|---|---|
| Strategist | adaptive | reads the game and changes its style |
| Warlord | rusher | hits the nearest rival early and hard, few cities, no pacts |
| Bastion | turtle | towers, walls (two rings with towers between), pacts; walls on every level |
| Pioneer | boomer | many cities first, smaller army, pacts |
| Admiral | sky and sea | researches ships and aircraft early, builds a base number, crosses water and settles over water earlier, more bombers |
| Raider | raider | raids the weakest rival wherever it is |

Warlord and Raider are alike on purpose (the menu says so). The doctrine sets `StrategyKnobs`
(`strategy_knobs.dart`); neutral knobs give the plain behaviour.

## The six styles against each other

Six players at once (one per style, all very hard), fog, radius 50, 1000 rounds, 9 games, seats rotated.
Mean at the end of the game; no game had a winner. Small sample (about 2-5 cities of uncertainty).

| Style | Cities | Army | Out | Ships | Harbours | Cities taken | Cities lost |
|---|---|---|---|---|---|---|---|
| turtle | 46.7 | 38985 | 0 % | 8.1 | 1.7 | 29.2 | 22.7 |
| boomer | 45.7 | 32700 | 11 % | 4.7 | 0.9 | 31.0 | 38.3 |
| sky and sea | 44.2 | 39281 | 11 % | 6.8 | 1.2 | 12.7 | 11.9 |
| balanced | 43.7 | 37683 | 0 % | 7.6 | 1.6 | 34.0 | 29.4 |
| raider | 42.3 | 47714 | 11 % | 6.3 | 1.3 | 18.0 | 14.2 |
| rusher | 33.9 | 25034 | 22 % | 4.8 | 0.9 | 23.2 | 31.6 |

Reading: the rusher is clearly the weakest (fewest cities, smallest army, out most often). The turtle
is strong and is never knocked out. Sky and sea does not build the most ships (turtle and balanced
have more) and takes few cities; check how its water play shows in a real game. The raider has the
biggest army but takes few cities.
