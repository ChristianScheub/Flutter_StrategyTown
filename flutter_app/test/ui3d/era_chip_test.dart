// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart' show ResourceIcon;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  final calls = <String>[];
  setUp(calls.clear);

  Future<void> open(WidgetTester tester, GameState state, Size size, {bool diplomacy = true, int? reports}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(child: MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
          body: GameHud3D(
            moreMenu: MoreMenuData(
              onAction: calls.add,
              map3d: true,
              canLeaveToMenu: true,
              autopilotLabel: 'Manual',
              defenseView: false,
              onDefenseView: () => calls.add('defence'),
              onWorldMap: () => calls.add('world'),
              onJumpToFirstCity: () => calls.add('city'),
              onJumpToSettler: () => calls.add('settler'),
              onJumpToEnemyHQ: () => calls.add('rival'),
              onReport: reports == null ? null : () => calls.add('report'),
              reportCount: reports,
              onNeeds: () => calls.add('needs'),
              needs: 0,
              onMastery: () => calls.add('mastery'),
            ),
            gameState: state,
            selection: ResolvedSelection(Selection.none, state),
            map: const ColoredBox(color: Colors.green),
            actions: const SizedBox(),
            onEndTurn: () => calls.add('end'),
            onJumpToFirstCity: () {},
            onJumpToSettler: () {},
            onResearch: () => calls.add('research'),
            onSwitchPlayer: () {},
            onClearSelection: () {},
            onDiplomacy: diplomacy ? () => calls.add('diplomacy') : null,
            reportCount: reports,
            onReport: reports == null ? null : () => calls.add('report'),
          ),
        ),
      ),
    )));
    await tester.pumpAndSettle();
  }

  GameState researching() {
    final s = eraWorld(research: {'h': upToEra(2), 'a': upToEra(3), 'b': upToEra(1)});
    final uni = s.buildings.firstWhere((b) => b.type == BuildingType.university);
    return s.copyWith(research: {
      ...s.research,
      'h': s.researchOf('h').copyWith(active: {uni.id: const ActiveResearch('gunpowder', 3)}),
    });
  }

  testWidgets('one chip shows the era and the research; the round chip is gone', (tester) async {
    await open(tester, researching(), const Size(844, 390));
    // The era numeral (III: all of era II is researched), what is researched and how long it takes.
    expect(find.byKey(const ValueKey('eraBadge-III')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('eraChipTitle'))).data, 'Gunpowder');
    expect(tester.widget<Text>(find.byKey(const ValueKey('eraChipSub'))).data, '3 R left');
    expect(find.byKey(const ValueKey('researchProgress')), findsOneWidget);
    // The round is on the end turn button only.
    expect(find.text('Round 7'), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_bottom), findsNothing);
    // A tap on the chip opens the research tree.
    await tester.tap(find.byKey(const ValueKey('researchButton')));
    expect(calls, ['research']);
  });

  testWidgets('without research the chip says so and the era name stands under it', (tester) async {
    await open(tester, eraWorld(), const Size(844, 390));
    expect(tester.widget<Text>(find.byKey(const ValueKey('eraChipTitle'))).data, 'Choose research');
    expect(tester.widget<Text>(find.byKey(const ValueKey('eraChipSub'))).data, 'Gunpowder Age');
    expect(find.byKey(const ValueKey('researchProgress')), findsNothing);
  });

  testWidgets('the arrow opens the comparison with the rivals, 44 x 44, and a tap beside closes it', (tester) async {
    await open(tester, researching(), const Size(844, 390));
    final arrow = find.byKey(const ValueKey('eraCompare'));
    expect(tester.getSize(arrow).width, greaterThanOrEqualTo(HudStyle.touch));
    expect(tester.getSize(arrow).height, greaterThanOrEqualTo(HudStyle.touch));
    expect(find.byKey(const ValueKey('eraComparison')), findsNothing);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('eraComparison')), findsOneWidget);
    // You, and every rival with era and technologies.
    for (final id in ['h', 'a', 'b', 'c']) {
      expect(find.byKey(ValueKey('eraRow-$id')), findsOneWidget, reason: id);
    }
    expect(find.text('Gunpowder Age'), findsWidgets);
    expect(find.textContaining('technologies'), findsWidgets);
    // The close button is a finger high.
    expect(tester.getSize(find.byKey(const ValueKey('eraCompareClose'))).shortestSide, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tapAt(const Offset(10, 200));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('eraComparison')), findsNothing);
  });

  testWidgets('with fog of war the comparison shows only the rivals that are seen', (tester) async {
    final s = eraWorld(research: {'a': upToEra(4)}, fog: true);
    await open(tester, s, const Size(844, 390));
    await tester.tap(find.byKey(const ValueKey('eraCompare')));
    await tester.pumpAndSettle();
    expect(find.text('Not seen: no information'), findsNWidgets(3));
    expect(find.descendant(of: find.byKey(const ValueKey('eraComparison')), matching: find.textContaining('Rival 1')), findsOneWidget, reason: 'the name only');
    expect(find.textContaining('Industrialisation'), findsNothing, reason: 'its era is not told');
    expect(find.textContaining('only see the research of rivals'), findsOneWidget);
  });

  testWidgets('the players list carries the era marks of the player and the rivals', (tester) async {
    await open(tester, eraWorld(research: {'a': upToEra(3)}), const Size(844, 390));
    expect(find.byKey(const ValueKey('eraMark-h')), findsOneWidget);
    expect(find.byKey(const ValueKey('eraMark-a')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('eraMark-a')), matching: find.text('IV')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('eraMark-h')), matching: find.text('III')), findsOneWidget);
  });

  testWidgets('with fog of war the list shows no era mark of a rival out of sight', (tester) async {
    await open(tester, eraWorld(research: {'a': upToEra(3)}, fog: true), const Size(844, 390));
    expect(find.byKey(const ValueKey('eraMark-h')), findsOneWidget);
    expect(find.byKey(const ValueKey('eraMark-a')), findsNothing);
  });

  testWidgets('held upright: the four resources stay in view, the chip has no arrow, diplomacy is a door in the bar', (tester) async {
    const size = Size(390, 844);
    await open(tester, researching(), size);
    expect(tester.takeException(), isNull);
    final icons = find.byType(ResourceIcon);
    expect(icons, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      final r = tester.getRect(icons.at(i));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(size.width), reason: 'resource $i');
    }
    // The chip and the resources do not overlap.
    final chip = tester.getRect(find.byKey(const ValueKey('eraChip')));
    expect(tester.getRect(icons.at(3)).right, lessThan(chip.left));
    expect(chip.height, greaterThanOrEqualTo(HudStyle.touch));
    expect(tester.getSize(find.byKey(const ValueKey('eraCompare'))).shortestSide, greaterThanOrEqualTo(HudStyle.touch));
    // The long press on the chip and the list's button reach the comparison.
    await tester.longPress(find.byKey(const ValueKey('researchButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('eraComparison')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraCompareClose')));
    await tester.pumpAndSettle();
    // Diplomacy: a door in the bar at the bottom, 44 high, not in the top bar.
    final button = find.byKey(const ValueKey('diplomacyButton'));
    expect(button, findsOneWidget);
    expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(HudStyle.touch));
    expect(tester.getRect(button).bottom, greaterThan(size.height - HudBar.height - 4));
    await tester.tap(button);
    expect(calls, ['diplomacy']);
  });

  testWidgets('the diplomacy button says how many offers wait', (tester) async {
    var s = eraWorld();
    s = s.copyWith(diplomacy: s.diplomacy.copyWith(proposals: [Proposal('a', 'h', ProposalKind.pact, s.turn)]));
    await open(tester, s, const Size(390, 844));
    expect(find.descendant(of: find.byKey(const ValueKey('diplomacyBadge')), matching: find.text('1')), findsOneWidget);
  });

  testWidgets('wide: diplomacy is a door in the bar, not a chip in the top bar', (tester) async {
    await open(tester, eraWorld(), const Size(844, 390));
    expect(find.byKey(const ValueKey('diplomacyButton')), findsOneWidget);
    expect(find.byIcon(Icons.handshake), findsNothing);
  });

  testWidgets('wide: the round report is a tile in More', (tester) async {
    await open(tester, eraWorld(), const Size(844, 390), reports: 3);
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('more-report')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('more-report')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('more-report')));
    await tester.pumpAndSettle();
    expect(calls, ['report']);
  });
  testWidgets('upright: the bar has Empire, Research, Diplomacy and More in one row, 44 high, with counts', (tester) async {
    await open(tester, eraWorld(), const Size(390, 844), reports: 3);
    final keys = ['barEmpire', 'researchColumnButton', 'diplomacyButton', 'barMore'];
    final tops = <double>[];
    for (final k in keys) {
      final f = find.byKey(ValueKey(k));
      expect(f, findsOneWidget, reason: k);
      expect(tester.getSize(f).shortestSide, greaterThanOrEqualTo(HudStyle.touch), reason: k);
      tops.add(tester.getRect(f).top);
    }
    expect(tops.toSet().length, 1, reason: 'one row');
    // The report count stands on the More door.
    expect(find.text('3'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('researchColumnButton')));
    expect(calls, ['research']);
  });
  testWidgets('the comparison has a ? for the words', (tester) async {
    await open(tester, eraWorld(), const Size(844, 390));
    await tester.tap(find.byKey(const ValueKey('eraCompare')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('eraHelpButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('eraHelp')), findsOneWidget);
    expect(find.textContaining('Five eras'), findsOneWidget);
  });
}
