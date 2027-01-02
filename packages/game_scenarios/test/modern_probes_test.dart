import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart' hide group;

import 'support/blunt.dart';
import 'support/blunt_play.dart';
import 'support/bot.dart';
import 'support/solutions_ww1.dart';
import 'support/solutions_ww2.dart';
import 'package:game_ai/internals.dart';

/// Chapter 10 against two ways of getting it cheaply: playing without a thought (but see Night Raid below), and shooting
/// defenders down from where they cannot answer.

/// Where the aircraft of each mission are based.
const _airfields = {
  'varga_01b': (8, 12), 'varga_02': (4, 12), 'varga_03': (10, 12), 'varga_04': (15, 8), 'varga_05': (10, 12),
  'varga_06': (4, 12), 'varga_07': (6, 12), 'varga_08': (8, 12), 'varga_09': (8, 12), 'varga_10': (6, 16),
};

List<Position> _enemies(Bot bot, bool buildings) => [
      for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
      if (buildings) for (final b in bot.state.buildings) if (DiplomacyRules.atWar(bot.state, bot.me, b.ownerID)) b.position,
    ];

Position? _nearest(List<Position> places, Position from) =>
    (places.toList()..sort((a, b) => Bot.distance(a, from).compareTo(Bot.distance(b, from)))).firstOrNull;

/// Ships and troops go at the enemy, aircraft fly sorties at it: each at the one nearest to itself, or [together] all at
/// the one nearest to their middle. The carrier stays at home with [keepCarrier].
void _charge(Bot bot, Position airfield, {bool buildings = false, bool together = false, bool keepCarrier = false}) {
  bot.strike();
  final enemies = _enemies(bot, buildings);
  final army = [
    for (final id in [...ships(bot), ...ground(bot)])
      if (!(keepCarrier && bot.unit(id)!.type == UnitType.carrier)) id,
  ];
  Position? common;
  if (together && army.isNotEmpty) {
    final places = [for (final id in army) bot.unit(id)!.position];
    common = _nearest(enemies, at(places.map((p) => p.x).reduce((a, b) => a + b) ~/ places.length,
        places.map((p) => p.y).reduce((a, b) => a + b) ~/ places.length));
  }
  sortie(bot, common == null ? enemies : [common], airfield);
  for (final id in army) {
    final u = bot.unit(id);
    if (u == null) continue;
    final to = common ?? _nearest(enemies, u.position);
    if (to != null) bot.march(id, to);
  }
  bot.strike();
}

/// The commander goes along behind the army instead of staying home.
void _trail(Bot bot) {
  final commander = bot.mine(UnitType.commander).firstOrNull;
  final army = [
    for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander && !u.isAir && !u.isNaval) u.position,
  ];
  if (commander == null || army.isEmpty) return;
  bot.march(commander.id,
      at(army.map((p) => p.x).reduce((a, b) => a + b) ~/ army.length - 2, army.map((p) => p.y).reduce((a, b) => a + b) ~/ army.length));
}

