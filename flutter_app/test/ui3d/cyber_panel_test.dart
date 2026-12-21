// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/cyber_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart' as era;

/// The Cyber panel (arsenal concept 6.4, stage 4): the list of the players that can be hacked, its reasons, the price, the line of a hacked
/// player, the research of a hacked target and the tile of the data centre. Derived values only (the texts follow the game state).

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';

/// 'player' (a city, a library, a data centre, `cyber_warfare`) and the rivals 'foe' (two universities at work, `networks`), 'ally' (the
/// same, allied) and 'offline' (no `networks`), round [turn]. [mine] and [foe] are the technologies of 'player' and 'foe'.
GameState world({
  Set<String> mine = const {'computers', 'networks', 'cyber_warfare'},
  Set<String> foe = const {'networks'},
  bool dataCentre = true,
  int turn = 30,
  int foeHackedUntil = 0,
}) {
  final unis = [for (var i = 0; i < 2; i++) Building.create(BuildingType.university, pos(101 + i, 100), ownerID: 'foe')];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        diplomacyDeep: true,
        playerManager: PlayerManager(players: {
          me: Player.human(id: me, name: 'You', resources: ResourcesCollection.initial()),
          'foe': Player.ai(id: 'foe', name: 'Borealis', resources: ResourcesCollection.initial()),
          'ally': Player.ai(id: 'ally', name: 'Aurora', resources: ResourcesCollection.initial()),
          'offline': Player.ai(id: 'offline', name: 'Hermit', resources: ResourcesCollection.initial()),
        }),
        currentPlayerId: me,
        turn: turn,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(0, 100), ownerID: me),
          Building.create(BuildingType.library, pos(0, 101), ownerID: me),
          if (dataCentre) Building.create(BuildingType.dataCentre, pos(1, 100), ownerID: me),
          Building.create(BuildingType.cityCenter, pos(100, 100), ownerID: 'foe'),
          Building.create(BuildingType.library, pos(100, 101), ownerID: 'foe'),
          ...unis,
          Building.create(BuildingType.cityCenter, pos(200, 100), ownerID: 'ally'),
          Building.create(BuildingType.cityCenter, pos(300, 100), ownerID: 'offline'),
        ],
        research: {
          me: PlayerResearch(completed: mine),
          'foe': PlayerResearch(
            completed: foe,
            hackedUntil: foeHackedUntil,
            active: {unis[0].id: const ActiveResearch('artificial_intelligence', 6), unis[1].id: const ActiveResearch('automation', 12)},
          ),
          'ally': const PlayerResearch(completed: {'networks'}),
          'offline': const PlayerResearch(),
        },
      );
  s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, 'ally', const Relation(DiplomaticStatus.alliance, since: 0)));
  var res = ResourcesCollection.empty();
  for (final t in ResourceType.values) {
    res = res.add(t, 100000);
  }
  return s.updatePlayerResources(me, res);
}

