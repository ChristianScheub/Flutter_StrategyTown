import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

/// Cannae as a great battle: it is not won past the army.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  const id = 'hannibal_10';
  const rome = Position(x: 30, y: 13);
  const ways = {
    'above': [Position(x: 26, y: 3), Position(x: 36, y: 4)],
    'below': [Position(x: 26, y: 24), Position(x: 36, y: 23)],
    'straight ahead': [Position(x: 30, y: 13)],
  };

  List<Unit> men(Bot bot) => [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];

  /// Won with the army as good as untouched.
  bool cheapWin(Bot bot) {
    final lost = bot.state.scenario!.objectives!.lost[bot.me] ?? const <String, int>{};
    return (bot.verdict?.won ?? false) && lost.values.fold(0, (a, b) => a + b) <= 8;
  }

  int romansLost(Bot bot) {
    final tags = bot.state.scenario!.objectives!.tags;
    final army = {for (final g in const ['rome.legions', 'rome.horse', 'rome.bows']) ...tags[g]!};
    return army.length - bot.state.units.where((u) => army.contains(u.id)).length;
  }

  Position nearest(Bot bot, Unit from) {
    final foes = [
      for (final u in bot.state.units) if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
    ]..sort((a, b) => Bot.distance(a, from.position).compareTo(Bot.distance(b, from.position)));
    return foes.firstOrNull ?? rome;
  }

  void marchAll(Bot bot, Position Function(Unit) to) {
    for (final u in men(bot)) {
      bot.march(u.id, to(u));
    }
    bot.strike();
  }

  // Plain attacking is not enough.
  for (final (what, policy) in <(String, void Function(Bot))>[
    ('waiting and shooting', (bot) => bot.strike()),
    ('marching everybody at the Romans', (bot) => marchAll(bot, (_) => rome)),
    ('shooting and then marching everybody at the Romans', (bot) => marchAll(bot..strike(), (_) => rome)),
    ('always going for whoever is nearest', (bot) => marchAll(bot, (u) => nearest(bot, u))),
    ('shooting and then going for whoever is nearest', (bot) => marchAll(bot..strike(), (u) => nearest(bot, u))),
    ('marching the whole army as one at the enemy nearest its middle', (bot) {
      final army = men(bot);
      if (army.isEmpty) return;
      final middle = Position(
          x: army.map((u) => u.position.x).reduce((a, b) => a + b) ~/ army.length,
          y: army.map((u) => u.position.y).reduce((a, b) => a + b) ~/ army.length);
      final foes = [
        for (final u in bot.state.units) if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
      ]..sort((a, b) => Bot.distance(a, middle).compareTo(Bot.distance(b, middle)));
      marchAll(bot..strike(), (_) => foes.firstOrNull ?? rome);
    }),
  ]) {
    test('is lost by $what', () {
      expect(Bot(id).play(policy, rounds: 100)?.won, isFalse);
    });
  }

  // Waiting for the Romans to walk up and then charging them may win, but the ring is never closed: no star for it,
  // and so never all three.
  for (final wait in const [0, 3, 5, 6, 7, 10]) {
    for (final shootFirst in const [false, true]) {
      for (final recruit in const [null, UnitType.archer, UnitType.soldierTroop]) {
        test('gives no ring star for standing $wait rounds and then marching at the nearest'
            '${shootFirst ? ', shooting first' : ''}${recruit == null ? '' : ', training ${recruit.name}'}', () {
          final bot = Bot(id);
          final verdict = bot.play((b) {
            if (recruit != null) b.train(recruit);
            final army = men(b);
            if (b.state.turn <= wait || army.isEmpty) return b.strike();
            final middle = Position(
                x: army.map((u) => u.position.x).reduce((a, c) => a + c) ~/ army.length,
                y: army.map((u) => u.position.y).reduce((a, c) => a + c) ~/ army.length);
            final foes = [
              for (final u in b.state.units)
                if (u.ownerID != b.me && DiplomacyRules.atWar(b.state, b.me, u.ownerID)) u.position,
            ]..sort((a, c) => Bot.distance(a, middle).compareTo(Bot.distance(c, middle)));
            if (shootFirst) b.strike();
            marchAll(b, (_) => foes.firstOrNull ?? rome);
          }, rounds: 100);
          expect(bot.state.scenario!.objectives!.fired, isNot(contains('closed')));
          expect((verdict?.won ?? false) && verdict!.stars == 3, isFalse);
        });
      }
    }
  }

  // No cheap way to the consul: round either flank or straight ahead, with the riders or everybody, at once or later.
  for (final MapEntry(key: way, value: points) in ways.entries) {
    for (final start in const [1, 6, 10, 16]) {
      for (final everybody in const [false, true]) {
        test('keeps the consul from ${everybody ? 'everybody' : 'riders'} going $way from round $start', () {
          final bot = Bot(id);
          final consul = bot.state.scenario!.objectives!.tags['rome.consul']!.single;
          final place = bot.unit(consul)!.position;
          final reached = <String, int>{};
          bot.play((b) {
            if (b.state.turn < start) return b.strike();
            for (final u in men(b)) {
              if (!everybody && u.type != UnitType.rider) continue;
              var next = reached[u.id] ?? 0;
              if (next < points.length && Bot.distance(u.position, points[next]) <= 3) next++;
              reached[u.id] = next;
              if (b.run(Attack(b.me, u.id, place))) continue;
              b.march(u.id, next < points.length ? points[next] : place);
            }
            b.strike();
          }, rounds: 100);
          expect(cheapWin(bot), isFalse);
          // Nor with their army as good as untouched.
          if (bot.verdict?.won ?? false) expect(romansLost(bot), greaterThanOrEqualTo(16));
        });
      }
    }
  }

  test('can still be won when the consul has fallen before the last act', () {
    final bot = Bot(id);
    final consul = bot.state.scenario!.objectives!.tags['rome.consul']!.single;
    bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) if (u.id != consul) u]);
    final policy = solutions[id]!();
    var early = false;
    final verdict = bot.play((b) {
      // His fall alone decides nothing before the ring is closed.
      if (b.state.scenario!.objectives!.stage != 'destroy') early |= b.state.scenario!.objectives!.fired.contains('break');
      policy(b);
    }, rounds: 100);
    expect(early, isFalse);
    expect(verdict?.won, isTrue);
  });

  test('is won through all three acts with all three stars', () {
    final bot = Bot(id);
    final acts = <String>[];
    final policy = solutions[id]!();
    final verdict = bot.play((b) {
      final stage = b.state.scenario!.objectives!.stage;
      if (acts.isEmpty || acts.last != stage) acts.add(stage);
      policy(b);
    }, rounds: 100);
    expect((verdict?.won, verdict?.stars), (true, 3));
    expect(acts, ['hold', 'ring', 'destroy']);
  });
}
