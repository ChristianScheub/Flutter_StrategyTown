import 'package:flutter/widgets.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/settler_runner.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/widgets/settler_chip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

class Rig {
  GameState state;
  late final AutoHarvestRunner harvest;
  late final SettlerRunner settlers;
  final List<AutoNotice> notices = [];

  bool computer = false;

  Rig(this.state) {
    harvest = AutoHarvestRunner(read: () => state, dispatch: _go, schedule: (f) => f());
    settlers = SettlerRunner(
      read: () => state,
      dispatch: _go,
      hasOrder: (id) => harvest.orderOf(id) != null,
      destinationOf: (id) => harvest.orderOf(id)?.destination,
      computerPlays: () => computer,
    )
      ..paused = false
      ..onNotices = notices.addAll;
  }

  ActionResult _go(GameCommand c) {
    final before = state;
    final r = executeCommand(state, c);
    if (r.ok) {
      state = r.state;
      // As in the app: every change of the game is shown to the runner.
      settlers.observe(before, state);
    }
    return r;
  }

  /// The player's own command.
  void byPlayer(GameCommand c) => expect(_go(c).ok, isTrue);

  void newRound() {
    final before = state;
    state = state.copyWith(
        turn: state.turn + 1, units: [for (final u in state.units) u.copyWith(actionsLeft: u.maxActions)]);
    settlers.observe(before, state);
    settlers.startTurn(me);
  }

  Unit unit(String id) => GameState.unitById(state.units, id)!;
  int get cities => state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter).length;
}

/// A city of the player at (10,10) and a free settler 'player-settler' next to it.
Rig game({List<Unit> units = const [], bool war = false}) {
  final s = world(testMap(size: 60), units,
      buildings: [Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me)], war: war);
  return Rig(s.copyWith(units: [
    for (final u in s.units)
      if (u.id == 'player-settler') u.copyWith(position: const Position(x: 11, y: 11)) else u
  ]));
}

const settler = 'player-settler';
const start = Position(x: 11, y: 11);

