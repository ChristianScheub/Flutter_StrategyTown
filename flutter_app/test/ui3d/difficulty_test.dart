// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/difficulty_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  Future<List<AiDifficulty>> open(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final picked = <AiDifficulty>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Difficulty3D.show(context, current: AiDifficulty.easy.name, onPick: picked.add),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('lists every level with big rows on a phone', (tester) async {
    await open(tester);
    expect(tester.takeException(), isNull);
    for (final level in AiDifficulty.values) {
      final row = find.byKey(ValueKey('difficulty:${level.name}'));
      expect(row, findsOneWidget);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(find.byKey(ValueKey('more:${level.name}'))).height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('a tap picks a level and closes', (tester) async {
    final picked = await open(tester);
    await tester.tap(find.byKey(ValueKey('difficulty:${AiDifficulty.medium.name}')));
    await tester.pumpAndSettle();
    expect(picked, [AiDifficulty.medium]);
    expect(find.byType(Difficulty3D), findsNothing);
  });

  testWidgets('the arrow opens the full description without picking', (tester) async {
    final picked = await open(tester);
    final row = find.byKey(ValueKey('difficulty:${AiDifficulty.medium.name}'));
    final before = tester.getSize(row).height;
    await tester.tap(find.byKey(ValueKey('more:${AiDifficulty.medium.name}')));
    await tester.pumpAndSettle();
    expect(picked, isEmpty);
    expect(tester.getSize(row).height, greaterThan(before));
    expect(tester.takeException(), isNull);
  });
}
