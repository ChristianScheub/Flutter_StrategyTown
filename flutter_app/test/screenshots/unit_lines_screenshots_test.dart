@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_art.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../ui3d/era_world.dart';
import 'shot_tools.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

/// The upgrade path of a unit in the encyclopedia: with what becomes it, and with a line that needs a second row.
void main() {
  for (final (name, size, scale, unit) in [
    for (final unit in [UnitType.musketeer, UnitType.tank, UnitType.rider]) ...[
      ('${unit.name}-de-p390', const Size(390, 844), 1.0, unit),
      ('${unit.name}-de-p360x2', const Size(360, 640), 2.0, unit),
      ('${unit.name}-de-l844', const Size(844, 390), 1.0, unit),
      ('${unit.name}-de-l800', const Size(800, 330), 1.0, unit),
    ],
  ]) {
    testWidgets(name, (tester) async {
      await loadFonts();
      useSize(tester, size);
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.runAsync(() async {
        for (final t in UnitCatalog.units) {
          await CodexFrames.measure(unit: t);
        }
      });
      await tester.pumpWidget(shootable(MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        theme: HudStyle.theme(ThemeData(fontFamily: 'Roboto')),
        home: ColoredBox(
            color: const Color(0xFF34482F),
            child: CodexWindow(state: eraWorld(), initial: CodexRef.unit(unit))),
      )));
      await settle(tester, frames: 3);
      final path = find.text('AUFWERTUNGSPFAD');
      await Scrollable.ensureVisible(tester.element(path.first), alignment: 0.05);
      await settle(tester, frames: 3);
      await shoot(tester, 'unit-lines/$name', ratio: 2);
    }, skip: !_enabled);
  }
}
