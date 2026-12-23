@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'shot_tools.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

const _types = [
  UnitType.settler, UnitType.farmer, UnitType.lumberjack, UnitType.miner, UnitType.commander,
  UnitType.archer, UnitType.soldierTroop, UnitType.mercenary, UnitType.musketeer, UnitType.paratrooper,
  UnitType.architect, UnitType.cannon, UnitType.ram, UnitType.pikeman, UnitType.tank,
];

/// A sheet of the workers, early troops, cannon and ram, with a pikeman and a tank to compare: large, and at
/// about 100 pixels with the size of the HUD's buttons.
void main() {
  for (final (name, size, cell, big, small) in [
    ('large', const Size(1280, 800), 250.0, 200.0, 0.0),
    ('small', desktop, 180.0, 100.0, 36.0),
  ]) {
    testWidgets('civil units $name', (tester) async {
      await loadFonts();
      useSize(tester, size);
      await tester.pumpWidget(shootable(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: const Color(0xFF86A95B),
          child: Center(
            child: Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 6, children: [
              for (final t in _types)
                SizedBox(
                  width: cell,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ModelIcon.unit(t, size: big),
                    if (small > 0) ModelIcon.unit(t, size: small),
                    Text(t.name,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.black, decoration: TextDecoration.none, fontFamily: 'Roboto')),
                  ]),
                ),
            ]),
          ),
        ),
      )));
      await settle(tester, frames: 3);
      await shoot(tester, 'civil-units-$name');
    }, skip: !_enabled);
  }
}
