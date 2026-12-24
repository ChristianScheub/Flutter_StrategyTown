import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// 'player' has a city, 'ai_player' only soldiers and a barracks.
GameState world({List<Unit> extraUnits = const [], List<Building> extraBuildings = const []}) {
  return GameState.empty().copyWith(
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    turn: 5,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'player'),
      Building.create(BuildingType.barracks, pos(20, 0), ownerID: 'ai_player'),
      ...extraBuildings,
    ],
    units: [
      UnitFactory.createUnit(UnitType.soldierTroop, pos(18, 0), ownerID: 'ai_player'),
      UnitFactory.createUnit(UnitType.soldierTroop, pos(1, 0), ownerID: 'player'),
      ...extraUnits,
    ],
  );
}

GameState rounds(GameState s, int n) {
  for (var i = 0; i < n; i++) {
    s = s.nextTurn();
  }
  return s;
}

void main() {
  setUp(() => GameRng.seed(1));

  group('no city and no settler: fifteen rounds to take a city', () {
    const limit = GameState.homelessLimit;

    test('the count starts when the last city is gone and runs out after fifteen rounds', () {
      expect(limit, 15);
      var s = rounds(world(), 1);
      expect(s.roundsToTakeCity('ai_player'), limit);
      expect(s.isEliminated('ai_player'), isFalse, reason: 'it still has soldiers and a barracks');
      s = rounds(s, limit - 1);
      expect(s.roundsToTakeCity('ai_player'), 1);
      expect(s.isEliminated('ai_player'), isFalse);
      s = rounds(s, 1);
      expect(s.roundsToTakeCity('ai_player'), 0);
      expect(s.isEliminated('ai_player'), isTrue);
      expect(s.isGameOver, isTrue);
      expect(s.winnerId, 'player');
    });

    test('taking a city in time ends the count', () {
      var s = rounds(world(), 6);
      expect(s.roundsToTakeCity('ai_player'), limit - 5);
      // It takes a city over.
      final city = s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter);
      s = CombatRules.captureBuilding(s, city, 'ai_player');
      expect(s.roundsToTakeCity('ai_player'), isNull);
      s = rounds(s, 20);
      expect(s.isEliminated('ai_player'), isFalse);
      expect(s.homeless.containsKey('ai_player'), isFalse);
    });

    test('a settler keeps a player in the game, and the count starts again without it', () {
      final settler = UnitFactory.createUnit(UnitType.settler, pos(19, 0), ownerID: 'ai_player');
      var s = rounds(world(extraUnits: [settler]), 30);
      expect(s.isEliminated('ai_player'), isFalse);
      expect(s.roundsToTakeCity('ai_player'), isNull);
      s = s.copyWith(units: s.units.where((u) => u.id != settler.id).toList());
      s = rounds(s, 1);
      expect(s.roundsToTakeCity('ai_player'), limit);
    });

    test('the count is saved with the game and the eliminated player loses everything', () {
      var s = rounds(world(), 4);
      final loaded = GameState.fromJson(s.toJson());
      expect(loaded.roundsToTakeCity('ai_player'), s.roundsToTakeCity('ai_player'));
      s = rounds(s, limit - 3).withoutEliminatedAssets();
      expect(s.units.where((u) => u.ownerID == 'ai_player'), isEmpty);
      expect(s.buildings.where((b) => b.ownerID == 'ai_player'), isEmpty);
    });
  });
}
