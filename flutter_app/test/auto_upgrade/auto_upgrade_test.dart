import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_provider.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_runner.dart';
import 'package:flutter_city_frontend/services/auto_upgrade/auto_upgrade_settings.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

/// A farm, mine or lumber camp of [owner] at [level] with a fixed id.
Building producer(BuildingType type, int level, String id, {String owner = 'player', int slot = 0}) {
  final at = Position(x: 2 + slot % 11, y: 2 + slot ~/ 11);
  Building b = switch (type) {
    BuildingType.farm => Farm.create(at, ownerID: owner),
    BuildingType.lumberCamp => LumberCamp.create(at, ownerID: owner),
    _ => Mine.create(at, ownerID: owner),
  };
  while (b.level < level) {
    b = b.upgrade();
  }
  return b.copyWith(id: id);
}

GameState rich(List<Building> buildings, {int amount = 1000000, String current = 'player'}) {
  var s = world(testMap(), const [], buildings: buildings);
  s = s.updatePlayerResources(
      'player', ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: amount)}));
  return current == 'player' ? s : s.copyWith(currentPlayerId: current);
}

GameState withStock(GameState s, Map<ResourceType, int> amounts) => s.updatePlayerResources(
    'player',
    ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: amounts[t] ?? 0)}));

/// A stand-in for the game screen: commands through the executor, every
/// change handed to the runner as the screen's listener does.
class FakeGame {
  GameState state;
  final List<GameCommand> given = [];
  final List<AutoNotice> told = [];
  late final AutoUpgradeRunner runner;

  FakeGame(this.state) {
    runner = AutoUpgradeRunner(read: () => state, dispatch: _dispatch, schedule: (f) => f())..onNotices = told.addAll;
  }

  ActionResult _dispatch(GameCommand c) {
    final r = executeCommand(state, c);
    if (r.ok) {
      given.add(c);
      set(r.state);
    }
    return r;
  }

  void set(GameState next) {
    final before = state;
    state = next;
    autoUpgradeOnGameChanged(runner, before, next);
  }

  void endTurn() => set(TurnService.finishRound(state));

  Building b(String id) => state.buildings.firstWhere((x) => x.id == id);

  List<String> get upgraded => [for (final c in given) (c as UpgradeBuilding).buildingId];
}

AutoUpgradeSettings all({int payback = 30, int perRound = 3}) =>
    AutoUpgradeSettings(types: AutoUpgradeSettings.kinds.toSet(), maxPayback: payback, perRound: perRound);

