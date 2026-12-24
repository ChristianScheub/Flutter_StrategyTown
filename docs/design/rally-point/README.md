# Rally point: three screen flows (design only, nothing is implemented)

Phone screens (390x800) of the real app with mocked controls on top. Prefix `a`, `b`, `c` = flow, number = step.

## Rules all three flows share
- A new unit gets an ordinary travel order (the "Send to…" of today): same pathfinding, same waiting before enemies, same "Go anyway".
- Who moves a unit: the player by hand, then the rally order, then the autopilot areas. Never two at once. After arrival the unit is free
  (Combat AI may take it).
- Settlers, workers and architects stay with their own autopilot while it is on; the rally point does not apply to them then.
- Boats only to water, land units only to land. Planes and missiles stay at their base (first version).
- A tile on closed land (a player at peace) cannot be chosen.

## A: a flag per building
Per building (Town hall, Barracks, Fortress, Harbour). Set from the building card, tap a tile.
Screens a1 card, a2 pick, a3 set, a4 new unit, a5 tap flag, a6 remove, a7 arrived, a8 enemy, a9 boats need water, a10 town hall and autopilots.

## B: muster points of the realm
Named flags (long press on the map); each says which kinds of units gather there, from which cities.
Screens b1 long press, b2 new point, b3 map, b4 new unit, b5 list, b6 edit/delete, b7 arrived, b8 threatened, b9 boats.

## C: new units go to a target
Per city (harbour on its own): stay, join an army (the way follows it), the front, another city, or a tile.
Screens c1 card, c2 targets, c3 set, c4 army moved, c5 army card, c6 arrived, c7 enemy, c8 army gone, c9 harbour.

## Make the pictures again
`git apply docs/design/rally-point/generator/mock.patch`, copy the two `.dart` files of `generator/` into `flutter_app/test/screenshots/`,
then in `flutter_app`:
`flutter test test/screenshots/rally_mock_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/design/rally-point`.
Do not commit the patch's changes.
