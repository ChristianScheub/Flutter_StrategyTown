// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// What stands under the top bar starts lower when the whose-turn chip needs two lines for a long name.
void main() {
  Future<double> drop(WidgetTester tester, String name, {double scale = 2, Size size = const Size(844, 390)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var players = const PlayerManager().addAIPlayer(name: name, id: 'a');
    final state = GameState.empty().copyWith(playerManager: players).switchToPlayer('a');
    late double result;
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: Builder(builder: (context) {
          result = GameHud3D.topDrop(context, state);
          return const SizedBox();
        })));
    return result;
  }

  testWidgets('a long name at large text moves it down, a short one or normal text does not', (tester) async {
    expect(await drop(tester, 'Friedrich der Große'), greaterThan(0));
    expect(await drop(tester, 'Leo'), 0);
    expect(await drop(tester, 'Friedrich der Große', scale: 1), 0);
    expect(await drop(tester, 'Friedrich der Große', size: const Size(390, 844)), 0, reason: 'upright shows no name');
  });
}