void main() {
  setUpAll(() {
    Campaign.install();
    for (final m in modernMissions) {
      ObjectiveLibrary.register(m.id, m.objectives!);
      final start = m.start as PlacedStart;
      Maps.register(start.mapId, SketchWorld(start.rows));
    }
    CentralPlayers.verbose = false;
  });

  for (final m in modernMissions) {
    final (x, y) = _airfields[m.id]!;
    // Night Raid alone may be won without a thought, on purpose: the owner asked for more time before the raiding party
    // is at the library, and with four more columns of land behind the base it is caught on its way by anybody who
    // marches at the nearest enemy. Waiting still loses it. See the test below the loop.
    final ways = <String, void Function(Bot)>{
      'all as one': blunt,
      'each at the nearest': headlong,
      'with sorties': (b) => _charge(b, at(x, y)),
      'at buildings too': (b) => _charge(b, at(x, y), buildings: true),
      'keeping the carrier back': (b) => _charge(b, at(x, y), buildings: true, keepCarrier: true),
      'together': (b) => _charge(b, at(x, y), buildings: true, together: true),
    };
    if (m.id == 'varga_01b') {
      test('${m.id} is won by marching at the enemy, and not by waiting', () {
        final won = <String>[];
        for (final MapEntry(key: name, value: way) in ways.entries) {
          for (final trailing in [false, true]) {
            GameRng.seed(5);
            final verdict = Bot.of(m).play((b) {
              way(b);
              if (trailing) _trail(b);
            }, rounds: m.objectives!.roundLimit! + 3);
            if (verdict?.won ?? false) won.add('$name, commander ${trailing ? 'behind the army' : 'at home'}');
          }
        }
        print('${m.id} is won by: $won');
        expect(won, containsAll(['all as one, commander at home', 'each at the nearest, commander at home']));
        GameRng.seed(5);
        final waiting = Bot.of(m).play((_) {}, rounds: m.objectives!.roundLimit! + 3);
        expect(waiting?.won, isFalse);
      }, timeout: const Timeout(Duration(minutes: 10)));
      continue;
    }
    test('${m.id} is not won without a thought', () {
      for (final MapEntry(key: name, value: way) in ways.entries) {
        for (final trailing in [false, true]) {
          GameRng.seed(5);
          final verdict = Bot.of(m).play((b) {
            way(b);
            if (trailing) _trail(b);
          }, rounds: m.objectives!.roundLimit! + 3);
          expect(verdict?.won ?? false, isFalse, reason: '$name, commander ${trailing ? 'behind the army' : 'at home'}');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  // A group that waits and is shot at does not stay where it is: it comes out, or falls back out of reach of the sea.
  for (final (id, tag) in const [
    ('varga_02', 'garrison'), ('varga_06', 'post'), ('varga_09', 'baseShips'), ('varga_09', 'baseGuard'),
  ]) {
    test('$id: the $tag answer fire', () {
      bool moves({required bool struck}) {
        GameRng.seed(5);
        final bot = Bot.of(modernMissions.firstWhere((m) => m.id == id));
        final members = group(bot, tag);
        expect(members, isNotEmpty);
        final before = {for (final u in members) u: bot.unit(u)!.position};
        if (struck) {
          bot.state = bot.state.copyWith(units: [
            for (final u in bot.state.units)
              u.id == members.first ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: u.currentHealth - 1)) : u,
          ]);
        }
        bot.play((_) {}, rounds: 2);
        return members.any((u) => bot.unit(u) != null && bot.unit(u)!.position != before[u]);
      }

      expect(moves(struck: false), isFalse, reason: 'left alone they wait');
      expect(moves(struck: true), isTrue);
    });
  }

  test('varga_02: the garrison counter-attacks troops near the station', () {
    GameRng.seed(5);
    final mission = modernMissions.firstWhere((m) => m.id == 'varga_02');
    // (the time star the text names)
    expect(mission.objectives!.stars.map((g) => g.when).whereType<ByRound>().single.round, 40);
    final bot = Bot.of(mission);
    final garrison = group(bot, 'garrison');
    Map<String, Position> places() => {for (final id in garrison) if (bot.unit(id) != null) id: bot.unit(id)!.position};
    final before = places();
    // A marine lands within the station's surroundings, out of everybody's reach.
    const landed = Position(x: 22, y: 7);
    final marine = bot.mine(UnitType.marines).first.id;
    bot.state = bot.state.copyWith(units: [
      for (final u in bot.state.units) u.id == marine ? u.copyWith(position: landed) : u,
    ]);
    // Ships lie off both shores, nearer to much of the garrison than the marine, where no troops get to.
    final boats = [for (final u in bot.mine()) if (u.isNaval) u.id];
    final off = [for (var x = 30; x >= 27; x--) for (final y in const [4, 19]) Position(x: x, y: y)];
    bot.state = bot.state.copyWith(units: [
      for (final u in bot.state.units) boats.contains(u.id) ? u.copyWith(position: off[boats.indexOf(u.id)]) : u,
    ]);
    bot.play((_) {}, rounds: 1);
    // All but one launcher, which fires at a ship from where it stands.
    final stayed = places().entries.where((e) => e.value == before[e.key]).toList();
    expect(stayed.length, lessThanOrEqualTo(1));
  });

  // The siege army that has fled gets no fresh troops: nothing brings it any.
  test('varga_10: nothing reinforces the siege army', () {
    final objectives = modernMissions.firstWhere((m) => m.id == 'varga_10').objectives!;
    expect([for (final t in objectives.allTriggers) ...t.then.whereType<Spawn>()].where((s) => s.side == 'siege'), isEmpty);
  });
}
