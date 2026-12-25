import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';

/// Pharsalus and Munda as great battles.
void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  const camps = {'caesar_07': Position(x: 35, y: 12), 'caesar_10': Position(x: 40, y: 15)};

  List<Unit> men(Bot bot) => [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];

  void marchAll(Bot bot, Position Function(Unit) to) {
    for (final u in men(bot)) {
      bot.march(u.id, to(u));
    }
    bot.strike();
  }

  Position nearest(Bot bot, Unit from) {
    final foes = [
      for (final u in bot.state.units) if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
    ]..sort((a, b) => Bot.distance(a, from.position).compareTo(Bot.distance(b, from.position)));
    return foes.firstOrNull ?? from.position;
  }

  for (final MapEntry(key: id, value: camp) in camps.entries) {
    group(id, () {
      final mission = Campaign.byId(id)!;

      test('flees once half of its fighters are gone', () {
        final state = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: 1).state;
        final battle = mission.objectives!.battle!;
        final tags = state.scenario!.objectives!.tags;
        expect([for (final g in battle.army) ...tags[g]!].length, battle.fleesBelow * 2);
      });

      for (final (what, policy) in <(String, void Function(Bot))>[
        ('waiting and shooting', (bot) => bot.strike()),
        ('marching everybody at the camp', (bot) => marchAll(bot, (_) => camp)),
        ('always going for whoever is nearest', (bot) => marchAll(bot, (u) => nearest(bot, u))),
      ]) {
        test('is lost by $what', () {
          expect(Bot(id).play(policy, rounds: 100)?.won, isFalse);
        });
      }

      test('keeps its general from everybody riding at him', () {
        final bot = Bot(id);
        final general = bot.state.scenario!.objectives!.tags['general']!.single;
        final place = bot.unit(general)!.position;
        bot.play((b) => marchAll(b, (_) => place), rounds: 30);
        expect(bot.unit(general), isNotNull);
      });

      test('is won with all three stars', () {
        final verdict = Bot(id).play(solutions[id]!(), rounds: 100);
        expect((verdict?.won, verdict?.stars), (true, 3));
      });
    });
  }
}
