@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_art.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../ui3d/era_world.dart';
import 'shot_tools.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

/// The encyclopedia on a desktop and on a phone.
void main() {
  final shots = <(String, Size, CodexRef?)>[
    ('codex-units-desktop', desktop, CodexRef.unit(UnitType.cannon)),
    ('codex-units-phone', phone, null),
    ('codex-unit-page-phone', phone, CodexRef.unit(UnitType.cannon)),
    ('codex-buildings-desktop', desktop, CodexRef.building(BuildingType.harbour)),
    // An empty technology id: the research tab, no entry chosen.
    ('codex-research-phone', phone, const CodexRef.tech('')),
  ];
  for (final (name, size, ref) in shots) {
    testWidgets(name, (tester) async {
      await loadFonts();
      useSize(tester, size);
      // The portraits frame themselves once measured; measure before the
      // window asks, so that the picture has them.
      await tester.runAsync(() async {
        for (final t in UnitCatalog.units) {
          await CodexFrames.measure(unit: t);
        }
        for (final t in BuildingType.values) {
          await CodexFrames.measure(building: t);
        }
      });
      await tester.pumpWidget(shootable(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: HudStyle.theme(ThemeData(fontFamily: 'Roboto')),
        // The window over a plain ground, as over the map.
        home: ColoredBox(
          color: const Color(0xFF34482F),
          child: CodexWindow(state: eraWorld(), initial: ref),
        ),
      )));
      await settle(tester, frames: 3);
      await shoot(tester, name);
    }, skip: !_enabled);
  }
}
