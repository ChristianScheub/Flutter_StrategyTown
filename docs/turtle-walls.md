# A turtle that really walls itself in

Game logic (`packages/game_core`) and the AI of the turtle doctrine (`Doctrine.turtle`, the "Bastion" style,
and the Adaptive AI when it digs in). Applies to every game; old saves load as they are.

## Why

The old `FortifyModule` laid a fixed diamond of walls at distance 3 and 6 round every city. In real games it
never closed one: in simulations (Hard turtle against Hard, 300 rounds, three seeds) **no city was ever
walled in**. Three things were behind it:

1. **The land.** Forest, wheat, stone and ore could not be built on, but they can be walked on. A diamond
   of 12 or 24 tiles always met some of them, and one gap is as good as none: about two thirds of the tiles of
   the inner ring were forest, ore or own buildings.
2. **The builders.** One architect was sent to the most exposed city, wherever it stood, 40 to 57 tiles
   away at 2 action points a round, and the target changed as the cities' safety did. Walking came to four
   times the building.
3. **The shape.** A ring of fixed radius did not grow with the city.

## The rule

A **wall or a tower may stand on any land a unit can walk on that holds no building**: forest, wheat, stone
and a mountain with iron too (`Tile.canBuildDefenceOn`, `Tile.canBuildOnFor`). The resource stays under the
building. Only water and bare mountain (nobody walks there) are closed. Every other building keeps to free
grass. Where it is checked: `Architect.canBuild`, `BuildRules.buildAt`, the walls plan of the 3D screen
(a mountain with iron is a wall spot now), the build button and the autopilot's sites.

The ordinary sites of the AI (`MapScan.canPlace`) keep to free land unless `onResources` is asked for, so the
defence module does not cover the stone and ore the AI mines.

## The ring (`RingPlanner`)

A pure function: the cheapest closed line of walls on the real map, whatever its shape, worked out as a
minimum cut between the land of the cities and the open land beyond.

* **Barriers as they are:** water, bare mountain, own walls and towers (what stands is used, so a half built
  or damaged ring is finished, not started again).
* **Own farms, houses, mines and the like are no barrier**: an enemy fighter takes them at once, a wall has to
  be broken down. The ring runs round them. (Own walls and towers do not block own units.)
* **Cost of a tile:** open grass 2, forest 3, wheat 5, stone and ore 8, a tile of another own city + 4. So the
  ring keeps to open land where it can and goes through a wood where it must.
* **Not buildable at all:** another player's land, tiles of an own city that has no room to spare, tiles a
  builder gave up on (`avoid`). If that leaves no way, there is no plan (`null`): no stub of a wall.
* **Interior:** the core of each city plus a margin of 2. The ring may lie up to 14 tiles beyond that, and
  holds at most `RingPlanner.maxTiles` (70) walls.
* **Closed** (`isClosed`) is checked on the map, not by counting: walkers from the cities reach no farther
  than the window without crossing a wall, a tower or water.
* **Towers behind the ring** (`towerSites`): tiles inside the wall, on open land, chosen so that every wall
  is within 4 of a tower (a tower reaches 5), the ones that cover most first.

## The turtle (`FortifyModule`)

* **One ring at a time, the capital first**, then the most exposed city, up to `FortifyModule.maxRings` (3)
  rings at once: a turtle keeps a few rings, not one round every city, and its architects stay free for the
  front towers, barracks and siege. Cities that lie within 8 tiles of each
  other (at most 4) get one ring as long as that costs at most 22 walls more.
* **A crew of up to 3 architects keeps its job** (one architect always stays free) (`FortMemory`): each has a tile, keeps it from round to round, and
  with the action point a wall leaves it walks on toward the next tile. A turtle with a ring to build trains
  two architects more. An architect that gets no nearer for 4 rounds gives its tile up for 30 rounds (the ring
  is planned round it).
* **A city with no ring** (another player's land in the way, more than 70 walls) is left for 60 rounds to the
  towers of the defence.
* **Every 5 rounds** the closed rings are looked at: a fallen wall or a city that has grown past its ring
  makes it open again, and it is built anew (the old wall is used as far as it fits).
* **Towers** come behind a closed ring when no ring is being built.
* Held back by `FortifyModule.reserve`, checked again before each build, so the economy is not starved.

## Measuring

`dart run tool/fort_probe.dart --seeds 100001,100002,100003,100004 --rounds 300` plays Hard turtle against
Hard and reports how many city groups stand inside a closed ring, when the first one closed, and the walls and
towers built. Tests: `test/ring_planner_test.dart`, `test/fortify_test.dart`, `test/defence_on_resources_test.dart`.

Results are in the pull request.
