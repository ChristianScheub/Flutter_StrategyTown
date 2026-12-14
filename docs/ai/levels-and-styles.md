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
