# Rally point

One point per building that trains units (city centre, barracks, fortress, harbour; not airfields and missile silos). The
flag button beside the info line of the building's card ("Rally"), then a tap on the map and "Set here"; optionally also for
the city's other buildings of the same kind of ground (the harbour is on its own: its point is on water). With a point the
button shows the distance and opens "Use for all", "Move", "Remove" and the rules. It is a button and not a line of its own,
so that what the building trains stays in view on a small phone.

## Rules

- A unit trained there, by the player or by the training autopilot, gets an ordinary travel order (`AutoOrder.rally`): the
  way, the waiting before enemies and "Go anyway" are those of "Send to…". So it also works in Manual, and "Stop all" (which
  pauses the autopilots) does not stop it. While the computer player plays the side (Full mode) nothing is sent.
- At the point the unit **waits** (`AutoHarvestRunner.waitingAtRally`): Combat AI and rotation leave it alone, it is not
  among the idle units. It is free again once the player moves or commands it, or releases it (unit card, "Release all" on
  the tile's chips).
- An autopilot of the unit's own goes first: settlers, workers and architects whose autopilot is on (and not paused) are not
  sent, and switching one on later takes them over. A rally walk never counts as the player taking a settler by hand.
- A walking unit knows its building (`AutoOrder.rallyFrom`): moving that building's point takes it along. Setting and
  moving can be undone; removing with units on their way asks what becomes of them, without it can be undone too.
- A point goes with its building when that is destroyed or captured. A point that cannot be reached when a unit is trained
  is told in the round report and the unit stays.

## Saving

Points and waiting units are the area `rally` next to the save (`AutoHarvestSave.areaNames`); the ways are the units' orders.

## Code

`services/rally/rally_runner.dart` (points, which new units are sent: the training command being applied,
`GameStateNotifier.commandBeingApplied`, says which building trained them), `services/auto_harvest/auto_harvest_runner.dart`
(orders and waiting units), `widgets/rally_ui.dart`, the flags in `ui3d/render/scene_painter.dart` (and, without names, in
the realistic map's travel layer). Tests: `test/rally/`. Pictures: `docs/pr-screenshots/rally/`.
