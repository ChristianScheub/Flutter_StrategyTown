# Screenshots of the new interface

Real pictures of the app's own widgets (no mockups): the screens are drawn by
a widget test with the game's real code, real fonts (Roboto, the Material icon
font, Noto Color Emoji for the 2D screen) and a real, seeded game state.

## Make them again

```
tool/pr_screenshots.sh            # writes docs/pr-screenshots/*.png (about one minute)
tool/pr_screenshots.sh /some/dir  # or somewhere else
```

The test is `flutter_app/test/screenshots/pr_screenshots_test.dart`. A plain
`flutter test` skips it (it only runs with `--dart-define=SCREENSHOTS=true`,
which the script sets). It needs Flutter on the `PATH` and the font files named
in `flutter_app/test/screenshots/shot_tools.dart`. PNGs above 400 KB are
reduced to 256 colours (pngquant, or Pillow if that is missing).

## The game behind the pictures

`flutter_app/test/screenshots/scenario.dart`: seed 5, three seats (the player
and two rivals), start distance Near, city spacing Wide (12), Medium computer
players for 45 rounds on every seat; then the first seat becomes the human
player "You" (4 cities; for the world overview scouts see the rivals nearest cities). The scenes add one unit
(a settler, a rider or a dragoon) and put the camera where the new feature is.

Desktop is 1280x720, phone 390x800 (logical pixels, 3D map unless it says 2d).

## Pictures

| File | Shows |
| --- | --- |
| `01-new-game-huge-wide-desktop.png`, `01-new-game-huge-wide-phone.png` | New game screen with start distance Huge and city spacing Wide chosen, with the line "Two cities need at least 12 tiles between them ..." |
| `02a-founding-rings-and-sites-*.png` (3d-desktop, 2d-desktop, 3d-phone) | A settler is selected with a city gap of 12: dashed no-found zones round every city, green tiles where it can found a city, the disabled "Found city" button with its reason |
| `02b-founding-too-close-note-*.png` | Tap on a closed tile: "Too close to Greywood: distance 6, needed 12" |
| `03-world-overview-desktop.png`, `03-world-overview-phone.png` | World overview: own cities (green), known rival cities (red), their zones, lines with distance and march rounds, the "Cities need at least 12 tiles between them" note |
| `04a-auto-explore-modes-menu-*.png` | A rider's "Auto-explore" menu with the modes "Fan out" and "Find rivals" |
| `04b-auto-explore-flag-and-line-*.png` | The rider exploring ("Exploring: Fan out", Stop): flag at its goal and a dashed line to it |
| `05a-rider-action-bar-auto-explore-*.png` | The rider's action bar with the "Auto-explore" button |
| `05b-dragoon-explore-anyway-question-*.png` | The question "This unit is worth more with the army. Explore anyway?" for a dragoon |

## Limits

The test engine paints text without a font family (the small troop count
badges and route numbers that the 3D map draws itself) as squares, whatever
fonts are loaded; those few labels are not readable in the pictures. The
pictures show the 2D map as the app draws it, including the computer players'
walls.
