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
    // The start pages as from the start screen, without a game.
    ('codex-start-desktop', desktop, const CodexRef(CodexTab.start, 'welcome')),
    ('codex-start-phone', phone, const CodexRef(CodexTab.start, 'firstRounds')),
    ('codex-units-desktop', desktop, CodexRef.unit(UnitType.cannon)),
    ('codex-units-phone', phone, CodexRef.unit(UnitType.settler)),
    ('codex-unit-page-phone', phone, CodexRef.unit(UnitType.cannon)),
    ('codex-buildings-desktop', desktop, CodexRef.building(BuildingType.barracks)),
    ('codex-rules-desktop', desktop, const CodexRef.rule('combat')),
    ('codex-scenarios-desktop', desktop, const CodexRef.scenario('europe_2020')),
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
          child: CodexWindow(state: ref?.tab == CodexTab.start ? null : eraWorld(), initial: ref),
        ),
      )));
      await settle(tester, frames: 3);
      await shoot(tester, name);
    }, skip: !_enabled);
  }
}
