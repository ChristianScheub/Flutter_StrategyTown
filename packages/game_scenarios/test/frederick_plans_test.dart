import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart' hide group;

import 'support/army_plays.dart';
import 'support/army_tactics.dart';
import 'support/bot.dart';
import 'support/solutions.dart';
import 'support/solutions_frederick.dart';

const _gate = Position(x: 36, y: 17);

/// The acts of Leuthen as planned; [feint] and [march] say which of them are played, else the army fights at once.
Policy _leuthen({bool feint = true, bool march = true}) {
  final planned = frederickSolutions['frederick_10']!();
  final south = along([at(21, 8), at(21, 17), at(21, 28), at(29, 28)]);
  var there = false;
  return (bot) {
    final stage = stageOf(bot);
    if (stage == 'village' || (feint && march)) return planned(bot);
    if (stage == 'feint' && feint) return planned(bot);
    final headOn = bot.state.scenario!.objectives!.fired.contains('headOn');
    there = there || fighters(bot).where((id) => Bot.distance(bot.unit(id)!.position, at(29, 28)) <= 5).length >= 20;
    if (march && !there && !headOn) return south(bot);
    against(bot, ['austria.left', 'austria.centre', 'austria.right', 'austria.horse', 'austria.general'], _gate);
  };
}

/// The first two acts as planned, then every rider goes for the general by way of [via].
Policy _ride(Position via) {
  final planned = _leuthen();
  final there = <String>{};
  return (bot) {
    if (stageOf(bot) != 'village') return planned(bot);
    final id = bot.state.scenario!.objectives!.tags['austria.general']!.single;
    final general = bot.unit(id)?.position;
    if (general != null) {
      for (final u in bot.mine()) {
        if (u.type != UnitType.rider && u.type != UnitType.dragoon) continue;
        if (Bot.distance(u.position, via) <= 3) there.add(u.id);
        if (bot.run(Attack(bot.me, u.id, general))) continue;
        bot.march(u.id, there.contains(u.id) ? general : via);
        bot.run(Attack(bot.me, u.id, general));
      }
    }
    bot.strike();
  };
}

/// Neumarkt, played by one who leaves the town standing as long as [spares].
class _Sparing extends Bot {
  _Sparing() : super('frederick_09');
  bool spares = true;

  @override
  bool run(GameCommand command) {
    const town = Position(x: 21, y: 11);
    if (spares && (command is Attack && command.target == town || command is MoveUnit && command.target == town)) return false;
    return super.run(command);
  }
}

/// Whether [policy] wins Leuthen, and how many it loses doing so.
({bool won, int lost}) _fight(Policy policy) {
  GameRng.seed(5);
  final bot = Bot('frederick_10');
  final verdict = bot.play(policy, rounds: 62);
  final lost = bot.state.scenario!.objectives!.lost[bot.me] ?? const <String, int>{};
  return (won: verdict?.won ?? false, lost: lost.values.fold(0, (a, b) => a + b));
}

/// The plans of Frederick's battles are not to be had for less.
void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
  });

  test('Leuthen: skipping the feint or the march costs far more than the plan', () {
    final plan = _fight(_leuthen());
    expect(plan.won, isTrue);
    for (final other in [_leuthen(feint: false), _leuthen(march: false), _leuthen(feint: false, march: false)]) {
      final result = _fight(other);
      expect(!result.won || result.lost >= plan.lost + 10, isTrue, reason: '$result against $plan');
    }
  });

  for (final via in [at(40, 4), at(40, 29), at(36, 17)]) {
    test('Leuthen: after two acts, riding for the general by ${via.x},${via.y} is no cheap win', () {
      final result = _fight(_ride(via));
      expect(result.won && result.lost <= 8, isFalse, reason: '$result');
    });
  }

  test('Soor is not won before the hussars have been met', () {
    GameRng.seed(5);
    final bot = Bot('frederick_04');
    expect(bot.play(frederickSolutions['frederick_04']!(), rounds: 47)?.won, isTrue);
    final hussars = bot.state.scenario!.objectives!.tags['hussars']!;
    expect(bot.state.units.where((u) => hussars.contains(u.id)).length, lessThan(4));
  });

  test('Neumarkt: the corps cannot be walked round, and both its places are announced', () {
    for (final side in [8, 14]) {
      GameRng.seed(5);
      final bot = Bot('frederick_09');
      var announced = 0;
      final march = [at(29, 11), at(33, side), at(35, 11)];
      var leg = 0;
      final verdict = bot.play((b) {
        final progress = b.state.scenario!.objectives!;
        for (final a in ObjectiveLibrary.of('frederick_09').arrivals(progress)) {
          announced = a.spawns.length;
        }
        if (stageOf(b) == 'bakery') return against(b, ['garrison'], at(21, 11));
        final men = fighters(b);
        if (leg < 2 && men.where((id) => Bot.distance(b.unit(id)!.position, march[leg]) <= 3).length >= 10) leg++;
        for (final id in men) {
          b.march(id, march[leg]);
        }
      }, rounds: 45);
      expect(announced, 2);
      expect(verdict?.won, isFalse, reason: 'past by y=$side');
    }
  });

  test('Neumarkt: an army that slips east before the bakery falls still has to beat the corps', () {
    GameRng.seed(5);
    final bot = _Sparing();
    var most = 0;
    bot.play((_) {
      final men = fighters(bot);
      final there = men.where((id) => bot.unit(id)!.position.x >= 32).length;
      most = there > most ? there : most;
      bot.spares = bot.spares && there < 18;
      if (!bot.spares) {
        // The army is across and fires no shot more; those left behind take the town.
        for (final id in men) {
          if (bot.unit(id)!.position.x >= 32) continue;
          bot.march(id, at(21, 11));
          bot.run(Attack(bot.me, id, at(21, 11)));
        }
      } else if (group(bot, 'garrison').length > 3) {
        against(bot, ['garrison'], at(19, 11));
      } else {
        walk(bot, at(35, 11));
      }
    }, rounds: 45);
    final progress = bot.state.scenario!.objectives!;
    expect(most, greaterThanOrEqualTo(18));
    expect(progress.stage, 'march', reason: 'the bakery was taken');
    final alive = {for (final u in bot.state.units) u.id};
    expect(progress.tags['corps']!.where(alive.contains).length, greaterThanOrEqualTo(4));
    expect(bot.verdict?.won, isFalse);
  });
}
