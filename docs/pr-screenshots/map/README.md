# The realistic world

> The "Classic" world has been removed since these were taken: the `compare-*`, `new-game-world-*` and `overview-*` pictures show the
> state of that time, and `tool/map_screenshots.sh` no longer draws the first two.

Real pictures of the app (3D map, 2D map, new game screen, world overview) and
overviews rendered from the generator itself. Make the first with
`tool/map_screenshots.sh` (about one minute).

The game behind the screens: seed 5, the player and two Medium computer players,
30 rounds (`playedGame`), and the same seed in a game nobody has played
(`freshGame`) in the classic and in the realistic world. For the map views the
camera stands at the place named below; riders go over the place and home again
so that the map is lit there (the app darkens what the player has not seen).

| File | Shows |
| --- | --- |
| `home-land-3d-desktop.png`, `home-land-2d-desktop.png` | The home land of the player: mountains and forests in clusters (as in the classic world), the first cities, a river with meanders that flows past them |
| `river-3d-desktop.png`, `river-2d-desktop.png` | Place (24, -117): rivers that join, fords (the gaps), mountains and forests, a lake, and the sea they run into |
| `sea-3d-desktop.png`, `sea-2d-desktop.png` | Place (-96, -114): a sea with its coast, a bay and an island |
| `compare-home-side-by-side-3d.png`, `...-2d.png` | The same seed and place, classic (left) and realistic (right): the small ponds are gone, a river and a coast take their place; the mountains and forests are the same |
| `compare-sea-side-by-side-3d.png`, `...-2d.png` | The same for the place with the sea |
| `compare-*-classic-*.png`, `compare-*-realistic-*.png` | The two halves of the side-by-side pictures |
| `new-game-world-desktop.png`, `...-phone.png` | New game: the setting "World: Realistic / Classic" (Realistic is the default) |
| `new-game-world-classic-desktop.png`, `...-phone.png` | The same with Classic chosen |
| `world-overview-sea.png` | The world overview after riders went from home to the sea: the explored land with rivers, lakes, the coast and the sea |
| `overview-seed1-classic-left-realistic-right.png` and seeds 3, 5, 6 | **Rendered from the generator, not from the app**: 800 x 800 tiles around the start, classic (left) and realistic (right), one pixel per tile: dark blue sea, lighter blue lakes, bright blue rivers, yellow fords (a walkable gap), green grass, dark green forest, grey mountains |

Known limits: the troop-count badges of the 3D map are squares in the test
engine (see the main README). The mountains and forests lie on a visible grid
(period of about 126 and 63 tiles): that is a property of the classic terrain
function, kept on purpose, and a thing for a later change.
