# Unit controls on a phone: three drafts (design only, nothing implemented)

- `asis/`: today's screen at 800×330 and 390×800, text scale 1.0 and 1.3 (real game screen).
- `flows/`: `{a|b|c}-{land|port|land13|port13}-{step}.png`. A side column, B map first, C one sheet with stages.
- `plates/`: the real map and HUD without the selection panels, the background of the drafts.

The new controls in `flows/` are mock widgets (`flutter_app/test/screenshots/unit_controls_flows_screenshots_test.dart`).

## Render again

From `flutter_app/` (plates only when the game's map or HUD changed):

```
# 1. as is
flutter test test/screenshots/unit_controls_asis_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/design/unit-controls/asis
# 2. plates: temporary patch that hides the panels, never committed
git apply ../docs/design/unit-controls/tooling/plates.patch
for p in bar nobar; do flutter test test/screenshots/unit_controls_plates_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=PLATE=$p --dart-define=SCREENSHOT_DIR=../docs/design/unit-controls/plates; done
git apply -R ../docs/design/unit-controls/tooling/plates.patch
# 3. drafts
flutter test test/screenshots/unit_controls_flows_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/design/unit-controls/flows
```

The notice over the map in `asis/` was rendered with a temporary `fontFamily: 'Roboto'` in `HudStyle.notices` (the test
engine has no system font); without it that text shows as blocks. Yellow-black stripes are Flutter's overflow marker.
