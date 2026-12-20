import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/rotation_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/rotation_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

Unit wounded(UnitType type, int x, int y, String id, {double share = 0.3}) {
  final u = unitAt(type, x, y, id: id);
  final hp = (u.maxHealth * share).round();
  return u.combatCapability != null
      ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: hp))
      : u;
}

class Rig {
  GameState state;
  late final AutoHarvestRunner harvest;
  late final RotationRunner rotation;
  Rig(this.state) {
    harvest = AutoHarvestRunner(read: () => state, dispatch: _go, schedule: (f) => f());
    rotation = RotationRunner(
      read: () => state,
      orderOf: (id) {
        final o = harvest.orderOf(id);
        return o == null ? null : AutoOrderInfo(o.auto);
      },
      assign: (id, to) => harvest.assignTravel(id, to),
    );
  }
  ActionResult _go(GameCommand c) {
    final r = executeCommand(state, c);
    if (r.ok) state = r.state;
    return r;
  }

  void newRound() {
    state = state.copyWith(units: [for (final u in state.units) u.copyWith(actionsLeft: u.maxActions)]);
  }

  Unit unit(String id) => GameState.unitById(state.units, id)!;
}

Rig field({double share = 0.3}) => Rig(world(testMap(size: 30), [wounded(UnitType.archer, 10, 14, 'a', share: share)], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
    ]));

void main() {
  test('origin of an order: the player\'s by default, the autopilot\'s when marked, and it survives json', () {
    expect(const AutoOrder(ResourceType.wood).auto, isFalse);
    final a = const AutoOrder(ResourceType.wood).byAutopilot();
    expect(a.auto, isTrue);
    expect(AutoOrder.fromJson(a.toJson())!.auto, isTrue);
    expect(AutoOrder.fromJson(const AutoOrder(ResourceType.wood).toJson())!.auto, isFalse);
    final t = AutoOrder.travel(const Position(x: 1, y: 2), auto: true);
    expect(AutoOrder.fromJson(t.toJson()), t);
    expect(AutoOrder.fromJson(t.toJson()), isNot(AutoOrder.travel(const Position(x: 1, y: 2))));
  });

  test('the autopilot never replaces an order of the player', () {
    final rig = field();
    expect(rig.harvest.setTravel('a', const Position(x: 20, y: 20)), isNull);
    expect(rig.harvest.orderOf('a')?.auto, isFalse);
    expect(rig.harvest.assignTravel('a', const Position(x: 10, y: 10)), isFalse);
    expect(rig.harvest.orderOf('a')?.destination, const Position(x: 20, y: 20));
  });

  test('a wounded fighter in the field retreats, heals, and goes back', () {
    final rig = field();
    rig.rotation.update(const RotationSettings(enabled: true));
    expect(rig.rotation.sent.containsKey('a'), isTrue);
    expect(rig.rotation.sent['a'], const Position(x: 10, y: 14));
    // The order is the autopilot's (or the fighter is already home).
    expect(rig.harvest.orderOf('a')?.auto ?? true, isTrue);
    // walk home
    for (var i = 0; i < 4 && !RotationRunner.atHome(rig.state, rig.unit('a')); i++) {
      rig.newRound();
      rig.harvest.runTurn();
    }
    expect(RotationRunner.atHome(rig.state, rig.unit('a')), isTrue);
    // heal by the game's own rule (a fifth a round)
    for (var i = 0; i < 6; i++) {
      rig.state = rig.state.copyWith(units: HealingRules.heal(rig.state.units, HealZones.of(rig.state).zoneOf));
    }
    expect(rig.unit('a').currentHealth * 100 >= rig.unit('a').maxHealth * 90, isTrue);
    rig.newRound();
    rig.rotation.startTurn(me);
    expect(rig.rotation.sent, isEmpty);
    // It walks back to where it was (maybe already arrived within the round).
    expect(rig.harvest.orderOf('a')?.destination == const Position(x: 10, y: 14) || rig.unit('a').position == const Position(x: 10, y: 14), isTrue);
  });

  test('a healthy fighter, a fighter at home, and a fighter with an order of the player are left alone', () {
    var rig = field(share: 0.9);
    rig.rotation.update(const RotationSettings(enabled: true));
    expect(rig.rotation.sent, isEmpty);
    rig = Rig(world(testMap(size: 30), [wounded(UnitType.archer, 10, 11, 'a')], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
    ]));
    rig.rotation.update(const RotationSettings(enabled: true));
    expect(rig.rotation.sent, isEmpty); // next to the city already
    rig = field();
    rig.harvest.setTravel('a', const Position(x: 20, y: 20));
    rig.newRound();
    rig.rotation.update(const RotationSettings(enabled: true));
    expect(rig.rotation.sent, isEmpty);
    expect(rig.harvest.orderOf('a')?.destination, const Position(x: 20, y: 20));
  });

  test('a fighter the player moves away is forgotten by the rotation', () {
    final rig = field();
    rig.rotation.update(const RotationSettings(enabled: true));
    expect(rig.rotation.sent.containsKey('a'), isTrue);
    // the player takes over: the order goes, the unit stands somewhere else
    rig.harvest.clearOrder('a');
    rig.state = rig.state.copyWith(units: [for (final u in rig.state.units) u.id == 'a' ? u.copyWith(position: const Position(x: 20, y: 20)) : u]);
    rig.rotation.startTurn(me);
    expect(rig.rotation.sent.containsKey('a'), isFalse);
    expect(rig.rotation.released, contains('a')); // not sent back again while it is wounded
    rig.newRound();
    rig.rotation.startTurn(me);
    expect(rig.rotation.sent.containsKey('a'), isFalse);
  });

  test('paused and off do nothing; settings and sent units survive json', () {
    final rig = field();
    rig.rotation.paused = true;
    rig.rotation.update(const RotationSettings(enabled: true));
    expect(rig.rotation.sent, isEmpty);
    rig.rotation.paused = false;
    rig.rotation.startTurn(me);
    final json = rig.rotation.toJson();
    final (settings, sent, _) = RotationRunner.fromJson(json);
    expect(settings.enabled, isTrue);
    expect(sent['a'], const Position(x: 10, y: 14));
    expect(RotationSettings.fromJson({'retreat': 5}).retreatBelow, 50);
  });

  test('repair: a building the player switches off by hand stays off', () {
    var s = world(testMap(size: 30), [], buildings: [
      Building.create(BuildingType.wall, const Position(x: 12, y: 10), ownerID: me),
    ]);
    final r = RepairRunner(read: () => s, dispatch: (c) {
      final x = executeCommand(s, c);
      if (x.ok) s = x.state;
      return x;
    }, schedule: (f) => f());
    r.update(const RepairSettings(enabled: true));
    final id = s.buildings.first.id;
    expect(s.autoRepair, contains(id));
    final before = s;
    s = executeCommand(s, SetAutoRepair(me, id, false)).state; // the player
    r.observe(before, s);
    expect(r.manualOff, contains(id));
    r.startTurn(me);
    expect(s.autoRepair, isNot(contains(id)));
    // the player switches it on again: no longer remembered
    final b2 = s;
    s = executeCommand(s, SetAutoRepair(me, id, true)).state;
    r.observe(b2, s);
    expect(r.manualOff, isEmpty);
  });
}
