# Rally point: three screen flows (design only, nothing is implemented)

Phone screens (390x800) of the real app with mocked controls on top. Prefix `a`, `b`, `c` = flow, number = step.

## Rules (after the UX review)
- A new unit gets an ordinary travel order (today's "Send to…"): same pathfinding, same waiting before enemies, same "Go anyway".
  It therefore also works in Manual mode, and "Stop all" (which pauses the autopilots) does not stop it.
- It applies to units trained by hand and by the Training autopilot.
- Who moves a unit: the player by hand, then the rally order, then the autopilot areas. Never two at once.
- A: at the flag a unit **waits** until the player moves or releases it; Combat AI and Rotation leave it alone.
- Settlers, workers and architects stay with their own autopilot while it is on.
- Boats only to water, land units only to land. Planes and missiles stay at their base (first version).
- A tile on closed land (a player at peace) cannot be chosen.

## A: a flag per building (recommended)
Per building (City Center, Barracks, Fortress, Harbour), with "also for the other buildings of the city".
a1 card, a2 pick, a3 set, a3b removed (Undo), a3c buildings differ, a4 new unit, a5 waiting units, a6 remove with units walking,
a7 arrived, a8 enemy, a9 boats need water, a10 City Center, a11 how it works.
`-narrow-large-text`: a1, a2, a5, a8 at 360x740 with text size 1.3.
(At that size the barracks card overflows by 4 px with or without the new row: it does today.)

## B: muster points of the realm
Named flags (More → Muster points); each says which kinds of units gather there.
b1 empty list, b1b pick, b2 new point, b3 map, b4 new unit, b5 list, b6 edit/delete, b7 arrived, b8 threatened, b9 boats.

## C: new units go to a target
Per city (harbour on its own): stay, join the units on a tile (the way follows them), another city, or a tile.
c1 card, c2 targets, c3 set, c4 army moved, c5 army card, c5b what "Join" follows, c6 arrived, c7 enemy, c8 army gone, c9 harbour.

## Make the pictures again
`git apply docs/design/rally-point/generator/mock.patch`, copy the two `.dart` files of `generator/` into `flutter_app/test/screenshots/`,
then in `flutter_app`:
`flutter test test/screenshots/rally_mock_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/design/rally-point`.
Do not commit the patch's changes.
