import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'package:game_ai/internals.dart';

/// No unit of Genghis Khan's chapter appears from nowhere, and the troops that wait do not let themselves be shot.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  final chapter = Campaign.chapters.firstWhere((c) => c.id == 'genghis');

  test('every arrival is given notice, or is the unit that waits on the map', () {
    for (final m in chapter.missions) {
      final o = m.objectives!;
      for (final trigger in o.allTriggers) {
        for (final spawn in trigger.then.whereType<Spawn>()) {
          if (trigger.warning >= 2) continue;
          for (final (type, x, y) in spawn.units) {
            expect(o.waiting.any((w) => w.trigger == trigger.id && w.type == type && w.x == x && w.y == y), isTrue,
                reason: '${m.id} ${trigger.id}');
          }
        }
      }
    }
  });

  for (final (id, side, fired) in const [
    // The ambush holds until it is hit: the trigger is the end of that order.
    ('genghis_02', 'ambush', 'until:ambushStays'),
  ]) {
    test('$id: the waiting $side rides as soon as one of them is wounded', () {
      final bot = Bot(id);
      final ids = bot.state.scenario!.objectives!.tags[side]!.toSet();
      bot.play((_) {}, rounds: 1);
      expect(bot.state.scenario!.objectives!.fired, isNot(contains(fired)));
      // An archer shoots at one of them from as far as the bow reaches.
      final archer = bot.mine().firstWhere((u) => u.type == UnitType.archer);
      var shot = false;
      for (final target in [for (final u in bot.state.units) if (ids.contains(u.id)) u]) {
        for (final (dx, dy) in const [(-3, 0), (3, 0), (0, -3), (0, 3), (-2, 0), (2, 0), (0, -2), (0, 2)]) {
          final from = Position(x: target.position.x + dx, y: target.position.y + dy);
          if (shot || !bot.state.map.getTile(from).isWalkable || bot.state.units.any((u) => u.position == from)) continue;
          final kept = bot.state;
          bot.state = kept.copyWith(units: [for (final u in kept.units) u.id == archer.id ? u.copyWith(position: from) : u]);
          shot = bot.run(Attack(bot.me, archer.id, target.position));
          if (!shot) bot.state = kept;
        }
      }
      expect(shot, isTrue);
      final before = {for (final u in bot.state.units) if (ids.contains(u.id)) u.id: u.position};
      bot.play((_) {}, rounds: 2);
      expect(bot.state.scenario!.objectives!.fired, contains(fired));
      expect(bot.state.units.any((u) => before[u.id] != null && before[u.id] != u.position), isTrue);
    });
  }

  test('riders who come later are not on the map at the start', () {
    for (final (id, side) in const [('genghis_01', 'hunt'), ('genghis_09', 'gate')]) {
      final bot = Bot(id);
      final progress = bot.state.scenario!.objectives!;
      expect(progress.tags[side] ?? const <String>[], isEmpty, reason: id);
      expect(progress.fired, isEmpty);
      expect(
          ObjectiveLibrary.of(id).allTriggers.any((t) => t.warning >= 2 && t.then.whereType<Spawn>().any((s) => s.side == side)),
          isTrue,
          reason: id);
    }
  });

  // A game saved while the riders still stood on the map from the start.
  for (final (id, side, spawn) in const [
    ('genghis_01', 'hunt', Spawn('hunt', [(UnitType.rider, 1, 7), (UnitType.rider, 2, 7)], tag: 'hunt')),
    ('genghis_09', 'gate', Spawn('gate', [(UnitType.rider, 26, 1), (UnitType.rider, 27, 1)], tag: 'gate')),
  ]) {
    test('$id: a saved game with the $side already there gets no second band, and they wait as before', () {
      final bot = Bot(id);
      bot.state = spawn.apply(ObjectiveView(bot.state, bot.state.scenario!.objectives!, 1));
      Set<(String, Position)> riders() {
        final ids = bot.state.scenario!.objectives!.tags[side]!.toSet();
        return {for (final u in bot.state.units) if (ids.contains(u.id)) (u.id, u.position)};
      }

      final old = riders();
      expect(old, hasLength(2));
      bot.play((_) {}, rounds: 1);
      expect(riders(), old, reason: 'they wait');
      // In the stage in which the riders of a new game are announced.
      final progress = bot.state.scenario!.objectives!;
      bot.state = bot.state.copyWith(scenario: bot.state.scenario!.withObjectives(progress.copyWith(stage: side == 'hunt' ? 'home' : 'city')));
      bot.play((_) {}, rounds: 4);
      expect(bot.state.scenario!.objectives!.fired, isNot(contains('riders')));
      expect(bot.state.scenario!.objectives!.tags[side], hasLength(2), reason: 'no second band');

      // Nor when all of the old riders have fallen.
      final ids = bot.state.scenario!.objectives!.tags[side]!.toSet();
      bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) if (!ids.contains(u.id)) u]);
      bot.play((_) {}, rounds: 4);
      expect(bot.state.scenario!.objectives!.tags[side], hasLength(2), reason: 'no second band after the old one fell');
    });
  }
}
