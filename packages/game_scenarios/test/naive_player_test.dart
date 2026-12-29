import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

/// The great battle at the end of a life must not be taken in full by a player without a plan: every round the whole army marches,
/// side by side, at whoever of the enemy is nearest to its middle. The commander stays at home; nothing is trained.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  Position middle(List<Unit> units) => Position(
      x: units.fold(0, (sum, u) => sum + u.position.x) ~/ units.length,
      y: units.fold(0, (sum, u) => sum + u.position.y) ~/ units.length);

  /// What "the nearest enemy" is measured from.
  final from = <String, Position Function(Bot, List<Unit>)>{
    'the middle of the army': (bot, men) => middle(men),
    'the middle of all units': (bot, men) => middle(bot.mine()),
    'the commander': (bot, men) => bot.mine(UnitType.commander).firstOrNull?.position ?? middle(men),
    'the first man': (bot, men) => men.first.position,
    'the home city': (bot, men) => bot.built(BuildingType.cityCenter).firstOrNull?.position ?? middle(men),
  };

  /// [aim] null: every man goes for his own nearest enemy. [nearestFirst]: the men near the target move first.
  void march(Bot bot, {Position Function(Bot, List<Unit>)? aim, required bool shootFirst, bool nearestFirst = false}) {
    final men = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];
    final foes = [
      for (final u in bot.state.units)
        if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
    ];
    if (men.isEmpty || foes.isEmpty) return;
    Position nearest(Position p) => (foes.toList()..sort((a, b) => Bot.distance(a, p).compareTo(Bot.distance(b, p)))).first;
    final target = aim == null ? null : nearest(aim(bot, men));
    if (nearestFirst && target != null) {
      men.sort((a, b) => Bot.distance(a.position, target).compareTo(Bot.distance(b.position, target)));
    }
    final ids = [for (final u in men) u.id];
    if (shootFirst) bot.strike(ids);
    for (final id in ids) {
      final unit = bot.unit(id);
      if (unit != null) bot.march(id, target ?? nearest(unit.position));
    }
    bot.strike(ids);
  }

  // The Hydaspes may be won that way, but it costs the star for waiting at the ford; the other great battles are lost.
  for (final id in ['alexander_10', 'caesar_05', 'caesar_07', 'caesar_10']) {
    for (final MapEntry(key: name, value: aim) in <String, Position Function(Bot, List<Unit>)?>{...from, 'each man': null}.entries) {
      for (final shootFirst in [true, false]) {
        for (final nearestFirst in [false, true]) {
          if (aim == null && nearestFirst) continue;
          test('$id: ${id == 'alexander_10' ? 'not all stars' : 'no win'} by marching at the enemy nearest to $name'
              '${shootFirst ? ', shooting first' : ''}${nearestFirst ? ', the near ones first' : ''}', () {
            final verdict = Bot(id).play(
                (bot) => march(bot, aim: aim, shootFirst: shootFirst, nearestFirst: nearestFirst), rounds: 100);
            if (id == 'alexander_10') {
              expect((verdict?.won ?? false) && verdict!.stars == 3, isFalse);
            } else {
              expect(verdict?.won, isNot(true));
            }
          });
        }
      }
    }
  }

  test('alexander_10: a player who waits at the ford earns all three stars', () {
    final verdict = Bot('alexander_10').play(solutions['alexander_10']!(), rounds: 90);
    expect((verdict?.won, verdict?.stars), (true, 3));
  });
}
