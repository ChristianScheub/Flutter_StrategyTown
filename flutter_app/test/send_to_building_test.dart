import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/widgets/travel_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'auto_harvest/test_world.dart';

class Game {
  GameState state;
  final List<String> told = [];
  late final AutoHarvestRunner runner;

  Game(this.state) {
    runner = AutoHarvestRunner(read: () => state, dispatch: dispatch, schedule: (f) => f())
      ..onNotices = (notices) => told.addAll([for (final n in notices) n.text]);
  }

  ActionResult dispatch(GameCommand c) {
    final r = executeCommand(state, c);
    if (r.ok) set(r.state);
    return r;
  }

  void set(GameState next) {
    final before = state;
    state = next;
    autoHarvestOnGameChanged(runner, before, next);
  }

  void endTurns(int n) {
    for (var i = 0; i < n; i++) {
      set(TurnService.finishRound(state));
    }
  }

  Building get target => state.buildings.firstWhere((b) => b.id == 'target');
}

void main() {
  const at = Position(x: 12, y: 5);

  GameState scene(BuildingType type, {UnitType unit = UnitType.rider, bool war = true}) => world(
        testMap(),
        [unitAt(unit, 2, 5, id: 'u')],
        buildings: [
          Building.create(type, at, ownerID: 'ai_player').copyWith(id: 'target'),
          Building.create(BuildingType.cityCenter, const Position(x: 2, y: 20), ownerID: 'player'),
          Building.create(BuildingType.cityCenter, const Position(x: 20, y: 20), ownerID: 'ai_player'),
        ],
        war: war,
      );

  test('a rider sent onto an enemy farm walks there over several rounds and takes it', () {
    final g = Game(scene(BuildingType.farm));
    expect(g.runner.setTravel('u', at), isNull);
    g.endTurns(8);
    expect(g.target.ownerID, 'player');
    expect(g.runner.hasOrder('u'), isFalse);
  });

  test('sent onto an enemy city it attacks it every round from beside it', () {
    final g = Game(scene(BuildingType.cityCenter, unit: UnitType.knight));
    final health = g.target.currentHealth;
    expect(g.runner.setTravel('u', at), isNull);
    g.endTurns(10);
    expect(g.target.currentHealth < health || g.target.ownerID == 'player', isTrue);
  });

  test('nothing is sent against a building of a player at peace', () {
    final g = Game(scene(BuildingType.farm, war: false));
    expect(g.runner.setTravel('u', at), isNotNull);
    g.endTurns(8);
    expect(g.target.ownerID, 'ai_player');
  });

  test('a civilian is refused as before', () {
    final g = Game(scene(BuildingType.farm, unit: UnitType.settler));
    expect(g.runner.setTravel('u', at), TravelRefusal.cannotEnter);
  });

  test('a march onto an enemy farm takes it', () {
    final s = scene(BuildingType.farm);
    final g = Game(s.copyWith(units: [...s.units, unitAt(UnitType.rider, 2, 5, id: 'v')]));
    g.runner.setMarch(['u', 'v'], at);
    g.endTurns(10);
    expect(g.target.ownerID, 'player');
  });

  test('the message at the order says that it attacks, and in how many rounds', () {
    final g = Game(scene(BuildingType.farm));
    expect(TravelButton.sendTo(g.runner, g.state, 'u', at), matches(r'^Rider: attacking Farm in ~\d+ rounds?\.$'));
  });

  test('two riders sent at one farm: one takes it, one notice, no word that the target is gone', () {
    final s = scene(BuildingType.farm);
    final g = Game(s.copyWith(units: [...s.units, unitAt(UnitType.rider, 2, 5, id: 'v')]));
    g.runner.setTravel('u', at);
    g.runner.setTravel('v', at);
    g.endTurns(8);
    expect(g.target.ownerID, 'player');
    expect(g.runner.hasOrder('u') || g.runner.hasOrder('v'), isFalse);
    expect(g.told.where((t) => t.contains('the target is gone')), isEmpty);
    expect(g.told.where((t) => t.contains('attacked')), hasLength(1));
  });

  test('peace ends the order, and nothing is attacked', () {
    final g = Game(scene(BuildingType.farm));
    g.runner.setTravel('u', at);
    g.set(g.state.copyWith(diplomacy: scene(BuildingType.farm, war: false).diplomacy));
    g.endTurns(8);
    expect(g.target.ownerID, 'ai_player');
    expect(g.runner.hasOrder('u'), isFalse);
    expect(g.told, contains('Rider: no longer at war, order ended.'));
  });

  test('a target that is gone ends the order with a word', () {
    final g = Game(scene(BuildingType.farm));
    g.runner.setTravel('u', at);
    g.set(g.state.withoutBuilding(g.target));
    g.endTurns(2);
    expect(g.runner.hasOrder('u'), isFalse);
    expect(g.told, contains('Rider: the target is gone, order ended.'));
  });

  test('where the towers would destroy it, it waits; "Go anyway" sends it on', () {
    final s = scene(BuildingType.defensiveTower, unit: UnitType.knight);
    final weak = [for (final u in s.units) u.id == 'u' ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1)) : u];
    final g = Game(s.copyWith(units: weak));
    g.runner.setTravel('u', at);
    g.endTurns(10);
    final unit = GameState.unitById(g.state.units, 'u')!;
    expect(unit.position.manhattanDistance(at), greaterThan(5));
    expect(g.runner.travelRisky(g.state, unit), isTrue);
    expect(g.told, contains('Knight: attack too risky, waiting.'));
    g.runner.goAnyway('u');
    expect(GameState.unitById(g.state.units, 'u')?.position, isNot(unit.position));
  });

  test('an order to attack is kept in a saved game', () {
    const order = AutoOrder.travel(at, assault: true, group: 'g');
    expect(AutoOrder.fromJson(order.toJson()), order);
  });

  test('the chip blames the towers, not an enemy unit far away', () {
    final s = scene(BuildingType.defensiveTower, unit: UnitType.knight);
    final g = Game(s.copyWith(units: [
      for (final u in s.units) u.id == 'u' ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1)) : u,
      unitAt(UnitType.knight, 22, 23, owner: 'ai_player', id: 'far'),
    ]));
    g.runner.setTravel('u', at);
    g.endTurns(6);
    final unit = GameState.unitById(g.state.units, 'u')!;
    expect(g.runner.travelRisky(g.state, unit), isTrue);
    expect(g.runner.travelWaitsFor(g.state, unit), isNull);
  });

  test('a city taken by one of three: later rounds say nothing of an attack without effect', () {
    final s = scene(BuildingType.cityCenter, unit: UnitType.knight);
    final g = Game(s.copyWith(units: [...s.units, unitAt(UnitType.knight, 2, 5, id: 'v'), unitAt(UnitType.knight, 2, 6, id: 'w')]));
    for (final id in ['u', 'v', 'w']) {
      g.runner.setTravel(id, at);
    }
    g.endTurns(30);
    expect(g.told.where((t) => t.contains('no effect')), isEmpty);
  });

  test('a stack march to a tower waits where each would be destroyed', () {
    final s = scene(BuildingType.defensiveTower, unit: UnitType.knight);
    Unit weak(Unit u) => u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 5));
    final g = Game(s.copyWith(units: [
      for (final u in s.units) u.id == 'u' ? weak(u) : u,
      weak(unitAt(UnitType.knight, 2, 5, id: 'v')),
    ]));
    g.runner.setMarch(['u', 'v'], at);
    g.endTurns(10);
    expect(GameState.unitById(g.state.units, 'u'), isNotNull);
    expect(GameState.unitById(g.state.units, 'v'), isNotNull);
    g.runner.goAnyway('u');
    expect(g.runner.orderOf('v')?.anyway, isTrue, reason: 'one decision for the stack');
  });

  test('a stack already beside the building attacks it', () {
    final s = scene(BuildingType.farm);
    const beside = Position(x: 11, y: 5);
    final g = Game(s.copyWith(units: [
      for (final u in s.units) u.id == 'u' ? u.copyWith(position: beside) : u,
      unitAt(UnitType.rider, beside.x, beside.y, id: 'v'),
    ]));
    g.runner.setMarch(['u', 'v'], at);
    g.endTurns(2);
    expect(g.target.ownerID, 'player');
  });

  test('a building hidden by the fog is not named and the trip is no attack', () {
    final g = Game(scene(BuildingType.farm));
    final hidden = AutoHarvestRunner(
        read: () => g.state,
        dispatch: g.dispatch,
        schedule: (f) => f(),
        asKnown: (s) => s.copyWith(buildings: [for (final b in s.buildings) if (b.id != 'target') b]));
    final text = TravelButton.sendTo(hidden, g.state, 'u', at);
    expect(text, isNot(contains('Farm')));
    expect(hidden.orderOf('u')?.assault ?? false, isFalse);
  });

  test('a rally point under an enemy building is refused as before', () {
    final g = Game(scene(BuildingType.farm));
    expect(g.runner.sendToRally('u', at, 'home'), TravelRefusal.cannotEnter);
  });

  test('"Stop" ends the attack of all who were sent against the same building', () {
    final s = scene(BuildingType.farm);
    final g = Game(s.copyWith(units: [...s.units, unitAt(UnitType.rider, 2, 5, id: 'v')]));
    g.runner.setMarch(['u', 'v'], at);
    g.runner.stopTravel('u');
    expect(g.runner.hasOrder('u') || g.runner.hasOrder('v'), isFalse);
  });

  test('a wait is told at the order, not covered by the rounds', () {
    final s = scene(BuildingType.farm);
    final g = Game(s.copyWith(units: [...s.units, unitAt(UnitType.knight, 4, 5, owner: 'ai_player', id: 'near')]));
    final text = TravelButton.sendTo(g.runner, g.state, 'u', at);
    expect(text, 'Rider waits this round: enemy in reach');
    expect(g.runner.attackWaits(['u']), text);
  });

  test('a march says who goes; a unit that cannot attack is not counted', () {
    final s = scene(BuildingType.farm);
    final g = Game(s.copyWith(units: [...s.units, unitAt(UnitType.settler, 2, 6, id: 'v')]));
    final start = g.runner.setMarch(['u', 'v'], at);
    expect(start.attacking, ['u']);
  });

  test('an archer sent onto a farm walks in and takes it', () {
    final g = Game(scene(BuildingType.farm, unit: UnitType.archer));
    expect(g.runner.setTravel('u', at), isNull);
    g.endTurns(12);
    expect(g.target.ownerID, 'player');
  });

  test('a strike on the unit standing on the farm is told as such', () {
    final s = scene(BuildingType.farm, unit: UnitType.knight);
    final g = Game(s.copyWith(units: [
      for (final u in s.units) u.id == 'u' ? u.copyWith(position: const Position(x: 11, y: 5)) : u,
      unitAt(UnitType.knight, at.x, at.y, owner: 'ai_player', id: 'guard'),
    ]));
    g.runner.setTravel('u', at);
    g.runner.goAnyway('u');
    expect(g.told.where((t) => t.contains('no effect')), isEmpty);
    expect(g.told.where((t) => t.startsWith('1 Knight attacked the Knight: ')), isNotEmpty);
  });

  test('three sent at once beside a weak tower: one notice, nobody walks in after it', () {
    final s = scene(BuildingType.defensiveTower, unit: UnitType.knight);
    const beside = Position(x: 11, y: 5);
    final g = Game(s.copyWith(units: [
      for (final u in s.units) u.id == 'u' ? u.copyWith(position: beside) : u,
      unitAt(UnitType.knight, 11, 5, id: 'v'),
      unitAt(UnitType.knight, 11, 5, id: 'w'),
    ], buildings: [
      for (final b in s.buildings) b.id == 'target' ? b.copyWith(currentHealth: 5) : b,
    ]));
    g.runner.setMarch(['u', 'v', 'w'], at);
    expect(g.told, hasLength(1), reason: '${g.told}');
    for (final id in ['u', 'v', 'w']) {
      expect(GameState.unitById(g.state.units, id)!.position, beside);
      expect(g.runner.hasOrder(id), isFalse);
    }
  });

  GameState watchtowers(GameState s) =>
      s.copyWith(research: {...s.research, 'ai_player': s.researchOf('ai_player').copyWith(completed: {'watchtowers'})});

  for (final (name, type, level, unit, health, research) in const [
    ('a fortress', BuildingType.fortress, 1, UnitType.archer, 80, false),
    ('a fortress against a weak knight', BuildingType.fortress, 1, UnitType.knight, 5, false),
    ('a tower with watchtowers', BuildingType.defensiveTower, 1, UnitType.archer, 5, true),
    ('a tower that fires twice', BuildingType.defensiveTower, 8, UnitType.knight, 60, false),
  ]) {
    test('$name: the attacker waits instead of being shot down', () {
      var s = scene(type, unit: unit);
      s = s.copyWith(
          units: [for (final u in s.units) u.id == 'u' ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health)) : u],
          buildings: [
            for (final b in s.buildings)
              if (b.id == 'target') b is DefensiveTower ? b.copyWith(level: level) : b else b
          ]);
      final g = Game(research ? watchtowers(s) : s);
      expect(g.runner.setTravel('u', at), isNull);
      for (var i = 0; i < 20 && !g.told.any((t) => t.contains('too risky')); i++) {
        g.endTurns(1);
      }
      expect(g.told.where((t) => t.contains('too risky')), isNotEmpty, reason: '${g.told}');
      // It still stands, with a turn to take it away.
      g.endTurns(1);
      expect(GameState.unitById(g.state.units, 'u'), isNotNull, reason: '${g.told}');
    });
  }
}
