import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart' hide group;

import 'support/blunt_play.dart';
import 'support/bot.dart';
import 'support/solutions_modern.dart';
import 'support/solutions_ww1.dart';
import 'support/solutions_ww2.dart';
import 'package:game_ai/internals.dart';

/// Chapter 10, proven the same way as the others: a test player wins each mission with all stars, waiting wins none.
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
  setUp(() => GameRng.seed(5));

  test('every side of every mission starts in its era', () {
    for (final m in modernMissions) {
      final state = Bot.of(m).state;
      for (final player in state.playerManager.players.keys) {
        expect(EraRules.eraOf(state, player), 6, reason: '${m.id} $player');
        final known = state.researchOf(player).completed;
        for (final id in known) {
          expect(known, containsAll(TechTree.standard.byId(id)!.requires), reason: '${m.id} $player $id');
        }
      }
    }
  });

  for (final m in modernMissions) {
    test('${m.id} can be won', () {
      final bot = Bot.of(m);
      final verdict = bot.play(modernSolutions[m.id]!(), rounds: m.objectives!.roundLimit! + 5);
      print('${m.id}: ${verdict == null ? 'open in ${bot.state.turn}' : '${verdict.won ? 'WON' : 'LOST'} round ${verdict.round} stars ${verdict.stars}'} '
          'stage ${bot.state.scenario!.objectives!.stage} units ${bot.mine().length}');
      expect(verdict?.won, isTrue);
      // Every bonus star can be earned: the test player earns them all in one run.
      expect(verdict?.stars, 1 + m.objectives!.stars.length);
    }, timeout: const Timeout(Duration(minutes: 10)));

    test('${m.id} is not won by waiting', () {
      final bot = Bot.of(m);
      final verdict = bot.play((_) {}, rounds: m.objectives!.roundLimit! + 5);
      expect(verdict?.won ?? false, isFalse);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  Scenario named(String id) => modernMissions.firstWhere((m) => m.id == id);

  bool goalHolds(Bot bot, String id) {
    final scenario = bot.state.scenario!;
    final goals = [for (final s in ObjectiveLibrary.of(scenario.id).stages) ...s.goals];
    return goals.firstWhere((g) => g.id == id).when.holds(ObjectiveView(bot.state, scenario.objectives!, bot.state.turn));
  }

  /// Puts [units] on the tiles [places], one on each, and lets the rules look at the state again.
  void put(Bot bot, List<Unit> units, List<Position> places) {
    final to = {for (final (i, u) in units.indexed) u.id: places[i]};
    bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) to[u.id] == null ? u : u.copyWith(position: to[u.id]!)]);
  }

  test('varga_10 is not won by a player without a plan', () {
    expect(Bot.of(named('varga_10')).play(headlong, rounds: 95)?.won ?? false, isFalse);
  }, timeout: const Timeout(Duration(minutes: 10)));

  // The wave a goal names comes to fight: a player who stops when it appears is hurt by it, and is not given the win.
  for (final (id, tag) in const [('varga_01b', 'raid'), ('varga_04', 'drones'), ('varga_05', 'column')]) {
    test('$id: the announced wave attacks, and only beating it wins', () {
      final bot = Bot.of(named(id));
      final smart = modernSolutions[id]!();
      int losses() => (bot.state.scenario!.objectives!.lost[bot.me] ?? const {}).values.fold(0, (a, b) => a + b);
      int? before;
      bot.play((b) {
        if (group(b, tag).isEmpty && before == null) {
          smart(b);
        } else {
          before ??= losses();
        }
      }, rounds: 45);
      expect(before, isNotNull);
      expect(bot.verdict?.won ?? false, isFalse);
      expect(losses(), greaterThan(before!));
    });
  }

  test('varga_01b: marines land on the western shore, five fields behind the library', () {
    final bot = Bot.of(named('varga_01b'));
    final library = bot.state.buildings.firstWhere((b) => b.ownerID == bot.me && b.type == BuildingType.library).position;
    final smart = modernSolutions['varga_01b']!();
    List<Unit>? landed;
    bot.play((b) {
      landed ??= group(b, 'raid').isEmpty ? null : [for (final id in group(b, 'raid')) b.unit(id)!];
      smart(b);
    }, rounds: 45);
    expect(landed, hasLength(6));
    expect([for (final u in landed!) u.type], everyElement(UnitType.marines));
    // All of them step ashore on the western shore, five fields from the library.
    expect([for (final u in landed!) u.position.x], everyElement(1));
    expect(library.x - 1, 5);
    // A mission that was rebuilt keeps the stars of before.
    expect(Campaign.formerIds['varga_01b'], 'varga_01');
    expect(Campaign.byId('varga_01'), isNull);
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('varga_01b: the marines star counts only the player\'s own marines', () {
    final bot = Bot.of(named('varga_01b'));
    final star = named('varga_01b').objectives!.stars.firstWhere((g) => g.id == 'marines');
    final league = bot.state.scenario!.factionOf.entries.firstWhere((e) => e.value == 'league').key;
    bool holdsWith(Map<String, Map<String, int>> lost) {
      final progress = bot.state.scenario!.objectives!.copyWith(lost: lost);
      return star.when.holds(ObjectiveView(bot.state, progress, bot.state.turn));
    }

    expect(holdsWith({league: {'marines': 6}, bot.me: {'marines': 2}}), isTrue);
    expect(holdsWith({bot.me: {'marines': 3}}), isFalse);
  });

  test('varga_05: a scouting flight over the town is the look, and without a drone left a fighter on foot may go', () {
    final bot = Bot.of(named('varga_05'));
    final eyes = group(bot, 'eyes').toSet();
    final drone = eyes.firstWhere((id) => bot.unit(id)!.type == UnitType.reconDrone);
    expect(goalHolds(bot, 'check'), isFalse);
    final soldier = bot.mine(UnitType.motorizedInfantry).first;
    put(bot, [soldier], [at(16, 9)]);
    expect(goalHolds(bot, 'check'), isFalse, reason: 'a drone is left to do it');
    expect(bot.run(AirScout(bot.me, [drone], at(16, 10))), isTrue);
    expect(stageOf(bot), 'real');
    final other = Bot.of(named('varga_05'));
    final lost = group(other, 'eyes').toSet();
    other.state = other.state.copyWith(units: [for (final u in other.state.units) if (!lost.contains(u.id)) u]);
    expect(goalHolds(other, 'check'), isFalse);
    put(other, [other.mine(UnitType.motorizedInfantry).first], [at(16, 9)]);
    expect(goalHolds(other, 'check'), isTrue);
  });

  test('varga_10: whoever stands on a free tile around the house of the port has reached it', () {
    final start = Bot.of(named('varga_10'));
    final house = ObjectiveLibrary.of('varga_10').battle!.places['port']!.single;
    expect(start.state.getBuildingAt(house), isNotNull);
    final around = [
      for (var y = house.y - 1; y <= house.y + 1; y++)
        for (var x = house.x - 1; x <= house.x + 1; x++)
          if (at(x, y) != house && start.state.map.getTile(at(x, y)).isWalkable && start.state.getBuildingAt(at(x, y)) == null) at(x, y),
    ];
    expect(around, hasLength(8));
    for (final type in [UnitType.marines, UnitType.mainBattleTank]) {
      for (var i = 0; i < around.length; i++) {
        final bot = Bot.of(named('varga_10'));
        bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) if (!group(bot, 'rockets').contains(u.id)) u]);
        expect(goalHolds(bot, 'port'), isFalse);
        put(bot, bot.mine(type).take(3).toList(), [for (var k = 0; k < 3; k++) around[(i + k) % around.length]]);
        expect(goalHolds(bot, 'port'), isTrue, reason: '${type.name} from ${around[i]}');
      }
    }
  });

  // The way past the siege army: the launchers from the air off the carrier, three marines along row 17 to the port.
  test('varga_10 is not won by slipping past the siege army', () {
    final bot = Bot.of(named('varga_10'));
    final smart = modernSolutions['varga_10']!();
    late List<String> walkers;
    var reached = false, untouched = true;
    bot.play((b) {
      if (stageOf(b) != 'port') {
        smart(b);
        walkers = [for (final u in b.mine(UnitType.marines).take(3)) u.id];
        // They cross while the fleet is fought, to be quick once the radar is dark and the siege army still waits.
        if (stageOf(b) == 'corridor') ferry(b, walkers, load: 8, land: 28);
        return;
      }
      b.march(b.mine(UnitType.carrier).single.id, at(26, 3));
      final rockets = [for (final id in group(b, 'rockets')) b.unit(id)!.position];
      // The stealth aircraft move over to the carrier and strike the launchers from there.
      final carrier = b.mine(UnitType.carrier).single.position;
      for (final u in b.mine().where((u) => u.type == UnitType.stealthFighter || u.type == UnitType.stealthBomber)) {
        if (rockets.isEmpty) break;
        if (u.position != carrier) {
          b.run(AirRelocate(b.me, [u.id], carrier));
          continue;
        }
        b.fly(u.id, first: rockets, only: true);
      }
      ferry(b, walkers, load: 8, land: 28);
      for (final (i, id) in walkers.indexed) {
        final u = b.unit(id);
        if (u == null || u.position.x < 28) continue;
        b.march(id, u.position.x < 30 && u.position.y != 17 ? at(29, 17) : at(33 + i, 16));
      }
      if (goalHolds(b, 'port') && !b.state.scenario!.objectives!.fired.contains('break')) {
        reached = true;
        if (group(b, 'ring').length < 24) untouched = false;
      }
    }, rounds: 95);
    expect(reached, isTrue, reason: 'the marines reach the port and the launchers are gone');
    expect(untouched, isTrue);
    expect(bot.verdict?.won ?? false, isFalse);
  }, timeout: const Timeout(Duration(minutes: 10)));
}
