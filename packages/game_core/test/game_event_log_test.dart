import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

void main() {
  test('the event log keeps its latest 20000 entries in order, oldest first', () {
    final log = GameEventLog.entries;
    log.clear();
    for (var i = 0; i < 20005; i++) {
      log.add('e$i');
    }
    expect(log.length, 20000);
    expect(log.first, 'e5');
    expect(log.last, 'e20004');
    expect(log[123], 'e128');
    expect(log.skip(19998).toList(), ['e20003', 'e20004']);
    expect(log.where((e) => e.endsWith('0000')).toList(), ['e10000', 'e20000']);
    log.removeAt(0);
    expect(log.first, 'e6');
    expect(log.length, 19999);
    log.add('next');
    expect(log.length, 20000);
    expect(log.first, 'e6');
    log.add('after');
    expect(log.first, 'e7');
    expect(log.last, 'after');
    log.clear();
    expect(log, isEmpty);
    log.add('a');
    expect(log.toList(), ['a']);
    log.clear();
  });

  group('hunger in the log', () {
    GameState starving() {
      final weak = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 0, y: 0), ownerID: 'player');
      final soldier = weak.copyWith(combatCapability: weak.combatCapability!.copyWith(currentHealth: 1));
      final strong = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 1, y: 0), ownerID: 'player');
      var s = GameState.empty().copyWith(
          playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player', units: [soldier, strong]);
      final res = s.getPlayerResources('player');
      s = s.updatePlayerResources('player', res.subtract(ResourceType.food, res.getAmount(ResourceType.food)));
      return s;
    }

    tearDown(() {
      GameEventLog.enabled = false;
      GameEventLog.echo = true;
      GameEventLog.entries.clear();
    });

    test('a unit that deserts for want of food is STARVED, not KILLED; the state does not change', () {
      final start = starving();
      GameEventLog.enabled = false;
      final quiet = TurnService.finishRound(start);
      GameEventLog.enabled = true;
      GameEventLog.echo = false;
      GameEventLog.entries.clear();
      final logged = TurnService.finishRound(start);
      expect(logged.toJson(), quiet.toJson());
      expect(logged.units.length, 1, reason: 'the weak soldier deserted');
      final lines = GameEventLog.entries.toList();
      expect(lines.where((l) => l.contains('STARVED soldierTroop')), hasLength(1));
      expect(lines.any((l) => l.contains('KILLED')), isFalse);
      expect(UpkeepRules.deserterLog, isNull, reason: 'the collector is not left on');
    });

    test('a kill by a tower stays a KILLED line', () {
      final unit = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 0, y: 0), ownerID: 'player');
      final before = GameState.empty().copyWith(units: [unit]);
      final lines = GameEventLog.describeChanges(before, before.copyWith(units: []), actor: 'tower ai L1');
      expect(lines.single, startsWith('  KILLED soldierTroop'));
      final starved = GameEventLog.describeChanges(before, before.copyWith(units: []), actor: 'x', starved: {unit.id});
      expect(starved.single, startsWith('  STARVED soldierTroop'));
    });
  });
}