Future<ProviderContainer> open(WidgetTester tester, GameState state) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container.read(gameStateProvider.notifier).loadGameState(state);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => Center(child: TextButton(onPressed: () => CyberWindow.show(context), child: const Text('open')))),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  group('the view of the state', () {
    test('only the players with networks are listed, each with its reason: ready, in its cooldown, an ally', () {
      final v = CyberView.of(world(), me);
      expect(v.hasDataCentre, isTrue);
      expect(v.knowsHack, isTrue);
      expect(v.canHack, isTrue);
      expect(v.targets.map((t) => t.id), ['foe', 'ally'], reason: 'the player that stayed offline is not on the list');
      final foe = v.targets.firstWhere((t) => t.id == 'foe');
      expect((foe.canHack, foe.why, foe.cooldownLeft, foe.hackLeft, foe.name), (true, null, 0, 0, 'Borealis'));
      expect(v.targets.firstWhere((t) => t.id == 'ally').why, ActionError.hackTargetInvalid);
      expect(v.price, CyberRules.priceOf());
    });

    test('a target in its cooldown names the rounds, and a hack that runs shows its rounds and the research of the target', () {
      final s = world(foeHackedUntil: 36, turn: 30); // hacked in round 26: the cooldown ends in round 34
      final foe = CyberView.of(s, me).targets.firstWhere((t) => t.id == 'foe');
      expect(foe.why, ActionError.hackCooldown);
      expect(foe.cooldownLeft, 4);
      expect(foe.hackLeft, 6);
      // The research of the target, with the progress of each university: 6 rounds left of the 17 of artificial intelligence, 12 of 15.
      expect(foe.research.map((r) => r.tech), containsAll(['Artificial intelligence', 'Automation']));
      for (final r in foe.research) {
        expect(r.percent, inInclusiveRange(0, 100));
        expect(r.text, contains('${r.percent} %'));
      }
      expect(foe.research.firstWhere((r) => r.tech == 'Artificial intelligence').roundsLeft, 6);
    });

    test('the research of a target shows only while the hack runs, and only to a player that can hack', () {
      expect(CyberView.of(world(foeHackedUntil: 0), me).targets.firstWhere((t) => t.id == 'foe').research, isEmpty);
      expect(CyberView.of(world(foeHackedUntil: 30), me).targets.firstWhere((t) => t.id == 'foe').research, isEmpty, reason: 'the hack ended');
      expect(CyberView.of(world(foeHackedUntil: 36, dataCentre: false), me).targets.firstWhere((t) => t.id == 'foe').research, isEmpty,
          reason: 'without a data centre there is no panel of a hacker');
    });

    test('without a data centre or without cyber_warfare the panel says what is missing and lists nobody as ready', () {
      expect(CyberView.of(world(dataCentre: false), me).canHack, isFalse);
      expect(CyberView.of(world(mine: {'computers', 'networks'}), me).knowsHack, isFalse);
      for (final t in CyberView.of(world(dataCentre: false), me).targets) {
        expect(t.canHack, isFalse);
      }
    });

    test('a hack on the player: the line with the strength and the rounds, the culprit only with cryptography and an incident', () {
      expect(CyberView.slowedLine(world(), me), isNull);
      var s = world();
      s = s.copyWith(research: {...s.research, me: s.researchOf(me).copyWith(hackedUntil: 36)});
      expect(CyberView.slowedLine(s, me), 'Research slowed 30 % for 6 more rounds');
      final v = CyberView.of(s, me);
      expect((v.drag, v.roundsLeft, v.hackedBy, v.resistant), (300, 6, null, false));
      final known = s.copyWith(research: {...s.research, me: s.researchOf(me).copyWith(completed: {...s.researchOf(me).completed, 'cryptography'}, hackedUntil: 31)});
      final told = known.copyWith(
        diplomacy: known.diplomacy.copyWith(incidents: [const Incident(IncidentKind.cyberAttack, 'foe', me, 21)]),
      );
      expect(CyberView.slowedLine(told, me), 'Research slowed 15 % for 1 more round, by Borealis');
      expect(CyberView.of(told, me).hackedBy, 'Borealis');
      // Without the incident nobody is named, with cryptography too.
      expect(CyberView.slowedLine(known, me), 'Research slowed 15 % for 1 more round');
      // An incident of an earlier hack does not name the author of this one.
      final old = known.copyWith(diplomacy: known.diplomacy.copyWith(incidents: [const Incident(IncidentKind.cyberAttack, 'foe', me, 3)]));
      expect(CyberView.of(old, me).hackedBy, isNull);
    });

    test('what a hack on the player would do: 30 % with nothing, 15 % with cryptography, 7.5 % with firewalls too', () {
      int ifHacked(Set<String> done) => CyberView.of(world(mine: {'networks', ...done}), me).dragIfHacked;
      expect([ifHacked({}), ifHacked({'cryptography'}), ifHacked({'cryptography', 'firewalls'})], [300, 150, 75]);
      expect([for (final p in [300, 150, 75, 0]) CyberView.percent(p)], ['30 %', '15 %', '7.5 %', '0 %']);
    });
  });

  group('the window', () {
    testWidgets('lists the targets with their state, and a tap on Hack sends the command, then shows the research of the target', (tester) async {
      final c = await open(tester, world());
      expect(find.byKey(const ValueKey('cyberWindow')), findsOneWidget);
      expect(find.byKey(const ValueKey('cyberTarget-foe')), findsOneWidget);
      expect(find.byKey(const ValueKey('cyberTarget-ally')), findsOneWidget);
      expect(find.byKey(const ValueKey('cyberTarget-offline')), findsNothing);
      expect(find.byKey(const ValueKey('cyberFull')), findsOneWidget);
      expect(find.textContaining('A hack on you would slow it by 30 %'), findsOneWidget);
      FilledButton hackButton(String id) => tester.widget<FilledButton>(find.byKey(ValueKey('cyberHack-$id')));
      expect(hackButton('foe').onPressed, isNotNull);
      expect(hackButton('ally').onPressed, isNull);
      expect(find.text('An ally cannot be hacked'), findsOneWidget);
      expect(find.byKey(const ValueKey('cyberResearch-foe-Automation')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('cyberHack-foe')));
      await tester.pumpAndSettle();
      final after = c.read(gameStateProvider);
      expect(after.researchOf('foe').hackedUntil, 40);
      // What the hack costs is gone, and the panel now shows the running hack, its cooldown and the research of the target.
      for (final e in CyberRules.priceOf().entries) {
        expect(after.getPlayerResources(me).getAmount(e.key), 100000 - e.value);
      }
      expect(find.text('Hacked: its research is slowed for 10 more rounds'), findsOneWidget);
      expect(hackButton('foe').onPressed, isNull, reason: 'the cooldown: again in 8 rounds');
      expect(find.byKey(const ValueKey('cyberResearch-foe-Automation')), findsOneWidget);
      expect(find.byKey(const ValueKey('cyberResearch-foe-Artificial intelligence')), findsOneWidget);
      expect(find.textContaining('Research of Borealis: Automation'), findsOneWidget);
    });

    testWidgets('without a data centre it says what to do, and the line of a hack on the player shows at the top', (tester) async {
      var s = world(dataCentre: false, mine: {'computers', 'networks'});
      s = s.copyWith(research: {...s.research, me: s.researchOf(me).copyWith(hackedUntil: 34)});
      await open(tester, s);
      expect(find.byKey(const ValueKey('cyberMissing')), findsOneWidget);
      expect(find.textContaining('Research Cyber warfare'), findsOneWidget);
      expect(find.textContaining('Build a data centre'), findsOneWidget);
      expect(find.byKey(const ValueKey('cyberTarget-foe')), findsNothing);
      expect(find.byKey(const ValueKey('cyberSlowed')), findsOneWidget);
      expect(find.text('Research slowed 30 % for 4 more rounds'), findsOneWidget);
      expect(find.textContaining('Research Cryptography'), findsOneWidget);
    });
  });

  group('the tile of the data centre', () {
    ActionPanel3D panel(GameState s, Selection sel, {VoidCallback? onCyber}) => ActionPanel3D(
          gameState: s,
          selection: ResolvedSelection(sel, s),
          details: const Text('CLASSIC'),
          onFoundCity: () {},
          onHarvest: () {},
          onBuild: (_) {},
          onTrain: (_) {},
          onUpgrade: () {},
          onRepairWall: () {},
          onLayMine: () {},
          onClose: () {},
          onCyber: onCyber,
        );

    List<PanelAction> actions(GameState s, Building b, {VoidCallback? onCyber}) {
      final sel = Selection(buildingId: b.id);
      return ActionPanel3D.actionsFor(s, ResolvedSelection(sel, s), panel(s, sel, onCyber: onCyber));
    }

    test('an own data centre offers the Cyber panel; other buildings do not, and without the callback there is no tile', () {
      final s = world();
      final dc = s.buildings.firstWhere((b) => b.type == BuildingType.dataCentre);
      var opened = 0;
      final tile = actions(s, dc, onCyber: () => opened++).singleWhere((a) => a.id == 'cyber');
      expect((tile.label, tile.enabled), ('Cyber', true));
      tile.onPressed();
      expect(opened, 1);
      expect(actions(s, dc).where((a) => a.id == 'cyber'), isEmpty);
      final library = s.buildings.firstWhere((b) => b.type == BuildingType.library && b.ownerID == me);
      expect(actions(s, library, onCyber: () {}).where((a) => a.id == 'cyber'), isEmpty);
    });
  });

  group('where the player is told', () {
    GameState hackedWorld({int until = 14}) {
      final s = era.eraWorld(turn: 10, research: {'h': era.upToEra(3), 'a': era.upToEra(2), 'b': era.upToEra(2), 'c': era.upToEra(2)});
      return s.copyWith(research: {...s.research, 'h': s.researchOf('h').copyWith(hackedUntil: until)});
    }

    testWidgets('the research view carries a banner while a hack on the research runs, and none otherwise', (tester) async {
      Future<void> open(GameState state) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.read(gameStateProvider.notifier).loadGameState(state);
        await tester.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: const TechTree3D()),
        ));
        await tester.pumpAndSettle();
      }

      await open(hackedWorld());
      expect(find.byKey(const ValueKey('hackBanner')), findsOneWidget);
      expect(find.text('Research slowed 30 % for 4 more rounds'), findsOneWidget);
      await open(hackedWorld(until: 10)); // over in round 10
      expect(find.byKey(const ValueKey('hackBanner')), findsNothing);
      await open(era.eraWorld(turn: 10));
      expect(find.byKey(const ValueKey('hackBanner')), findsNothing);
    });

    test('the round report says it once, in the section of the attacks, when a hack begins or is renewed', () {
      final before = hackedWorld(until: 0);
      final after = hackedWorld(until: 14);
      final entries = RoundReport.between(before, after, 'h').of(ReportSection.underAttack);
      final line = entries.where((e) => e.text.startsWith('Research slowed'));
      expect(line, hasLength(1));
      expect(line.single.text, contains('30 % for 4 more rounds'));
      expect(line.single.text, contains('Cryptography'), reason: 'a player without it is told what halves a hack and names the culprit');
      expect(line.single.place, 'Your research');
      // The same hack a round later is no news; one that was renewed is.
      expect(RoundReport.between(after, hackedWorld(until: 14), 'h').entries.where((e) => e.text.startsWith('Research slowed')), isEmpty);
      expect(RoundReport.between(after, hackedWorld(until: 22), 'h').entries.where((e) => e.text.startsWith('Research slowed')), hasLength(1));
      // Nobody is told about a hack on somebody else.
      expect(RoundReport.between(before, after, 'a').entries.where((e) => e.text.startsWith('Research slowed')), isEmpty);
    });
  });
}