void main() {
  test('default is off', () {
    expect(AutoUpgradeSettings.off.isOn, isFalse);
    expect(AutoUpgradeSettings.off.maxPayback, 60);
    expect(AutoUpgradeSettings.off.perRound, 3);
    final g = FakeGame(rich([producer(BuildingType.mine, 1, 'm1')]));
    g.endTurn();
    expect(g.given, isEmpty);
  });

  test('saved late-game cap upgrades exactly 100 distinct buildings per round', () {
    expect(AutoUpgradeSettings.perRoundChoices.last, 100);
    final settings = AutoUpgradeSettings.fromJson(all(perRound: 100).toJson());
    expect(settings.perRound, 100);
    final g = FakeGame(rich([
      for (var i = 0; i < 101; i++) producer(BuildingType.mine, 1, 'mine$i', slot: i),
    ]));
    g.runner.update(settings);
    expect(g.upgraded, hasLength(100));
    expect(g.upgraded.toSet(), hasLength(100));
    expect(g.state.buildings.where((b) => b.level == 1), hasLength(1));
  });

  test('picks the quickest payback first and stops at the cap', () {
    // paybacks: mine6 2.8, lumber6 4.0, farm6 5.2, mine1 7.8
    final g = FakeGame(rich([
      producer(BuildingType.mine, 1, 'm1', slot: 0),
      producer(BuildingType.farm, 6, 'f6', slot: 1),
      producer(BuildingType.lumberCamp, 6, 'l6', slot: 2),
      producer(BuildingType.mine, 6, 'm6', slot: 3),
    ]));
    g.runner.update(all(perRound: 3));
    expect(g.upgraded, ['m6', 'l6', 'f6']);
    expect(g.b('m6').level, 7);
    expect(g.b('m1').level, 1);
    expect(g.told.single.kind, AutoNoticeKind.upgraded);
    expect(g.told.single.text, 'Auto-upgrade: 1 farm to level 7, 1 mine to level 7, 1 lumber camp to level 7 (limit 3 a round)');
  });

  test('a cap of 1 does one upgrade; the next round the next one', () {
    final g = FakeGame(rich([
      producer(BuildingType.mine, 6, 'm6', slot: 0),
      producer(BuildingType.lumberCamp, 6, 'l6', slot: 1),
    ]));
    g.runner.update(all(perRound: 1));
    expect(g.upgraded, ['m6']);
    g.endTurn();
    // m6 is level 7 now (payback 5.9 > l6 4.0): the lumber camp comes first.
    expect(g.upgraded, ['m6', 'l6']);
  });

  test('the payback limit leaves slow upgrades alone and says why', () {
    final g = FakeGame(rich([producer(BuildingType.farm, 20, 'f20')]));
    g.runner.update(all(payback: 20));
    expect(g.given, isEmpty);
    expect(g.told.single.kind, AutoNoticeKind.upgradeIdle);
    expect(g.told.single.text, 'Auto-upgrade: nothing done, every upgrade pays back in more than 20 rounds');
    g.runner.update(all(payback: 45)); // the farm of level 20 pays back in 41 rounds
    expect(g.given, isEmpty, reason: 'this round is done');
    g.endTurn();
    expect(g.upgraded, ['f20']);
  });

  test('only the chosen types are raised', () {
    final g = FakeGame(rich([
      producer(BuildingType.mine, 6, 'm6', slot: 0),
      producer(BuildingType.farm, 6, 'f6', slot: 1),
    ]));
    g.runner.update(const AutoUpgradeSettings().withType(BuildingType.farm, true));
    expect(g.upgraded, ['f6']);
  });

  test('what it cannot pay it leaves, and says so', () {
    final g = FakeGame(withStock(rich([producer(BuildingType.lumberCamp, 1, 'l1')]), {ResourceType.stone: 10}));
    g.runner.update(all());
    expect(g.given, isEmpty);
    expect(g.told.single.text, 'Auto-upgrade: nothing done, nothing affordable yet');
  });

  test('a quarter of each resource stays in the store', () {
    // The lumber camp costs 39 stone. With 50 stone 12 must stay: 11 would be left.
    final poor = withStock(rich([producer(BuildingType.lumberCamp, 1, 'l1')]), {ResourceType.stone: 50});
    final g = FakeGame(poor);
    g.runner.update(all());
    expect(g.given, isEmpty);
    expect(g.told.single.text, contains('reserve'));
    // With 52 stone 13 stay and 13 are left: done.
    final g2 = FakeGame(withStock(poor, {ResourceType.stone: 52}));
    g2.runner.update(all());
    expect(g2.upgraded, ['l1']);
    // The reserve is counted on the start of the round: the second upgrade
    // that would dig into it is left.
    final g3 = FakeGame(withStock(
        rich([producer(BuildingType.lumberCamp, 1, 'a', slot: 0), producer(BuildingType.lumberCamp, 1, 'b', slot: 1)]),
        {ResourceType.stone: 100}));
    g3.runner.update(all());
    expect(g3.upgraded, ['a'], reason: '100 - 39 - 39 = 22 left, a quarter (25) is not');
    expect(g3.told.single.text, 'Auto-upgrade: 1 lumber camp to level 2');
  });

  test('no upgrade for a computer player, nor when it is not the human turn', () {
    final ai = FakeGame(rich([producer(BuildingType.mine, 6, 'm6')], current: 'ai_player'));
    ai.runner.update(all());
    expect(ai.given, isEmpty);
    expect(ai.told, isEmpty);
    // The computer player's own mines are never touched on the human turn either.
    final g = FakeGame(rich([
      producer(BuildingType.mine, 6, 'mine-ai', owner: 'ai_player', slot: 0),
      producer(BuildingType.mine, 6, 'mine-me', slot: 1),
    ]));
    g.runner.update(all());
    expect(g.upgraded, ['mine-me']);
  });

  test('it works at the start of each human turn, once', () {
    final g = FakeGame(rich([producer(BuildingType.mine, 6, 'm6')]));
    g.runner.update(all(perRound: 1));
    expect(g.given.length, 1);
    g.runner.update(all(perRound: 1).withLimits(maxPayback: 45));
    expect(g.given.length, 1, reason: 'this round is done');
    g.endTurn();
    expect(g.given.length, 2);
    g.endTurn();
    expect(g.given.length, 3);
  });

  test('an upgrade by hand is no conflict: the building is looked at anew', () {
    final g = FakeGame(rich([producer(BuildingType.mine, 6, 'm6')]));
    final r = executeCommand(g.state, const UpgradeBuilding('player', 'm6'));
    g.set(r.state); // by hand: level 7
    g.runner.update(all());
    expect(g.upgraded, ['m6']);
    expect(g.b('m6').level, 8, reason: 'one upgrade by hand, one by the order, none twice');
  });

  test('the same state gives the same upgrades (deterministic)', () {
    List<String> run() {
      final g = FakeGame(rich([
        for (var i = 0; i < 6; i++) producer(BuildingType.mine, 6, 'mine-$i', slot: i),
        for (var i = 0; i < 6; i++) producer(BuildingType.farm, 6, 'farm-$i', slot: 6 + i),
      ]));
      g.runner.update(all(perRound: 8));
      g.endTurn();
      return g.upgraded;
    }

    expect(run(), run());
    expect(run().length, 16);
  });

  test('a new game or going back in time starts with the default (off)', () {
    final g = FakeGame(rich([producer(BuildingType.mine, 6, 'm6')]));
    g.runner.update(all());
    expect(g.runner.settings.isOn, isTrue);
    g.set(g.state.copyWith(turn: 1));
    expect(g.runner.settings.isOn, isFalse);
  });

  group('the round report', () {
    test('the line is a done entry', () {
      final s = rich([producer(BuildingType.mine, 6, 'm6')]);
      final e = RoundReport.fromNotices(s, const [
        AutoNotice('', AutoNoticeKind.upgraded, 'Auto-upgrade: 3 mines to level 12, 2 lumber camps to level 9'),
      ]);
      expect(e.single.section, ReportSection.done);
      expect(e.single.text, 'Auto-upgrade: 3 mines to level 12, 2 lumber camps to level 9');
      final idle = RoundReport.fromNotices(
          s, const [AutoNotice('', AutoNoticeKind.upgradeIdle, 'Auto-upgrade: nothing done, nothing affordable yet')]);
      expect(idle.single.section, ReportSection.done);
    });

    test('levels read "to level 12" or "to levels 8-12"', () {
      const r = AutoUpgradeResult(
          upgrades: [(BuildingType.mine, 12), (BuildingType.mine, 12), (BuildingType.mine, 12), (BuildingType.lumberCamp, 8), (BuildingType.lumberCamp, 9)],
          eligible: 9,
          withinLimit: 9,
          tooDear: 0,
          reserved: 0,
          capped: false,
          limit: 30,
          cap: 8);
      expect(r.message, 'Auto-upgrade: 3 mines to level 12, 2 lumber camps to levels 8-9');
    });

    test('nothing to raise: no line at all', () {
      final g = FakeGame(rich(const []));
      g.runner.update(all());
      expect(g.told, isEmpty);
    });
  });

  group('saving', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SaveGameService.exploredToSave = null;
      SaveGameService.pendingExplored = null;
      AutoHarvestSave.ordersToSave = null;
      AutoHarvestSave.pendingOrders = null;
      AutoHarvestSave.upgradeToSave = null;
      AutoHarvestSave.pendingUpgrade = null;
    });

    Future<String> onlyKey() async => (await SaveGameService.getSaveList()).single['key'] as String;

    test('settings are saved with the game and loaded again', () async {
      final game = rich([producer(BuildingType.mine, 6, 'm6')]);
      final set = AutoUpgradeSettings(types: {BuildingType.mine, BuildingType.farm}, maxPayback: 45, perRound: 5);
      AutoHarvestSave.upgradeToSave = () => set;
      expect(await SaveGameService.saveGame(game, name: 'a'), isTrue);
      final key = await onlyKey();
      final loaded = await SaveGameService.loadGame(key);
      expect(loaded, isNotNull);
      expect(AutoHarvestSave.pendingUpgrade, set);
      final g = FakeGame(game);
      g.set(loaded!); // pending settings are handed over
      expect(g.runner.settings, set);
      // Deleting the save takes the settings with it.
      await SaveGameService.deleteSave(key);
      expect((await SharedPreferences.getInstance()).getString(AutoHarvestSave.upgradeKeyFor(key)), isNull);
    });

    test('a save without an entry loads with it off; off writes nothing', () async {
      final game = rich([producer(BuildingType.mine, 6, 'm6')]);
      AutoHarvestSave.upgradeToSave = () => AutoUpgradeSettings.off;
      await SaveGameService.saveGame(game, name: 'a');
      final key = await onlyKey();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AutoHarvestSave.upgradeKeyFor(key)), isNull);
      await SaveGameService.loadGame(key);
      expect(AutoHarvestSave.pendingUpgrade, AutoUpgradeSettings.off);
    });

    test('unreadable settings fall back to the default', () {
      expect(AutoUpgradeSettings.fromJson('x'), AutoUpgradeSettings.off);
      final s = AutoUpgradeSettings.fromJson({'types': ['mine', 'castle'], 'maxPayback': -4, 'perRound': 'many'});
      expect(s.types, {BuildingType.mine});
      expect(s.maxPayback, 60);
      expect(s.perRound, 3);
    });
  });
}
