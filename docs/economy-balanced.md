# Economy: the "Balanced" upgrade curve

Farms, lumber camps and mines are the engine of every player's income. Before
this change every upgrade multiplied their yield by 1.4 while the cost grew
only by a few percent per level, so a computer player that put its surplus
into upgrades reached a total yield of hundreds of millions per round at round
226 (a player who never upgrades: about 5k) and had every resource at the
store limit (999,999,999) by round 270 to 300. From then on nothing was a
decision any more.

The new curve is one formula for everybody (human and computer players); there
is no option and no classic mode. All numbers live in
`packages/game_core/lib/src/rules/economy_rules.dart` (`EconomyRules`).

## Formula

Threshold `T = 8`, yield growth `g = 1.2`, cost growth `c = 1.32`.

| Level | Stored yield after the upgrade | Cost of the upgrade from this level |
| --- | --- | --- |
| 1 .. 6 | previous x 1.4 | base cost x factor x (1 + 0.2 x (L - 1)), as ever |
| 7 | previous x 1.4 | twice the gain of the old curve (farm 180 food, mine 134 stone + 48 iron) |
| 8 and up | previous x 1.2, i.e. `yield(7) * 1.2^(L-7)` | previous cost x 1.32, i.e. `cost(7) * 1.32^(L-7)` |

- The stored yield is rounded after every upgrade (the game stores whole numbers).
- The old rule "twice the gain from level 7, five times from level 10" is gone
  above level 7; the curve is continuous at the joint (level 7 costs what it
  always cost, level 8 costs 1.32 times that).
- `Building.getProduction()` of a farm, camp or mine now returns the stored
  yield, i.e. what is really paid out. It used to add another +20 % per level
  that income never saw; that factor only distorted costs and the computer
  players' payback.
- A level costs a little more (x1.32) than it yields (x1.2), so the payback of
  an upgrade rises with the level (farm: 12 rounds at level 7, 16 at 10, 40 at
  20, 105 at 30). Together with the payback limit of 60 rounds that the
  computer players and the auto-upgrade of a human use (`EconomyRules.defaultMaxPayback`)
  this keeps the total yield growing roughly polynomially instead of
  exponentially. Upgrading becomes a choice (breadth first, then depth) and the
  stores never fill up.

## One source of truth

`EconomyRules` is used by `Farm`, `LumberCamp` and `Mine` (`nextStoredYield`),
by `Building.getUpgradeCost` (`paidUpgradeCost`), by `UpgradePayback` (it
reads the same stored yields and costs), by the computer players
(`UpgradeModule`: payback limit 60 rounds, 8 upgrades per round as before), by
the auto-upgrade of the human player (default limit 60 rounds) and by the
upgrade panel (the "+x %" text is `EconomyRules.yieldPercentOfUpgrade`, the
preview value is `upgrade()` itself).

Old saves are not migrated: a building keeps its stored yield and continues
with the new factors from its next upgrade.

## Measurement

Single player, no opponent, 1000 rounds, median of seeds, "computer player" =
the `hardRules` level; "never upgrades" plays the same game without any upgrade.
See `STATUS.md` ("Economy 2") for the table and the commands.
