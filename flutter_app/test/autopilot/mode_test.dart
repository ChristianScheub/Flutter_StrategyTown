// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/round_digest.dart';
import 'package:flutter_city_frontend/ui3d/hud/autopilot_hub.dart';
import 'package:flutter_city_frontend/ui3d/hud/mode_chip.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_digest_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

GameState town() => world(testMap(size: 30), [unitAt(UnitType.farmer, 5, 5, id: 'f')], buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: me),
    ]);

void main() {
  group('settings', () {
    test('a new game starts by hand; a save from before the modes keeps its areas (selective)', () {
      expect(HubSettings.standard.mode, ControlMode.manual);
      expect(HubSettings.standard.areasPaused, isTrue);
      expect(HubSettings.standard.isDefault, isTrue);
      final old = HubSettings.fromJson({'paused': false, 'order': ['workers']});
      expect(old.mode, ControlMode.selective);
      expect(old.areasPaused, isFalse);
      expect(old.withPaused(true).areasPaused, isTrue);
      expect(HubSettings.standard.withMode(ControlMode.full).areasPaused, isTrue);
    });

    test('json round trip with the full settings', () {
      final s = HubSettings.standard
          .withMode(ControlMode.full)
          .withFull(const FullSettings(level: 'easy', doctrine: 'turtle', handBack: 40));
      final back = HubSettings.fromJson(s.toJson());
      expect(back, s);
      expect(back.full.handBack, 40);
      expect(FullSettings.fromJson('junk'), const FullSettings());
      expect(FullSettings.fromJson({'handBack': -3}).handBack, isNull);
    });
  });

  group('digest', () {
    test('says what happened: units trained, buildings built, moved, resources', () {
      final before = town();
      var after = executeCommand(before, TrainUnit(me, before.buildings.first.id, UnitType.farmer)).state;
      after = after.copyWith(units: [for (final u in after.units) u.id == 'f' ? u.copyWith(position: const Position(x: 6, y: 5)) : u]);
      final d = RoundDigest.between(before, after, me);
      expect(d.trained.values.fold(0, (a, b) => a + b), 1);
      expect(d.moved, 1);
      expect(d.resources, isNotEmpty);
      expect(d.isEmpty, isFalse);
      final lines = d.lines();
      expect(lines.map((l) => l.$1), containsAll(['Training', 'Army and units']));
      expect(RoundDigest.between(before, before, me).isEmpty, isTrue);
    });

    test('counts as built only my buildings that did not stand before, in the order they stand now', () {
      Building at(BuildingType type, int x, {String owner = me}) => Building.create(type, Position(x: x, y: 1), ownerID: owner);
      final kept = at(BuildingType.farm, 1), taken = at(BuildingType.mine, 2, owner: 'rival');
      final before = town().copyWith(buildings: [kept, taken]);
      final after = before.copyWith(buildings: [
        at(BuildingType.library, 3),
        kept,
        taken.copyWith(ownerID: me), // captured, not built
        at(BuildingType.farm, 4),
        at(BuildingType.barracks, 5, owner: 'rival'),
        at(BuildingType.library, 6),
      ]);
      final built = RoundDigest.between(before, after, me).built;
      final library = BuildingSpecs.of(BuildingType.library).name, farm = BuildingSpecs.of(BuildingType.farm).name;
      expect(built.entries.map((e) => (e.key, e.value)), [(library, 2), (farm, 1)]);
    });
  });

  group('the runner', () {
    ModeRunner build(GameState Function() read, HubSettings Function() get, void Function(HubSettings) set,
        {required List<String> log, GameState Function(GameState)? play}) {
      var state = read();
      return ModeRunner(
        read: () => state,
        settings: get,
        setSettings: set,
        playSide: (id, full) {
          log.add('play ${full.level}/${full.doctrine}');
          state = play != null ? play(state) : state;
          return true;
        },
        releaseSide: (id) => log.add('release'),
        endTurn: () async => log.add('end'),
        schedule: (f) => f(),
      );
    }

    test('hand over plays this round at once and waits for the confirmation; confirm ends the round', () {
      var hub = HubSettings.standard;
      final log = <String>[];
      final r = build(town, () => hub, (h) => hub = h, log: log, play: (s) => s.copyWith(units: [...s.units, unitAt(UnitType.farmer, 1, 1, id: 'new')]));
      r.handOver(const FullSettings(level: 'hardRules', doctrine: 'turtle'));
      expect(hub.mode, ControlMode.full);
      expect(log, ['play hardRules/turtle']);
      expect(r.pending, isNotNull);
      expect(r.pending!.trained.isNotEmpty, isTrue);
      r.confirm();
      expect(r.pending, isNull);
      expect(log.last, 'end');
    });

    test('a round is played once; run 5 rounds skips the digests of the next four', () {
      var hub = HubSettings.standard.withMode(ControlMode.full);
      final log = <String>[];
      var state = town();
      final r = ModeRunner(
        read: () => state,
        settings: () => hub,
        setSettings: (h) => hub = h,
        playSide: (id, full) {
          log.add('play');
          return true;
        },
        releaseSide: (id) {},
        endTurn: () async => log.add('end'),
        schedule: (f) => f(),
      );
      r.startRound();
      r.startRound(); // the same round: not again
      expect(log, ['play']);
      r.confirm(runRounds: 5);
      expect(r.skipLeft, 4);
      state = state.copyWith(turn: state.turn + 1);
      r.startRound();
      expect(log, ['play', 'end', 'play', 'end']); // played, digest skipped, ended
      expect(r.skipLeft, 3);
      expect(r.pending, isNull);
    });

    test('take over: the mode changes, the computer logic is released, nothing waits', () {
      var hub = HubSettings.standard.withMode(ControlMode.full);
      final log = <String>[];
      final r = build(town, () => hub, (h) => hub = h, log: log);
      r.startRound();
      r.takeOver(ControlMode.selective);
      expect(hub.mode, ControlMode.selective);
      expect(r.pending, isNull);
      expect(log.last, 'release');
      r.startRound(); // not full any more: nothing plays
      expect(log.where((l) => l.startsWith('play')).length, 1);
    });

    test('the hand-back round gives the side back by hand', () {
      var hub = HubSettings.standard.withMode(ControlMode.full).withFull(const FullSettings(handBack: 3));
      final log = <String>[];
      final r = build(town, () => hub, (h) => hub = h, log: log); // town() is round 3
      r.startRound();
      expect(hub.mode, ControlMode.manual);
      expect(r.handedBackAt, 3);
      expect(log.where((l) => l.startsWith('play')), isEmpty);
    });

    test('observe plays at a new turn of the human in full mode only', () {
      var hub = HubSettings.standard.withMode(ControlMode.full);
      final log = <String>[];
      final s = town();
      final r = build(() => s, () => hub, (h) => hub = h, log: log);
      r.observe(s, s.copyWith(turn: s.turn + 1));
      expect(log.where((l) => l.startsWith('play')).length, 1);
      hub = HubSettings.standard;
      final r2 = build(() => s, () => hub, (h) => hub = h, log: log);
      r2.observe(s, s.copyWith(turn: s.turn + 1));
      expect(log.where((l) => l.startsWith('play')).length, 1);
    });
  });

  testWidgets('the hub: manual invites, full is a draft with the levels without a head start, hand over switches', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AutopilotHub())));
    await tester.pump();
    final c = ProviderScope.containerOf(tester.element(find.byType(AutopilotHub)));
    expect(find.byKey(const ValueKey('hubManualText')), findsOneWidget);
    expect(find.byKey(const ValueKey('hubArea-workers')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('hubMode-selective')));
    await tester.pump();
    expect(c.read(autopilotHubProvider).settings.mode, ControlMode.selective);
    expect(find.byKey(const ValueKey('hubArea-workers')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hubMode-full')));
    await tester.pump();
    expect(c.read(autopilotHubProvider).settings.mode, ControlMode.selective); // a draft only
    expect(find.byKey(const ValueKey('fullLevel-veryEasy')), findsOneWidget);
    expect(find.byKey(const ValueKey('fullLevel-easy')), findsOneWidget);
    expect(find.byKey(const ValueKey('fullLevel-hardRules')), findsOneWidget);
    expect(find.byKey(const ValueKey('fullLevel-medium')), findsNothing);
    expect(find.byKey(const ValueKey('fullLevel-mediumEnhanced')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('fullStyle-turtle')));
    await tester.pump();
    expect(c.read(autopilotHubProvider).settings.full.doctrine, 'turtle');
    await tester.tap(find.byKey(const ValueKey('fullLevel-easy')));
    await tester.pump();
    expect(c.read(autopilotHubProvider).settings.full.level, 'easy');
    expect(find.byKey(const ValueKey('fullHandOver')), findsOneWidget);
  });

  testWidgets('the digest sheet: what was done, and the three ways on', (tester) async {
    var hub = HubSettings.standard.withMode(ControlMode.full);
    final log = <String>[];
    var state = town();
    final runner = ModeRunner(
      read: () => state,
      settings: () => hub,
      setSettings: (h) => hub = h,
      playSide: (id, full) => true,
      releaseSide: (id) => log.add('release'),
      endTurn: () async => log.add('end'),
      schedule: (f) => f(),
    )..pending = RoundDigest(round: 3, trained: const {'Farmer': 2}, built: const {'Library': 1}, threats: const {'Rival': 3});
    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [modeRunnerProvider.overrideWith((ref) => runner)],
      child: const MaterialApp(home: RoundDigestSheet()),
    ));
    await tester.pump();
    expect(find.text('2 × Farmer'), findsOneWidget);
    expect(find.text('1 × Library'), findsOneWidget);
    expect(find.byKey(const ValueKey('digestThreats')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('digestConfirm')));
    await tester.pump();
    expect(log, ['end']);
  });

  testWidgets('the chip shows the mode', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: Scaffold(body: Center(child: ModeChip())))));
    await tester.pump();
    expect(find.text('Manual'), findsOneWidget);
    final c = ProviderScope.containerOf(tester.element(find.byType(ModeChip)));
    c.read(autopilotHubProvider).update(c.read(autopilotHubProvider).settings.withMode(ControlMode.selective));
    await tester.pump();
    expect(find.text('Selective'), findsOneWidget);
    c.read(autopilotHubProvider).update(c.read(autopilotHubProvider).settings.withMode(ControlMode.full));
    await tester.pump();
    expect(find.textContaining('Full ·'), findsOneWidget);
  });
}
