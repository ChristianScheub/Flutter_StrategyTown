// What the research screens ask for when research cannot start: both buildings when the player has neither a library
// nor a university, only the missing one otherwise.
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'era_world.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'mastery_coach_seen': true}));

  GameState without(Set<BuildingType> types) {
    final s = eraWorld();
    return s.copyWith(buildings: [
      for (final b in s.buildings)
        if (!(b.ownerID == 'h' && types.contains(b.type))) b
    ]);
  }

  Future<void> open(WidgetTester tester, GameState state, Size size, {TechTreeTab tab = TechTreeTab.research}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: TechTree3D(tab: tab))));
    await tester.pumpAndSettle();
  }

  const portrait = Size(390, 844), desktop = Size(1440, 900);
  const both = {BuildingType.library, BuildingType.university};

  testWidgets('neither building: the tree and its banner name both', (tester) async {
    await open(tester, without(both), desktop);
    expect(find.textContaining('Build a Library and a University', findRichText: true), findsOneWidget);
    expect(find.text('Needs library + university'), findsWidgets);
    expect(find.text('Needs a library'), findsNothing);
  });

  testWidgets('only the library is missing: the texts name only it', (tester) async {
    await open(tester, without({BuildingType.library}), desktop);
    expect(find.textContaining('and a University', findRichText: true), findsNothing);
    expect(find.text('Needs a library'), findsWidgets);
  });

  testWidgets('neither building: the phone list names both', (tester) async {
    await open(tester, without(both), portrait);
    expect(find.text('build a library and a university first'), findsWidgets);
  });

  testWidgets('neither building: the mastery rows name both', (tester) async {
    await open(tester, without(both), portrait, tab: TechTreeTab.mastery);
    expect(find.text('Needs library + university'), findsWidgets);
    expect(find.text('Needs a library'), findsNothing);
  });
}
