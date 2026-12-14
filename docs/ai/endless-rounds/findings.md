# Why the games do not end, and what was tried

Measured on two-player games (fog, deep diplomacy, realistic maps, limit 2000 rounds) that stayed
open, replayed round by round with `tool/stall_probe.dart`. The four-player data in this folder
shows the same picture: large armies, many attacks, few cities taken for good.

## Causes

1. **Recruits are capped by the computer player, not by the rules.** At war each side trained about
   8 soldiers a round (the cap of `training_module.dart`) and lost as many, with 19 to 54 barracks
   and hundreds of millions of food in store.
2. **Towers are raised for ever.** The computer player puts its surplus into towers without a limit
   (level 39 at round 2000; attack grows by 1.3 per level), and `siege_module.dart` raises its own
   towers above the enemy towers it faces, so both sides push each other up.
3. **Peace never ends.** After a peace a new war needs `armyPower >= 0.7 * defenceOf(target)`,
   which includes the towers; it is never met again.

## Fix (only players that play to win: Hard, Very hard, Adaptive)

| Part (`AiExperiment`) | What |
|---|---|
| `massArmy` | one extra soldier a round per 10,000 food in store, at most 12 (`maxExtraRecruits`) |
| `breakPeace` | after 150 rounds without war, attack the weakest rival: a computer player if my army is at least 0.7 of theirs, a human only with a clear edge (1.2) |

Strength against the old play in the same games (`tool/war_duel.dart`, 30 maps, seats swapped):

| New side plays with | won | lost | open |
|---|---|---|---|
| `breakPeace` only | 13 | 13 | 34 |
| both, at most 40 extra soldiers | 25 | 8 | 27 |
| both, at most 12 extra soldiers (chosen) | 23 | 9 | 28 |

Very easy, Easy and Medium are not touched.

Games that end at all, default maps without fog, Hard against Hard, 40 seeds each:

| | ended by round 1000, old play | new play |
|---|---|---|
| 2 players | 35 of 40 | 32 of 40 |
| 3 players | 31 of 40 | 35 of 40 |

The 32 formerly open games with fog: 12 now have a winner by round 1000, median round 280. A late
round takes about 1.6 times as long to compute as before (more units). Not yet measured on a phone.

**Open:** games between two equal economies still stall. A tower level limit for everyone would help
(see below), which is a rule change and the owner's decision.

## First replays (one game each, not a proof)

| Variant | `turtle` vs Hard | `balanced` vs Hard |
|---|---|---|
| before | open at 2000 | open at 2000 |
| cap 20 | open | won in round 328 |
| cap 15 | won in round 230 | open |
| all, cap 20 | still at war at 1200 | won in round 126 |

`massArmy` alone does not end a war: both sides grow alike and the game gets several times slower
to simulate.

## Larger paired measurement

The 32 games of the earlier measurement that stayed open at 2000 rounds, replayed to 1000 rounds
(`tool/stall_rerun.dart`). Before the fix none of them had a winner.

| Variant (all with `breakPeace`) | Decided by round 1000 | Median round | Seconds a game |
|---|---|---|---|
| tower limit 10 | 8 of 32 | 536 | 230 |
| tower limit 12 | 12 of 32 | 490 | 221 |
| tower limit 15 | 11 of 32 | 289 | 184 |
| tower limit 20 | 5 of 32 | 335 | 191 |
| tower limit 20 and `massArmy` | 9 of 32 | 189 | 363 |
| tower limit 15 and `massArmy` | 6 of 32 | 183 | 475 |

- In mirror games `massArmy` does not end more games (both grow alike), but against the old play
  it is clearly stronger (table above), so it stays, with a small limit that keeps rounds fast.
- Differences of a few games are noise; limits 12 and 15 are equal within it.
- Games that stay open are wars between two equal economies: cities change hands all the time,
  losses equal recruits, and nobody gets ahead.

## Strength check: a tower limit for computer players alone does not work

New play against old play in the same games (`tool/war_duel.dart`, 30 maps, seats swapped):

| New side plays with | won | lost | open |
|---|---|---|---|
| tower limit 12 and `breakPeace` | 6 | 52 | 2 |
| tower limit 15 and `breakPeace` | 10 | 31 | 19 |

A computer player that stops raising its towers loses to one that goes on. So the limit can only be
a game rule for everyone (a pull request to decide on, not to merge without the owner), not a change
of the computer players. `breakPeace` alone ends only 1 of the 32 open games.

```bash
cd packages/game_core
dart compile exe tool/tournament.dart -o /tmp/tour
dart run tool/stall_rerun.dart --games <dir of the measurement's game files> --binary /tmp/tour \
  --out /tmp/rerun --levy 12
dart run tool/war_duel.dart --binary /tmp/tour --out /tmp/duel --levy 12   # new against old play
```
