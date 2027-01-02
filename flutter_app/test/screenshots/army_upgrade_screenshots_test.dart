@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/army/army_overview.dart';
import 'package:flutter_city_frontend/ui3d/army/army_sheet.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../ui3d/upgrade_world.dart';
import 'shot_tools.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

/// The army overview with old units that can be upgraded: all of one kind, and some of the other.
void main() {
  for (final (name, size, scale) in const [
    ('losses-p360x2', Size(360, 640), 2.0),
    ('losses-l800', Size(800, 330), 1.0),
    ('p390', Size(390, 844), 1.0),
    ('p360', Size(360, 640), 1.0),
    ('p360x2', Size(360, 640), 2.0),
    ('l844', Size(844, 390), 1.0),
    ('l800', Size(800, 330), 1.0),
    ('l800x13', Size(800, 330), 1.3),
  ]) {
    testWidgets(name, (tester) async {
      await loadFonts();
      useSize(tester, size);
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      var world = name.startsWith('losses') ? lossesWorld() : upgradeWorld();
      await tester.pumpWidget(shootable(MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        theme: HudStyle.theme(ThemeData(fontFamily: 'Roboto', fontFamilyFallback: const ['DejaVuSans'])),
        home: ColoredBox(
          color: const Color(0xFF34482F),
          // (the texts of the overview are made with the language at hand)
          child: StatefulBuilder(builder: (context, update) => Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              type: MaterialType.transparency,
              child: ArmyOverviewSheet(
                overview: ArmyOverview.of(world),
                round: 3,
                marches: const [],
                harvest: const {},
                walls: const [],
                sentToBuild: 0,
                reminders: const ArmyReminders(),
                onReminders: (_) {},
                onNeed: (_) {},
                onPlace: (_) {},
                onSendPlace: (_) {},
                onMarch: (_) {},
                onCancelMarch: (_) {},
                onCancelAllMarches: () {},
                onStopHarvest: (_) {},
                onStopWall: (_) {},
                onUpgrade: (n) {
                  for (final id in n.unitIds) {
                    world = UnitUpgradeRules.upgrade(world, 'player', id).state;
                  }
                  update(() {});
                  return n.unitIds.length;
                },
                onEndTurn: () {},
                onClose: () {},
              ),
            ),
          )),
        ),
      )));
      await settle(tester, frames: 3);
      final losses = name.startsWith('losses');
      final row = find.byKey(ValueKey(losses ? 'upgrade-1' : 'need-1'));
      // (before the change there was no such row)
      if (row.evaluate().isNotEmpty) await Scrollable.ensureVisible(tester.element(row), alignment: losses ? 1.0 : 0.0);
      await settle(tester, frames: 3);
      await shoot(tester, 'army-upgrade/$name', ratio: 2);
      if (name != 'p390') return;
      await tester.tap(find.byKey(const ValueKey('upgrade-1')));
      await settle(tester, frames: 3);
      await shoot(tester, 'army-upgrade/$name-done', ratio: 2);
      await tester.pump(const Duration(seconds: 1));
    }, skip: !_enabled);
  }
}