class MemoryStore implements SaveStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => GameRng.seed(3));

  test('off by default: nothing moves', () {
    final rig = game();
    rig.newRound();
    expect(rig.unit(settler).position, start);
    expect(rig.settlers.enabled, isFalse);
    expect(rig.settlers.toJson(), isNull);
    expect(rig.notices, isEmpty);
  });

  test('switched on, a free settler sets off at once, shows where to, and founds a city', () {
    final rig = game();
    rig.settlers.setEnabled(true);
    expect(rig.unit(settler).position, isNot(start));
    final goal = rig.settlers.goalOf(rig.unit(settler))!;
    expect(rig.settlers.routeOf(rig.state, rig.unit(settler)), isNotNull);
    expect(rig.notices.single.kind, AutoNoticeKind.settling);
    expect(rig.notices.single.text, contains('new site'));
    // The other player's settler is not touched.
    expect(rig.unit('ai-settler').position, const Position(x: 23, y: 0));

    for (var i = 0; i < 20 && rig.cities == 1; i++) {
      rig.newRound();
    }
    expect(rig.cities, 2);
    expect(rig.state.getBuildingAt(goal)?.type, BuildingType.cityCenter);
    expect(rig.notices.last.text, contains('founded'));
    // The settler is gone; the report still knows where it happened.
    expect(RoundReport.fromNotices(rig.state, [rig.notices.last]).single.at, goal);
  });

  test('a settler the player moves is theirs, until they give it back', () {
    final rig = game();
    rig.settlers.setEnabled(true);
    rig.newRound();
    // Moved by hand in the player's own turn, before the autopilot gets to it.
    rig.settlers.paused = true;
    rig.newRound();
    rig.settlers.paused = false;
    final from = rig.unit(settler).position;
    rig.byPlayer(MoveUnit(me, settler, Position(x: from.x, y: from.y + 1)));
    expect(rig.settlers.isByHand(settler), isTrue);
    final here = rig.unit(settler).position;
    rig.newRound();
    rig.newRound();
    expect(rig.unit(settler).position, here);
    expect(rig.settlers.goalOf(rig.unit(settler)), isNull);

    rig.settlers.giveBack(settler);
    expect(rig.settlers.isByHand(settler), isFalse);
    expect(rig.settlers.goalOf(rig.unit(settler)), isNotNull);
  });

  test('"Send to…" wins, also after the settler has arrived', () {
    final rig = game();
    rig.settlers.setEnabled(true);
    const there = Position(x: 30, y: 30);
    expect(rig.harvest.setTravel(settler, there), isNull);
    for (var i = 0; i < 40 && rig.harvest.orderOf(settler) != null; i++) {
      rig.newRound();
      rig.harvest.runTurn();
    }
    expect(rig.unit(settler).position, there);
    rig.newRound();
    rig.newRound();
    expect(rig.unit(settler).position, there);
    expect(rig.settlers.isByHand(settler), isTrue);
    expect(rig.cities, 1);
  });

  test('"By hand" stops it, "Stop all" too', () {
    final rig = game();
    rig.settlers.setEnabled(true);
    rig.settlers.takeOver(settler);
    final here = rig.unit(settler).position;
    rig.newRound();
    expect(rig.unit(settler).position, here);

    final other = game();
    other.settlers.setEnabled(true);
    other.settlers.paused = true;
    final at = other.unit(settler).position;
    other.newRound();
    expect(other.unit(settler).position, at);
  });

  test('a settler that already moved this turn waits for the next one', () {
    final rig = game();
    rig.byPlayer(const MoveUnit(me, settler, Position(x: 11, y: 12)));
    rig.settlers.setEnabled(true);
    expect(rig.unit(settler).position, const Position(x: 11, y: 12));
    rig.newRound();
    expect(rig.unit(settler).position, isNot(const Position(x: 11, y: 12)));
  });

  test('enemies in reach: the settler waits and the report asks for the player', () {
    final rig = game(units: [unitAt(UnitType.knight, 13, 13, owner: 'ai_player', id: 'e')], war: true);
    rig.settlers.setEnabled(true);
    expect(rig.unit(settler).position, start);
    expect(rig.notices.single.kind, AutoNoticeKind.settlerWaits);
    final entry = RoundReport.fromNotices(rig.state, rig.notices).single;
    expect(entry.section, ReportSection.needsYou);
  });

  test('settlers on the way share one line of the report', () {
    final rig = game(units: [unitAt(UnitType.settler, 9, 9, id: 'two')]);
    rig.settlers.setEnabled(true);
    expect(rig.notices.single.text, startsWith('2 settlers on the way'));
    expect(SettlerRunner.numberOf(rig.state, rig.unit(settler)), isNotNull);
  });

  test('a problem is told once, not every round', () {
    final rig = game(units: [unitAt(UnitType.knight, 13, 13, owner: 'ai_player', id: 'e')], war: true);
    rig.settlers.setEnabled(true);
    rig.newRound();
    rig.newRound();
    expect(rig.notices, hasLength(1));
  });

  test('the arrival is told on its own and asks for the player: the last moment to take over', () {
    final rig = game();
    rig.settlers.setEnabled(true);
    for (var i = 0; i < 20 && rig.cities == 1; i++) {
      rig.newRound();
    }
    final arrival = rig.notices.where((n) => n.text.contains('founds a city next turn'));
    expect(arrival, hasLength(1));
    expect(arrival.single.kind, AutoNoticeKind.settlerWaits);
  });

  test('saved and loaded: the switch, the settlers by hand and where they are going', () {
    final rig = game(units: [unitAt(UnitType.settler, 9, 9, id: 'mine')]);
    rig.settlers.takeOver('mine');
    rig.settlers.setEnabled(true);
    final json = rig.settlers.toJson();
    final goal = rig.settlers.goalOf(rig.unit(settler));
    final loaded = Rig(rig.state)..settlers.restore(json);
    expect(loaded.settlers.enabled, isTrue);
    expect(loaded.settlers.isByHand('mine'), isTrue);
    expect(loaded.settlers.goalOf(loaded.unit(settler)), goal);
    loaded.settlers.clearAll();
    expect(loaded.settlers.toJson(), isNull);
  });

  test('saved with the game: saveFor writes it and loadFor brings it back', () async {
    final rig = game(units: [unitAt(UnitType.settler, 9, 9, id: 'mine')]);
    rig.settlers.takeOver('mine');
    rig.settlers.setEnabled(true);
    final store = MemoryStore();
    AutoHarvestSave.areaToSave['settlers'] = rig.settlers.toJson;
    addTearDown(() => AutoHarvestSave.areaToSave.remove('settlers'));
    await AutoHarvestSave.saveFor(store, 'slot');
    await AutoHarvestSave.loadFor(store, 'slot');
    final loaded = Rig(rig.state)..settlers.restore(AutoHarvestSave.pendingAreas!['settlers']);
    AutoHarvestSave.pendingAreas = null;
    expect(loaded.settlers.enabled, isTrue);
    expect(loaded.settlers.isByHand('mine'), isTrue);
    expect(loaded.settlers.goalOf(loaded.unit(settler)), rig.settlers.goalOf(rig.unit(settler)));
    await AutoHarvestSave.deleteFor(store, 'slot');
    expect(store.values, isEmpty);
  });

  test('the computer player\'s moves (full mode) do not take the settler from the autopilot', () {
    final rig = game();
    rig.settlers.setEnabled(true);
    rig.newRound();
    rig.computer = true;
    rig.settlers.paused = true;
    rig.newRound();
    final from = rig.unit(settler).position;
    rig.byPlayer(MoveUnit(me, settler, Position(x: from.x, y: from.y + 1)));
    expect(rig.settlers.isByHand(settler), isFalse);
    rig.computer = false;
    rig.settlers.paused = false;
    // The old site is gone with it.
    expect(rig.settlers.goalOf(rig.unit(settler)), isNull);
  });

  test('switched off and on again, or paused: no old site lingers', () {
    final rig = game();
    rig.settlers.setEnabled(true);
    rig.settlers.paused = true;
    expect(rig.settlers.goalOf(rig.unit(settler)), isNull);
    rig.settlers.paused = false;
    expect(rig.settlers.goalOf(rig.unit(settler)), isNotNull);
    rig.settlers.setEnabled(false);
    expect((rig.settlers.toJson()?['goals'] as Map?) ?? const {}, isEmpty);
  });

  test('"Found city" of a settler brought to its site says next turn', () {
    final s = world(testMap(size: 30), []);
    final tired = s.copyWith(units: [
      for (final u in s.units)
        if (u.id == settler) u.copyWith(actionsLeft: 1) else u
    ]);
    ActionPanel3D panel(String? note) => ActionPanel3D(
          gameState: tired,
          selection: ResolvedSelection(const Selection(unitId: settler), tired),
          details: const SizedBox(),
          onFoundCity: () {},
          onHarvest: () {},
          onBuild: (_) {},
          onTrain: (_) {},
          onUpgrade: () {},
          onRepairWall: () {},
          onLayMine: () {},
          onClose: () {},
          foundNote: note,
        );
    String? blocked(String? note) => ActionPanel3D.actionsFor(tired, panel(note).selection, panel(note))
        .firstWhere((a) => a.id == 'city')
        .blocked;
    expect(blocked(null), isNotNull);
    expect(blocked('Next turn'), 'Next turn');
  });

  test('the distance shown is the length of the way, and "founds next turn" only on the site', () {
    final rig = game();
    void aim(int x, int y) => rig.settlers.restore({
          'players': [me],
          'goals': {
            me: {settler: {'x': x, 'y': y}},
          },
        });
    for (final (x, y) in const [(11, 12), (11, 13), (16, 14)]) {
      aim(x, y);
      final way = PathFinder.path(rig.state, rig.unit(settler), Position(x: x, y: y))!;
      expect(rig.settlers.distanceToGoal(rig.state, rig.unit(settler)), way.length);
    }
    aim(11, 12);
    expect(SettlerChip.statusText(rig.state, rig.settlers, rig.unit(settler)), 'New city site: 1 tile away');
    aim(11, 11);
    expect(SettlerChip.statusText(rig.state, rig.settlers, rig.unit(settler)), 'Founds next turn');
  });

  test('founding costs nothing, so the area takes no part in the order of the money', () {
    expect(HubSettings.free, contains(AutopilotArea.settlers));
    expect(HubSettings.standard.order, isNot(contains(AutopilotArea.settlers)));
    expect(HubSettings.paying, isNot(contains(AutopilotArea.settlers)));
  });
}
