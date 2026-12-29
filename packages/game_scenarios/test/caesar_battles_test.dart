import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

/// Pharsalus and Munda as great battles.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  const camps = {'caesar_07': Position(x: 35, y: 12), 'caesar_10': Position(x: 40, y: 15)};

  const ways = {
    'caesar_07': {
      'above': [Position(x: 24, y: 4), Position(x: 31, y: 5)],
      'below': [Position(x: 24, y: 18), Position(x: 31, y: 14), Position(x: 37, y: 17)],
      'behind the camp': [Position(x: 18, y: 22), Position(x: 34, y: 21), Position(x: 38, y: 17), Position(x: 38, y: 12)],
    },
    'caesar_10': {
      'above': [Position(x: 17, y: 9), Position(x: 24, y: 8), Position(x: 31, y: 3), Position(x: 37, y: 8)],
      'below': [Position(x: 17, y: 20), Position(x: 30, y: 22), Position(x: 37, y: 20)],
      'behind the camp': [
        Position(x: 16, y: 9),
        Position(x: 24, y: 8),
        Position(x: 31, y: 3),
        Position(x: 42, y: 8),
        Position(x: 40, y: 12),
      ],
    },
  };

  /// Won with the army as good as untouched.
  bool cheapWin(Bot bot) {
    final lost = bot.state.scenario!.objectives!.lost[bot.me] ?? const <String, int>{};
    return (bot.state.scenario!.objectives!.verdict?.won ?? false) && lost.values.fold(0, (a, b) => a + b) <= 8;
  }

  List<Unit> men(Bot bot) => [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];

  void marchAll(Bot bot, Position Function(Unit) to) {
    for (final u in men(bot)) {
      bot.march(u.id, to(u));
    }
    bot.strike();
  }

  Position nearest(Bot bot, Unit from, Position otherwise) {
    final foes = [
      for (final u in bot.state.units) if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
    ]..sort((a, b) => Bot.distance(a, from.position).compareTo(Bot.distance(b, from.position)));
    return foes.firstOrNull ?? otherwise;
  }

  for (final MapEntry(key: id, value: camp) in camps.entries) {
    group(id, () {
      final mission = Campaign.byId(id)!;

      test('flees once half of its fighters are gone', () {
        final state = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: 1).state;
        final battle = mission.objectives!.battle!;
        final tags = state.scenario!.objectives!.tags;
        expect([for (final g in battle.army) ...tags[g]!].length, battle.fleesBelow! * 2);
      });

      // Plain attacking costs the army: with or without shooting first, at the camp or at whoever is nearest.
      for (final (what, policy) in <(String, void Function(Bot))>[
        ('waiting and shooting', (bot) => bot.strike()),
        ('marching everybody at the camp', (bot) => marchAll(bot, (_) => camp)),
        ('shooting and then marching everybody at the camp', (bot) => marchAll(bot..strike(), (_) => camp)),
        ('always going for whoever is nearest', (bot) => marchAll(bot, (u) => nearest(bot, u, camp))),
        ('shooting and then going for whoever is nearest', (bot) => marchAll(bot..strike(), (u) => nearest(bot, u, camp))),
      ]) {
        test('is lost by $what', () {
          final bot = Bot(id);
          expect(bot.play(policy, rounds: 100)?.won, isFalse);
          // The army never fled: the defeat is not a flight followed by standing around.
          expect(bot.state.scenario!.objectives!.fired, isNot(contains('break')));
        });
      }

      // No cheap way round the army: above, below, behind the camp, at once or later.
      for (final MapEntry(key: way, value: points) in ways[id]!.entries) {
        for (final start in const [1, 8, 12, 18, 24]) {
          for (final everybody in const [false, true]) {
            test('keeps its general from ${everybody ? 'everybody' : 'riders and archers'} going $way from round $start', () {
              final bot = Bot(id);
              final general = bot.state.scenario!.objectives!.tags['general']!.single;
              final place = bot.unit(general)!.position;
              final reached = <String, int>{};
              bot.play((b) {
                if (b.state.turn < start) return b.strike();
                for (final u in men(b)) {
                  if (!everybody && u.type != UnitType.rider && u.type != UnitType.archer) continue;
                  var next = reached[u.id] ?? 0;
                  if (next < points.length && Bot.distance(u.position, points[next]) <= 3) next++;
                  reached[u.id] = next;
                  if (b.run(Attack(b.me, u.id, place))) continue;
                  b.march(u.id, next < points.length ? points[next] : place);
                }
                b.strike();
              }, rounds: 100);
              expect(cheapWin(bot), isFalse);
            });
          }
        }
      }

      // Sit out the first fight, perhaps walk the legionaries part of the way, have the archers pick off a few men, then
      // slip round with riders and archers only.
      if (id == 'caesar_07') {
        for (final (shot, wait) in const [(0, 10), (1, 10), (2, 10), (3, 10), (0, 20), (1, 22), (0, 24)]) {
          for (final MapEntry(key: way, value: points) in ways[id]!.entries) {
            test('is not won cheaply by waiting at x $wait, shooting $shot of the foot and going $way', () {
              final bot = Bot(id);
              final tags = bot.state.scenario!.objectives!.tags;
              final general = tags['general']!.single;
              final place = bot.unit(general)!.position;
              final foot = tags['foot']!.toSet();
              final reached = <String, int>{};
              bot.play((b) {
                b.strike();
                final party = [for (final u in men(b)) if (u.type == UnitType.rider || u.type == UnitType.archer) u];
                if (b.state.scenario!.objectives!.stage != 'camp') {
                  for (final u in men(b)) {
                    b.march(u.id, u.type == UnitType.legionary ? const Position(x: 10, y: 20) : const Position(x: 12, y: 20));
                  }
                } else if (wait > 10 && men(b).any((u) => u.type == UnitType.legionary && u.position.x < wait - 2)) {
                  for (final u in men(b)) {
                    if (u.type == UnitType.legionary) b.march(u.id, Position(x: wait, y: 20));
                  }
                } else if (foot.length - b.state.units.where((u) => foot.contains(u.id)).length < shot) {
                  for (final u in party.where((u) => u.type == UnitType.archer)) {
                    b.march(u.id, const Position(x: 24, y: 21));
                  }
                } else {
                  for (final u in party) {
                    var next = reached[u.id] ?? 0;
                    if (next < points.length && Bot.distance(u.position, points[next]) <= 3) next++;
                    reached[u.id] = next;
                    if (b.run(Attack(b.me, u.id, place))) continue;
                    b.march(u.id, b.unit(general) == null ? camp : next < points.length ? points[next] : place);
                  }
                }
                b.strike();
              }, rounds: 100);
              expect(cheapWin(bot), isFalse);
            });
          }
        }
      }

      test('is won with all three stars', () {
        final verdict = Bot(id).play(solutions[id]!(), rounds: 100);
        expect((verdict?.won, verdict?.stars), (true, 3));
      });
    });
  }
}
