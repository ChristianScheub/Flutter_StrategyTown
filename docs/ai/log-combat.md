# Combat log

Percent = share of cities, paired against a null run on the same seeds
and seats. SE = standard error. Fog on unless noted. Kept short; numbers only where a decision rests on them.

| Date | Lever | Test | Result (diff ± SE) | Decision |
|---|---|---|---|---|
| Dec 13 | Front towers: three most exposed cities at war get three towers | fog vs network 500 r, two seed sets (16 each) | +7.7 ± 4.0, +3.2 ± 4.4; mirror +0.5 ± 0.7; styles -0.3 ± 0.3 | merged as #137 (rule fixed to keep the cautious and rich extra towers) |
| Dec 13 | Tower garrison: half of the front garrison in the best tower | fog vs network 500 r, 16 games | +0.4 ± 0.4 | dropped |
| Dec 13 | Secure a freshly taken city at once | fog vs network 500 r, 16 games | -0.5 ± 0.9 | dropped |
| Dec 13 | Reserve fighters go to the thinnest front city | fog vs network 500 r, 16 games | -1.9 ± 1.3; out 9 vs 8; wins 13:17 vs 12:15 | dropped |
| Dec 13 | Retake a lost city at once | trace game: 67 city losses, 51 in defence, 15 in attack; retaken cities fall again while empty | not built | same cause as "secure at once" |
| Dec 13 | Front towers may take up to 5 % of stores (was 1 %) | fog vs network 500 r, 16 games | -1.2 ± 3.9; wins 5:10 vs 9:15 | dropped |
| Dec 14 | Retreat fighters below 50 % health (was 35 %) | fog vs network 500 r, 16 games | -8.4 ± 5.0 | dropped |
| Dec 14 | Same retreat, styles | rusher/boomer 16 games: +2.0 ± 1.8; turtle/skyAndSea 32 games: +1.7 ± 2.1 | neutral | no effect on styles, dropped for the network |
| Dec 14 | No attack without scout sight | not built: only 15 of 67 trace losses came from attacks | - | deferred |
| Dec 14 | Army reach at city fall | trace, 5 games, 207 city losses | nearest own fighter median 3 tiles, 78 % within 6; within radius 6 median 23 own vs 76 enemy, 77 % outmatched | "army too far away" dropped; losses are outnumbered defences |
| Dec 14 | Army 7-12 tiles from city (garrison12, reach 6 to 12) | fog vs network 500 r, 16 games | 0.0 ± 0.0, identical in all games (lever has no effect) | dropped |
| Dec 28 | Basic tactics strike an enemy within 2 tiles, also far from their own buildings (strikeBeside; Very easy and Easy) | old against new in the same game, 4 players, 1000 r, mirrored seats: fog Easy 20 and Very easy 50 pairs, no fog 20 pairs each | share of cities of the new: fog Easy 52.1 ± 1.7, Very easy 49.8 ± 0.9; no fog 50.0 ± 3.5, 55.3 ± 5.7; out new:old with fog 6:7 and 5:2. Easy against Very easy 78.7 before and 80.4 after (12 games), Medium against Easy 87.2 and 86.5 | merged: wanted behaviour, strength unchanged |
| Dec 29 | Lookouts strike an enemy they reach from their post (lookoutStrike; all rule levels) | old against new in the same game, 4 players, 1000 r, fog, mirrored seats: 20 pairs per level, Medium 60 | share of cities of the new: Very easy 49.0 ± 1.9, Easy 48.7 ± 2.0, Medium 48.7 ± 1.4 (first 20 pairs 45.2 ± 2.4, 40 more on new maps 50.5 ± 1.7), Hard 54.8 ± 3.1, Very hard 49.8 ± 2.4; wins new:old 0:0, 16:16, 72:83, 36:23, 28:30; out new:old 4:3, 16:10, 28:17, 13:18, 10:11 | merged: wanted behaviour, no level measurably weaker |

## Notes

- Every candidate was measured against the network first. Styles were added later (rusher, boomer,
  turtle, skyAndSea), so the reserve, secure and upgrade rows have only the network numbers.
- Losses in the trace are mostly defence with no own fighter within 6 tiles. Idea of spreading the
  army fell with the reserve test; the per-city garrison already came with #125 and #137.
