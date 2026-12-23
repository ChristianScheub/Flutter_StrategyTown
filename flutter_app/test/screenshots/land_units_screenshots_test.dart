@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'shot_tools.dart';

const _types = [
  UnitType.lightTank, UnitType.tank, UnitType.heavyTank, UnitType.mainBattleTank, UnitType.tankDestroyer,
  UnitType.selfPropelledGun, UnitType.mechanizedInfantry, UnitType.motorizedInfantry, UnitType.armouredCar,
  UnitType.samLauncher, UnitType.rocketLauncher, UnitType.mobileFlak, UnitType.mobileRadar, UnitType.howitzer,
  UnitType.antiTankGun, UnitType.gasArtillery, UnitType.catapult, UnitType.warElephant, UnitType.machineGunTeam,
  UnitType.pikeman, UnitType.legionary, UnitType.partisan, UnitType.specialForces, UnitType.marines, UnitType.spy,
];

/// A sheet of the land units with a drawing of their own: large, and in the
/// size of the HUD's buttons (which is about that of the map zoomed out).
const _enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  for (final (name, size, big, small) in [('desktop', desktop, 104.0, 30.0), ('phone', phone, 64.0, 30.0), ('large', Size(1280, 1160), 190.0, 30.0)]) {
    testWidgets('land units $name', (tester) async {
      await loadFonts();
      useSize(tester, size);
      await tester.pumpWidget(shootable(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ColoredBox(
          color: const Color(0xFF86A95B),
          child: Center(
            child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 4, children: [
              for (final t in _types)
                SizedBox(
                  width: switch (name) { 'desktop' => big + 60, 'large' => big + 18, _ => big + 6 },
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ModelIcon.unit(t, size: big),
                    if (name != 'large')
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      ModelIcon.unit(t, size: small),
                      if (name == 'desktop') ModelIcon.unit(t, size: 26, owner: const Color(0xFFE5484D)),
                    ]),
                    const SizedBox(height: 7),
                    Text(t.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 10, color: Colors.black, decoration: TextDecoration.none, fontFamily: 'Roboto')),
                  ]),
                ),
            ]),
          ),
        ),
      )));
      await settle(tester, frames: 3);
      await shoot(tester, 'land-units-$name');
    }, skip: !_enabled);
  }
}
