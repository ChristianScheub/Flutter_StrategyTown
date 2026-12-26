// The rider to Grouchy in the act panel: asked for with a way to the mill, ticked off once it is there.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/act_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/napoleon/n10.dart';

import 'waterloo_world.dart';

void main() {
  testWidgets('the hint leads to the mill and ticks off the ride', (tester) async {
    await tester.runAsync(AppTexts.load);
    registerWaterloo();
    final start = ScenarioStart.build(napoleonWaterloo.resolve(const GameSetup()), worldSeed: 1).state;
    final progress = start.scenario!.objectives!;
    final centre = start.copyWith(scenario: start.scenario!.withObjectives(progress.copyWith(stage: 'centre')));
    Position? looked;
    Widget panel(GameState state) => MaterialApp(
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: Scaffold(body: ActPanel(state: state, onLookAt: (p) => looked = p)));
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(panel(centre));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('act-hint-grouchy'));
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.tap(row);
    expect(looked, const Position(x: 45, y: 17));

    final through = centre.copyWith(
        scenario: centre.scenario!.withObjectives(centre.scenario!.objectives!.copyWith(fired: {'grouchy'})));
    await tester.pumpWidget(panel(through));
    await tester.pumpAndSettle();
    expect(find.text('The rider is through.'), findsOneWidget);
  });
}
