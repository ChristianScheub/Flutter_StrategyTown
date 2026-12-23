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

/// The building, research and scenario pages of the encyclopedia.
void main() {
  final shots = <(String, Size, CodexRef, double)>[
    ('codex-barracks-desktop', desktop, CodexRef.building(BuildingType.barracks), 0),
    ('codex-barracks-phone', phone, CodexRef.building(BuildingType.barracks), 0),
    ('codex-barracks-phone-2', phone, CodexRef.building(BuildingType.barracks), 600),
    ('codex-mill-phone', phone, CodexRef.building(BuildingType.mill), 0),
    ('codex-research-desktop', desktop, const CodexRef.tech('artillery'), 0),
    ('codex-research-phone', phone, const CodexRef.tech('bronze_weapons'), 0),
    ('codex-scenario-desktop', desktop, const CodexRef.scenario('europe_medieval'), 0),
    ('codex-scenario-desktop-2', desktop, const CodexRef.scenario('europe_medieval'), 600),
    ('codex-scenario-phone', phone, const CodexRef.scenario('europe_medieval'), 0),
    ('codex-scenario-2020-phone', phone, const CodexRef.scenario('europe_2020'), 0),
  ];
  for (final (name, size, ref, scroll) in shots) {
    testWidgets(name, (tester) async {
      await loadFonts();
      useSize(tester, size);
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
        home: ColoredBox(color: const Color(0xFF34482F), child: CodexWindow(state: eraWorld(), initial: ref)),
      )));
      await settle(tester, frames: 3);
      if (scroll > 0) {
        await tester.drag(find.byKey(ValueKey('codex-page-$ref')), Offset(0, -scroll));
        await settle(tester, frames: 3);
      }
      await shoot(tester, name);
    }, skip: !_enabled);
  }
}
