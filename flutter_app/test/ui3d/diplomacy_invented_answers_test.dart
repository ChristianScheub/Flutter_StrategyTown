// The diplomacy window asks one place what the computer players would say (`computerPlayersProvider`). Here that place
// makes its answers up, so the window is drawn without any computer player thinking.
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/computer_players.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../diplomacy_window.dart';

class _Invented implements AiInsight {
  final asked = <ProposalKind>{};

  @override
  AiDifficulty levelOf(GameState state, String playerId) => AiDifficulty.medium;

  @override
  DiplomacyMemory memoryOf(GameState state, String playerId) => DiplomacyMemory.none;

  @override
  AiForecast forecast(GameState state, String ai, String from, ProposalKind kind, {DealTerms? terms}) {
    asked.add(kind);
    return const AiForecast(DiplomacyAnswer(yes: false, why: 'Because the test says so.'));
  }

  @override
  ({TextRef ref, String text}) say(GameState state, String ai, SayOccasion occasion) =>
      (ref: const TextRef('test:none'), text: 'Invented.');
}

void main() {
  testWidgets('the window shows what it is told, without a computer player', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final invented = _Invented();
    final container = ProviderContainer(overrides: [computerPlayersProvider.overrideWithValue(invented)]);
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(GameState(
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
        ));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await unfold(tester, 'ai_player');
    expect(invented.asked, isNotEmpty);
    expect(find.textContaining('Because the test says so.'), findsWidgets);
    expect(find.textContaining('Keeps no opinions'), findsWidgets, reason: 'what it was told the level remembers');
  });
}
