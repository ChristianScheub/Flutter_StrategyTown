# The selection on the map: one bar

What the player sees for a selected unit, troop or building (design drafts and the reasons: branch
`claude/unit-controls-design`, draft B; pictures of the build: `docs/pr-screenshots/unit-bar/`).

- **One bar** above the bar of the game (which always stays): model, name, health and actions, then the buttons that act
  at once, then the close button (`SelectionBar`, `ui3d/hud/selection_bar.dart`).
- **Attack:** the bar shows the verdict as a chip ("Risky", or "2 targets"). The chip, or a tap on a target on the
  map, opens the card with the only "Attack" button: a tap on the map never attacks by itself (a nuclear launch asks in
  its own dialog). Its close button, Esc or another selection closes it, and so do a new round and a target out of
  reach. After the attack a line says what it did.
- **Info** unfolds everything else above the bar (figures, counter table, ranks). A unit has a question mark there that
  opens its page in "How to play", a building "Details" (market, research). For someone else's unit it is open from the
  start.
- **Building and training** tiles stand over the bar (a phone held sideways: in the bar's own line); "Fold" hides them.
- **A very flat screen** (up to 360 dp high) with more than one thing on the tile: the tiles start folded, so the chips
  and "Actions" are there. "Actions" puts the tiles in the chips' place, "Fold" brings the chips back; neither changes what
  "Fold" does on tiles without chips. There the tiles have a small model so that none is cut, and what a tower would do
  floats over the row while its button is pressed.
- **A troop** adds − / + buttons for how many go (the slider is under "Info"); its chip looks at the nearest target.
- **Choosing on the map** ("Send to…", march, water, rally point): only `MapPickBar`.
- A sent unit that waits for an enemy says so in one box with "Go anyway".

Checks: `flutter_app/test/ui3d/unit_bar_test.dart` (390x800, 360x740 with large text, 800x330).
