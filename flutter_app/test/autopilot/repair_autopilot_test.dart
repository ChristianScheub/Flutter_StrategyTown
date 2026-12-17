// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/repair_settings.dart';
import 'package:flutter_city_frontend/widgets/repair_autopilot_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

GameState town() => world(testMap(size: 30), [], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
      Building.create(BuildingType.wall, const Position(x: 12, y: 10), ownerID: me),
      Building.create(BuildingType.defensiveTower, const Position(x: 13, y: 10), ownerID: me),
      Building.create(BuildingType.library, const Position(x: 10, y: 12), ownerID: me),
      Building.create(BuildingType.mill, const Position(x: 11, y: 12), ownerID: me),
    ]);

RepairRunner runnerFor(GameState Function() read, void Function(GameState) set) => RepairRunner(
    read: read,
    dispatch: (c) {
      final r = executeCommand(read(), c);
      if (r.ok) set(r.state);
      return r;
    },
    schedule: (f) => f());

void main() {
  test('settings: default off and all, json round trip, junk falls back', () {
    expect(RepairSettings.off.enabled, isFalse);
    expect(RepairSettings.off.scope, RepairScope.all);
    const s = RepairSettings(enabled: true, scope: RepairScope.defence);
    expect(RepairSettings.fromJson(s.toJson()), s);
    expect(RepairSettings.fromJson('x'), RepairSettings.off);
    expect(RepairScope.defence.covers(BuildingType.wall), isTrue);
    expect(RepairScope.defence.covers(BuildingType.library), isFalse);
    expect(RepairScope.economy.covers(BuildingType.library), isTrue);
    expect(RepairScope.economy.covers(BuildingType.defensiveTower), isFalse);
    expect(RepairScope.all.covers(BuildingType.farm), isTrue);
  });

  test('switching on sets the self-repair of the buildings in scope, and only those', () {
    var s = town();
    final r = runnerFor(() => s, (n) => s = n);
    r.update(const RepairSettings(enabled: true, scope: RepairScope.defence));
    final set = s.autoRepair;
    for (final b in s.buildings) {
      expect(set.contains(b.id), RepairScope.defence.covers(b.type), reason: b.type.name);
    }
    expect(r.counts(s, me), (3, 3));
  });

  test('all: every building; a building built later is set at once', () {
    var s = town();
    final r = runnerFor(() => s, (n) => s = n);
    r.update(const RepairSettings(enabled: true));
    expect(s.autoRepair.length, s.buildings.length);
    final before = s;
    s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.farm, const Position(x: 15, y: 15), ownerID: me)]);
    r.observe(before, s);
    expect(s.autoRepair.length, s.buildings.length);
  });

  test('off and paused do nothing; other players\' buildings are left alone', () {
    var s = town();
    final r = runnerFor(() => s, (n) => s = n);
    r.update(const RepairSettings(enabled: false));
    expect(s.autoRepair, isEmpty);
    r.paused = true;
    r.update(const RepairSettings(enabled: true));
    expect(s.autoRepair, isEmpty);
    r.paused = false;
    s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.farm, const Position(x: 20, y: 20), ownerID: 'ai_player')]);
    r.startTurn(me);
    expect(s.buildings.where((b) => b.ownerID == 'ai_player').every((b) => !s.autoRepair.contains(b.id)), isTrue);
  });

  test('the repair area is in the hub order, last by default, and an old save without it gets it at the end', () {
    expect(HubSettings.defaultOrder.last, AutopilotArea.rotation);
    final old = HubSettings.fromJson({'order': ['upgrades', 'workers', 'research', 'architects', 'training']});
    expect(old.order.last, AutopilotArea.rotation);
    expect(old.order.contains(AutopilotArea.repair), isTrue);
  });

  test('saving: json is null when off, and restores', () {
    final s = town();
    final r = runnerFor(() => s, (_) {});
    expect(r.toJson(), isNull);
    r.restore(const RepairSettings(enabled: true, scope: RepairScope.economy));
    final other = runnerFor(() => s, (_) {})..restore(RepairSettings.fromJson(r.toJson()));
    expect(other.settings.scope, RepairScope.economy);
  });

  testWidgets('the window switches on and picks the scope', (tester) async {
    var s = town();
    final r = runnerFor(() => s, (n) => s = n);
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [repairAutopilotProvider.overrideWith((ref) => r)],
      child: const MaterialApp(home: RepairAutopilotSheet()),
    ));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('repairOn')));
    await tester.pump();
    expect(r.settings.enabled, isTrue);
    await tester.tap(find.byKey(const ValueKey('repairScope-defence')));
    await tester.pump();
    expect(r.settings.scope, RepairScope.defence);
  });
}
