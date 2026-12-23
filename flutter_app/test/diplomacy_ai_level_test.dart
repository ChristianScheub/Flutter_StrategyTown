// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/widgets/ai_level_label.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  GameState start(Map<String, String> levels) => GameState(
        map: TileMap(),
        units: [
          UnitFactory.createUnit(UnitType.knight, const Position(x: 2, y: 2), ownerID: 'player'),
          UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
        ],
        buildings: const [],
        resources: ResourcesCollection.initial(),
        cameraPosition: const Position(x: 0, y: 0),
        turn: 3,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
      ).copyWith(aiLevels: levels);

  Future<void> open(WidgetTester tester, GameState state, Widget Function(BuildContext) screen) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Scaffold(body: Builder(builder: screen))),
    ));
    await tester.pumpAndSettle();
  }

  /// Opens the diplomacy view over a game in which `ai_player` has the given levels.
  Future<void> openDiplomacy(WidgetTester tester, Map<String, String> levels) async {
    await open(
      tester,
      start(levels),
      (context) => Center(child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open'))),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the diplomacy view shows the level of a computer player', (tester) async {
    await openDiplomacy(tester, {'ai_player': AiDifficulty.veryEasy.name});
    expect(find.text('AI: ${AiDifficulty.veryEasy.label}'), findsOneWidget);
    expect(find.byKey(const ValueKey('ai-level-player')), findsNothing);
  });

  testWidgets('a coalition against you stands at the top of the diplomacy view', (tester) async {
    final state = start(const {});
    final pledged = state.copyWith(
        diplomacy: state.diplomacy.copyWith(pledges: [const CoalitionPledge('ai_player', 'player', 3)]));
    await open(
      tester,
      pledged,
      (context) => Center(child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open'))),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final name = pledged.playerManager.getPlayer('ai_player')!.name;
    expect(find.byKey(const ValueKey('coalition-player')), findsOneWidget);
    expect(find.text('Coalition against you: $name · war may follow from round 8'), findsOneWidget);
  });

  testWidgets('without a saved level the controller\'s level is shown', (tester) async {
    await openDiplomacy(tester, const {});
    expect(find.byKey(const ValueKey('ai-level-ai_player')), findsOneWidget);
    expect(find.textContaining('AI: '), findsOneWidget);
  });

  test('every level reads as a kind of player without a doubled word', () {
    expect(AiLevelLabel.kind(AiDifficulty.hard), 'Adaptive AI');
    expect(AiLevelLabel.kind(AiDifficulty.veryEasy), 'Very easy AI');
    expect(AiLevelLabel.kind(AiDifficulty.hardRules), 'Hard AI');
    for (final level in AiDifficulty.values) {
      expect(AiLevelLabel.kind(level), isNot(contains('AI AI')), reason: level.name);
      expect(AiLevelLabel.kind(level), endsWith('AI'), reason: level.name);
    }
  });

  testWidgets('the chip of the Adaptive AI does not say "AI: Adaptive AI"', (tester) async {
    await openDiplomacy(tester, {'ai_player': AiDifficulty.hard.name});
    expect(find.text('Adaptive AI'), findsOneWidget);
    expect(find.textContaining('AI: '), findsNothing);
  });
}
