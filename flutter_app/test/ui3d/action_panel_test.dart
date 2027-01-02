// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/render/claim_preview.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show PlacementGhost;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_city_frontend/ui3d/army/army_overview.dart';
import 'package:game_core/game_core.dart';

void main() {
  GameState stateWith(List<Unit> units, {List<Building> buildings = const [], TileMap? map}) => GameState(
        map: map ?? TileMap(),
        units: units,
        buildings: buildings,
        resources: ResourcesCollection.initial(),
        cameraPosition: const Position(x: 0, y: 0),
        turn: 3,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
      );
  final calls = <String>[];
  ActionPanel3D panel(GameState s, Selection sel, {ValueNotifier<PlacementGhost?>? preview, GameState? known}) => ActionPanel3D(
        gameState: s,
        known: known,
        selection: ResolvedSelection(sel, s),
        details: const Text('CLASSIC'),
        onFoundCity: () => calls.add('city'),
        onHarvest: () => calls.add('harvest'),
        onBuild: (t) => calls.add('build ${t.name}'),
        onTrain: (t) => calls.add('train ${t.name}'),
        onUpgrade: () => calls.add('upgrade'),
        onUpgradeUnit: (id) => calls.add('upgradeUnit $id'),
        onRepairWall: () => calls.add('repair'),
        onLayMine: () => calls.add('mine'),
        onClose: () => calls.add('close'),
        onGuide: (type) => calls.add('guide:${type.name}'),
        preview: preview,
      );
  setUp(calls.clear);

  // A plain grass map around the origin.
  TileMap grass() {
    var m = TileMap();
    for (var x = 0; x < 4; x++) {
      for (var y = 0; y < 4; y++) {
        m = m.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass));
      }
    }
    return m;
  }

  testWidgets('transport selection shows runway status and helicopter landing rules', (tester) async {
    const pos = Position(x: 1, y: 1);
    final field = Building.create(BuildingType.airfield, pos, ownerID: 'player');
    for (final (type, atBase, text) in [
      (UnitType.transportPlane, false, 'Needs an airfield to load'),
      (UnitType.transportPlane, true, 'Runway ready'),
      (UnitType.transportHelicopter, false, 'without a runway'),
    ]) {
      final unit = UnitFactory.createUnit(type, pos, ownerID: 'player');
      final state = stateWith([unit], map: grass(), buildings: [if (atBase) field]);
      await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: panel(state, Selection(unitId: unit.id))))));
      if (text != 'Needs an airfield to load') {
        // (why it cannot fly is said at once; the rest is under "Info")
        await tester.tap(find.byKey(const ValueKey('info')));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining(text), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('aircraft without combat values say where they start from, a unit on board how it steps off', (tester) async {
    const pos = Position(x: 1, y: 1);
    final field = Building.create(BuildingType.airfield, pos, ownerID: 'player');
    Unit own(UnitType type) => UnitFactory.createUnit(type, pos, ownerID: 'player');
    Future<void> show(Unit unit, {Unit? carrier, bool atBase = false}) async {
      final state = stateWith([unit, ?carrier], map: grass(), buildings: [if (atBase) field])
          .copyWith(cargo: {if (carrier != null) carrier.id: [unit.id]});
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: panel(state, Selection(unitId: unit.id))))));
      await tester.tap(find.byKey(const ValueKey('info')));
      await tester.pumpAndSettle();
    }

    await show(own(UnitType.scoutPlane), atBase: true);
    expect(find.textContaining('Base: Airfield'), findsOneWidget);
    await show(own(UnitType.scoutPlane));
    expect(find.textContaining('No base'), findsOneWidget);

    final aboard = find.byKey(const ValueKey('aboard'));
    Finder says(String text) => find.descendant(of: find.byKey(const ValueKey('infoPanel')), matching: find.text(text));
    final soldier = own(UnitType.soldierTroop);
    await show(soldier);
    expect(aboard, findsNothing);
    const stepOff = 'On board. Tap the land beside it to step off.';
    await show(soldier, carrier: own(UnitType.galley));
    expect(says(stepOff), findsOneWidget);
    await show(soldier, carrier: own(UnitType.transportHelicopter));
    expect(says(stepOff), findsOneWidget);
    await show(soldier, carrier: own(UnitType.transportPlane), atBase: true);
    expect(says(stepOff), findsOneWidget);
    await show(soldier, carrier: own(UnitType.transportPlane));
    expect(says('On board. You can only step off at your airfield.'), findsOneWidget);
    await show(own(UnitType.paratrooper), carrier: own(UnitType.transportPlane));
    expect(aboard, findsNothing);
  });

  testWidgets("where someone else's aircraft starts from and what is on board stays unsaid", (tester) async {
    Unit theirs(UnitType type) => UnitFactory.createUnit(type, const Position(x: 1, y: 1), ownerID: 'ai_player');
    final plane = theirs(UnitType.scoutPlane), soldier = theirs(UnitType.soldierTroop), galley = theirs(UnitType.galley);
    final state = stateWith([plane, soldier, galley], map: grass()).copyWith(cargo: {galley.id: [soldier.id]});
    for (final unit in [plane, soldier]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: panel(state, Selection(unitId: unit.id))))));
      expect(find.byKey(const ValueKey('infoPanel')), findsOneWidget);
      expect(find.byKey(const ValueKey('aboard')), findsNothing);
      expect(find.textContaining('No base'), findsNothing);
    }
  });

  testWidgets('space centre and SAM selections show their roles', (tester) async {
    const pos = Position(x: 1, y: 1);
    final centre = Building.create(BuildingType.spaceCentre, pos, ownerID: 'player');
    final sam = UnitFactory.createUnit(UnitType.samLauncher, pos, ownerID: 'player');
    final state = stateWith([sam], map: grass(), buildings: [centre]);
    for (final (selection, label) in [
      (Selection(buildingId: centre.id), 'every 20 rounds'),
      (Selection(unitId: sam.id), 'SAM Launcher'),
    ]) {
      await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()), home: Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: panel(state, selection)))));
      if (find.textContaining(label).evaluate().isEmpty) {
        await tester.tap(find.byKey(const ValueKey('info')));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining(label), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the upgrade tile shows the successor and dispatches the selected unit', (tester) async {
    const pos = Position(x: 1, y: 1);
    final rider = UnitFactory.createUnit(UnitType.rider, pos, ownerID: 'player');
    final base = Barracks(id: 'base', position: pos, ownerID: 'player');
    final s = stateWith([rider], map: grass(), buildings: [base]).copyWith(
      research: {'player': const PlayerResearch(completed: {'horseback_riding', 'cavalry_tactics'})},
    );
    await tester.pumpWidget(MaterialApp(theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: panel(s, Selection(unitId: rider.id))))));
    final tile = find.byKey(const ValueKey('action:upgradeUnit'));
    expect(find.descendant(of: tile, matching: find.textContaining('Dragoon')), findsOneWidget);
    await tester.tap(tile);
    expect(calls, ['upgradeUnit ${rider.id}']);
  });

  test('training menus keep only the latest generation at all three base types', () {
    const pos = Position(x: 1, y: 1);
    for (final (kind, old, latest) in [
      (BuildingType.barracks, UnitType.rider, UnitType.lightTank),
      (BuildingType.harbour, UnitType.warship, UnitType.galleon),
      (BuildingType.airfield, UnitType.fighter, UnitType.stealthFighter),
    ]) {
      final b = Building.create(kind, pos, ownerID: 'player');
      final s = stateWith([], map: grass(), buildings: [b]).copyWith(research: {
        'player': PlayerResearch(completed: {for (final t in TechTree.standard.technologies) if (t.tradable) t.id}),
      });
      final actions = ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(buildingId: b.id), s), panel(s, Selection.none));
      expect(actions.map((a) => a.id), isNot(contains('train:${old.name}')));
      expect(actions.map((a) => a.id), contains('train:${latest.name}'));
    }
  });

  test('what can be trained comes first, what needs research after it, both in the old order', () {
    const pos = Position(x: 1, y: 1);
    final port = Harbour(id: 'port', position: pos, ownerID: 'player');
    final s = stateWith([], map: grass(), buildings: [port]).copyWith(research: {
      'player': const PlayerResearch(completed: {'seafaring', 'shipbuilding', 'fishing', 'minesweeping'}),
    });
    final shown = [
      for (final a in ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(buildingId: port.id), s), panel(s, Selection.none)))
        if (a.id.startsWith('train:')) UnitType.values.byName(a.id.substring('train:'.length)),
    ];
    bool locked(UnitType t) => !ResearchRules.canTrain(s, 'player', t);
    final original = port.trainableUnits.where(shown.contains).toList();
    // (the harbour's own list mixes the two, or this would prove nothing)
    expect(original.indexWhere(locked), lessThan(original.lastIndexWhere((t) => !locked(t))));
    expect(shown, [...original.where((t) => !locked(t)), ...original.where(locked)]);
  });

  test('the upgrade of an archer says what it loses, and a city offers only its newest infantry', () {
    const pos = Position(x: 1, y: 1);
    final archer = UnitFactory.createUnit(UnitType.archer, pos, ownerID: 'player');
    final city = CityCenter.create(pos, ownerID: 'player');
    GameState at(Set<String> techs) => stateWith([archer], map: grass(), buildings: [Barracks(id: 'base', position: pos, ownerID: 'player'), city])
        .copyWith(research: {'player': PlayerResearch(completed: techs)});
    List<PanelAction> actions(GameState s, Selection of) =>
        ActionPanel3D.actionsFor(s, ResolvedSelection(of, s), panel(s, Selection.none));
    final s = at({'gunpowder', 'mercenaries'});
    final help = actions(s, Selection(unitId: archer.id)).singleWhere((a) => a.id == 'upgradeUnit').help;
    expect(help, contains('walks 4 → 2'));
    // The musketeer shoots as far as the archer and is better in all else: nothing to warn of.
    for (final worse in ['Range', 'Attack', 'Defence', 'HP']) {
      expect(help, isNot(contains(worse)));
    }
    // The machine-gun team is no worse than the musketeer; the carrier after it fights hand to hand.
    String upgradeOf(UnitType type, int eras) {
      final unit = UnitFactory.createUnit(type, pos, ownerID: 'player');
      final later = at({for (final t in TechTree.standard.technologies) if (t.era <= eras) t.id}).copyWith(units: [unit]);
      return actions(later, Selection(unitId: unit.id)).singleWhere((a) => a.id == 'upgradeUnit').help!;
    }

    expect(upgradeOf(UnitType.musketeer, 4), isNot(contains('Range')));
    expect(upgradeOf(UnitType.musketeer, 4), isNot(contains('Attack')));
    expect(upgradeOf(UnitType.machineGunTeam, 5), contains('Range 4 → 1 · Attack 18 → 15'));
    List<String> hired(GameState s) => [
          for (final a in actions(s, Selection(buildingId: city.id)))
            if (CityCenter.hired.any((t) => a.id == 'train:${t.name}')) a.id,
        ];
    expect(hired(at({})), ['train:mercenary']);
    expect(hired(at({'mercenaries'})), ['train:mercenary']);
    expect(hired(s), ['train:musketeer']);
  });

  test('a rider upgrade shows exact price, movement and the reason it is blocked', () {
    const pos = Position(x: 1, y: 1);
    final rider = UnitFactory.createUnit(UnitType.rider, pos, ownerID: 'player');
    final base = Barracks(id: 'base', position: pos, ownerID: 'player');
    final s = stateWith([rider], map: grass(), buildings: [base]);
    List<PanelAction> upgrades(GameState state) => ActionPanel3D.actionsFor(state,
        ResolvedSelection(Selection(unitId: rider.id), state), panel(state, Selection.none))
        .where((a) => a.id == 'upgradeUnit').toList();
    expect(upgrades(s), isEmpty);
    final learned = s.copyWith(research: {'player': const PlayerResearch(completed: {'horseback_riding', 'cavalry_tactics'})});
    final reminder = ArmyOverview.of(learned);
    expect(reminder.needs.singleWhere((n) => n.kind == ArmyNeedKind.upgradeable).unitIds, [rider.id]);
    final tile = upgrades(learned).single;
    expect(tile.cost, {ResourceType.food: 25, ResourceType.iron: 18});
    expect(tile.help, contains('4 → 3'));
    expect(tile.enabled, isTrue);
    tile.onPressed();
    expect(calls, ['upgradeUnit ${rider.id}']);
    expect(upgrades(learned.copyWith(buildings: [])).single.blocked, contains('barracks'));
    expect(upgrades(learned.copyWith(units: [rider.copyWith(actionsLeft: 1)])).single.blocked, 'Needs all its actions');
    expect(upgrades(learned.copyWith(units: [rider.copyWith(actionsLeft: 0)])).single.blocked, 'No actions left');
    expect(upgrades(learned.updatePlayerResources('player', ResourcesCollection.empty())).single.blocked, 'Not enough resources');
    final ship = UnitFactory.createUnit(UnitType.galley, pos, ownerID: 'player');
    final cargo = learned.copyWith(units: [ship, rider], cargo: {ship.id: [rider.id]});
    expect(upgrades(cargo).single.blocked, 'On board');
    final port = Harbour(id: 'port', position: pos, ownerID: 'player');
    final atSea = cargo.copyWith(buildings: [port], research: {
      'player': PlayerResearch(completed: {for (final t in TechTree.standard.technologies) if (t.era <= 5) t.id}),
    });
    final actions = ActionPanel3D.actionsFor(atSea,
        ResolvedSelection(Selection(unitId: ship.id), atSea), panel(atSea, Selection.none));
    expect(actions.singleWhere((a) => a.id == 'upgradeUnit').blocked, 'Unload first');
    final training = ActionPanel3D.actionsFor(learned,
        ResolvedSelection(Selection(buildingId: base.id), learned), panel(learned, Selection.none));
    expect(training.any((a) => a.id == 'train:rider'), isFalse);
    expect(training.any((a) => a.id == 'train:dragoon'), isTrue);
  });

  test('a settler can found a city; the actions follow the rules', () {
    final settler = UnitFactory.createUnit(UnitType.settler, const Position(x: 1, y: 1), ownerID: 'player');
    final s = stateWith([settler], map: grass());
    final actions =
        ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(unitId: settler.id), s), panel(s, Selection.none));
    final city = actions.firstWhere((a) => a.id == 'city');
    expect(city.enabled, BuildRules.foundCity(s, 'player', settler.id).ok);
  });

  testWidgets('holding a build button shows the building on the map', (tester) async {
    final settler = UnitFactory.createUnit(UnitType.settler, const Position(x: 1, y: 1), ownerID: 'player');
    final s = stateWith([settler], map: grass());
    final preview = ValueNotifier<PlacementGhost?>(null);
    addTearDown(preview.dispose);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
          body: Align(
              alignment: Alignment.bottomCenter, child: panel(s, Selection(unitId: settler.id), preview: preview))),
    ));
    final city = find.byKey(const ValueKey('action:city'));
    final gesture = await tester.startGesture(tester.getCenter(city));
    // In a scrolling row a press counts once it is not the start of a swipe.
    await tester.pump(const Duration(milliseconds: 200));
    expect(
        preview.value,
        PlacementGhost(BuildingType.cityCenter, settler.position,
            ok: BuildRules.foundCity(s, 'player', settler.id).ok, basis: s));
    await gesture.up();
    await tester.pump();
    expect(preview.value, isNull, reason: 'gone once the finger is lifted');
    expect(calls, contains('city'));
  });

  testWidgets('holding the tower button says what land it would take, and the line goes with the finger', (tester) async {
    // An architect next to a fortress of the player: a tower goes up where it touches own land.
    final worker = UnitFactory.createUnit(UnitType.architect, const Position(x: 1, y: 1), ownerID: 'player');
    final s = stateWith([worker],
        map: grass(), buildings: [Building.create(BuildingType.fortress, const Position(x: 0, y: 1), ownerID: 'player')]);
    final preview = ValueNotifier<PlacementGhost?>(null);
    addTearDown(preview.dispose);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
          body: Align(alignment: Alignment.bottomCenter, child: panel(s, Selection(unitId: worker.id), preview: preview))),
    ));
    expect(find.byKey(const ValueKey('claimLine')), findsNothing);
    final tower = find.byKey(const ValueKey('action:build:defensiveTower'));
    await tester.ensureVisible(tower);
    final gesture = await tester.startGesture(tester.getCenter(tower));
    await tester.pump(const Duration(milliseconds: 200));
    final claim = preview.value?.claim;
    expect(claim, isNotNull, reason: 'a tower claims land');
    expect(find.byKey(const ValueKey('claimLine')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('claimLine'))).data, claim!.line);
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('claimLine')), findsNothing);
  });

  testWidgets('the tower preview tells only of land the player knows: a rival that hides in the fog is not counted', (tester) async {
    final worker = UnitFactory.createUnit(UnitType.architect, const Position(x: 1, y: 1), ownerID: 'player');
    final fortress = Building.create(BuildingType.fortress, const Position(x: 0, y: 1), ownerID: 'player');
    final rival = Building.create(BuildingType.cityCenter, const Position(x: 7, y: 1), ownerID: 'ai_player');
    final real = stateWith([worker], map: grass(), buildings: [fortress, rival]);
    final known = stateWith([worker], map: grass(), buildings: [fortress]);
    final preview = ValueNotifier<PlacementGhost?>(null);
    addTearDown(preview.dispose);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
          body: Align(
              alignment: Alignment.bottomCenter,
              child: panel(real, Selection(unitId: worker.id), preview: preview, known: known))),
    ));
    final tower = find.byKey(const ValueKey('action:build:defensiveTower'));
    await tester.ensureVisible(tower);
    final gesture = await tester.startGesture(tester.getCenter(tower));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ClaimPreview.of(real, BuildingType.defensiveTower, const Position(x: 1, y: 1), 'player')!.kept, isNotEmpty,
        reason: 'the rival does take part of the reach in the real game');
    expect(preview.value!.claim!.kept, isEmpty, reason: 'but the player does not know it');
    await gesture.up();
    await tester.pump();
  });

  testWidgets('a held build button leaves nothing behind when the panel goes', (tester) async {
    final settler = UnitFactory.createUnit(UnitType.settler, const Position(x: 1, y: 1), ownerID: 'player');
    final s = stateWith([settler], map: grass());
    final preview = ValueNotifier<PlacementGhost?>(null);
    addTearDown(preview.dispose);
    Widget app(Widget child) => MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)));
    await tester.pumpWidget(app(panel(s, Selection(unitId: settler.id), preview: preview)));
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('action:city'))));
    await tester.pump(const Duration(milliseconds: 200));
    expect(preview.value, isNotNull);
    // The selection changes under the finger: the panel is gone.
    await tester.pumpWidget(app(const SizedBox()));
    expect(preview.value, isNull);
    await gesture.up();
  });

  test('a farmer on food can harvest and the gain is shown', () {
    final farmer = UnitFactory.createUnit(UnitType.farmer, const Position(x: 1, y: 1), ownerID: 'player');
    final map = grass().withTile(const Tile(
        position: Position(x: 1, y: 1), type: TileType.grass, resourceType: ResourceType.food, resourceAmount: 20));
    final s = stateWith([farmer], map: map);
    final actions =
        ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(unitId: farmer.id), s), panel(s, Selection.none));
    final harvest = actions.firstWhere((a) => a.id == 'harvest');
    expect(harvest.enabled, isTrue);
    expect(harvest.label, startsWith('Harvest +'));
    expect(actions.any((a) => a.id == 'build:farm'), isTrue);

    // Out of actions: still listed, but blocked with the reason.
    final tired = stateWith([farmer.copyWith(actionsLeft: 0)], map: map);
    final later = ActionPanel3D.actionsFor(
        tired, ResolvedSelection(Selection(unitId: farmer.id), tired), panel(tired, Selection.none));
    expect(later.map((a) => a.id).toSet(), actions.map((a) => a.id).toSet());
    expect(later.every((a) => a.blocked == 'No actions left'), isTrue);
  });

  test('a city trains units; an enemy shows no buttons', () {
    final city = Building.create(BuildingType.cityCenter, const Position(x: 1, y: 1), ownerID: 'player');
    final s = stateWith(const [], buildings: [city], map: grass());
    final actions =
        ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(buildingId: city.id), s), panel(s, Selection.none));
    expect(actions.where((a) => a.id.startsWith('train:')), isNotEmpty);
    final theirs = Building.create(BuildingType.cityCenter, const Position(x: 2, y: 2), ownerID: 'ai_player');
    final s2 = stateWith(const [], buildings: [theirs], map: grass());
    expect(
        ActionPanel3D.actionsFor(
            s2, ResolvedSelection(Selection(buildingId: theirs.id), s2), panel(s2, Selection.none)),
        isEmpty);
  });

  testWidgets('large buttons call the game, the question mark opens the page of the unit', (tester) async {
    final farmer = UnitFactory.createUnit(UnitType.farmer, const Position(x: 1, y: 1), ownerID: 'player');
    final map = grass().withTile(const Tile(
        position: Position(x: 1, y: 1), type: TileType.grass, resourceType: ResourceType.food, resourceAmount: 20));
    final s = stateWith([farmer], map: map);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: panel(s, Selection(unitId: farmer.id)))),
    ));
    expect(tester.takeException(), isNull);
    final harvest = find.byKey(const ValueKey('action:harvest'));
    expect(tester.getSize(harvest).width, greaterThanOrEqualTo(HudStyle.touch));
    expect(tester.getSize(harvest).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(harvest);
    expect(calls, ['harvest']);
    expect(find.text('CLASSIC'), findsNothing);
    // It stands under "Info", so the bar keeps its room, and in place of the classic panel.
    final guide = find.byKey(const ValueKey('unitGuide'));
    expect(guide, findsNothing);
    await tester.tap(find.byKey(const ValueKey('info')));
    await tester.pump();
    expect(find.byKey(const ValueKey('details')), findsNothing);
    expect(find.byTooltip('Farmer in How to play'), findsOneWidget);
    expect(tester.getSize(guide).shortestSide, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(guide);
    expect(calls.last, 'guide:farmer');
    await tester.tap(find.byTooltip(RegExp(r'^Close')));
    expect(calls.last, 'close');
  });

  testWidgets('the question mark takes no height from the name', (tester) async {
    final soldier = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 1, y: 1), ownerID: 'player');
    final s = stateWith([soldier], map: grass());
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: panel(s, Selection(unitId: soldier.id)))),
    ));
    await tester.tap(find.byKey(const ValueKey('info')));
    await tester.pump();
    final info = find.byKey(const ValueKey('infoPanel'));
    final name = find.descendant(of: info, matching: find.text('Soldier Troop'));
    expect(tester.getTopLeft(name).dy, tester.getTopLeft(info).dy);
  });

  testWidgets('a building has details, which open the classic panel, and no question mark', (tester) async {
    final market = Building.create(BuildingType.market, const Position(x: 1, y: 1), ownerID: 'player');
    final s = stateWith(const [], buildings: [market], map: grass());
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: panel(s, Selection(buildingId: market.id)))),
    ));
    await tester.tap(find.byKey(const ValueKey('info')));
    await tester.pump();
    expect(find.byKey(const ValueKey('unitGuide')), findsNothing);
    expect(find.text('CLASSIC'), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('details')));
    await tester.tap(find.byKey(const ValueKey('details')));
    await tester.pump();
    expect(find.text('CLASSIC'), findsOneWidget);
  });

  testWidgets("someone else's unit has no question mark", (tester) async {
    final theirs = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 1, y: 1), ownerID: 'ai_player');
    final s = stateWith([theirs], map: grass());
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: panel(s, Selection(unitId: theirs.id)))),
    ));
    expect(find.byKey(const ValueKey('infoPanel')), findsOneWidget);
    expect(find.byKey(const ValueKey('unitGuide')), findsNothing);
  });

  test('the units that can harvest a tile are asked, not guessed', () {
    const wood = Tile(
        position: Position(x: 1, y: 1), type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: 30);
    const food =
        Tile(position: Position(x: 1, y: 1), type: TileType.grass, resourceType: ResourceType.food, resourceAmount: 10);
    expect(ActionPanel3D.harvesters(wood), contains(UnitType.lumberjack));
    expect(ActionPanel3D.harvesters(food), contains(UnitType.farmer));
    expect(ActionPanel3D.harvesters(wood), isNot(contains(UnitType.farmer)));
    expect(ActionPanel3D.harvesters(const Tile(position: Position(x: 0, y: 0), type: TileType.grass)), isEmpty);
  });

  testWidgets('a tile gets its own card with what is left and who can harvest it', (tester) async {
    final map = grass().withTile(const Tile(
        position: Position(x: 2, y: 2), type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: 20));
    final s = stateWith(const [], map: map);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
          body: Align(alignment: Alignment.bottomCenter, child: panel(s, const Selection(tile: Position(x: 2, y: 2))))),
    ));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('tileCard')), findsOneWidget);
    expect(find.text('Forest · wood'), findsOneWidget);
    expect(find.text('20 left'), findsOneWidget);
    expect(find.textContaining('Lumberjack'), findsOneWidget);
    expect(find.text('CLASSIC'), findsNothing);
    await tester.tap(find.byTooltip(RegExp(r'^Close')));
    expect(calls.last, 'close');
  });

  testWidgets('a forest without wood says so', (tester) async {
    final map = grass().withTile(const Tile(position: Position(x: 2, y: 2), type: TileType.forest));
    final s = stateWith(const [], map: map);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(body: panel(s, const Selection(tile: Position(x: 2, y: 2)))),
    ));
    expect(find.text('Forest without wood'), findsOneWidget);
    expect(find.textContaining('No wood to harvest'), findsOneWidget);
  });

  testWidgets('a used up quarry or field still says what can be built there', (tester) async {
    for (final (type, text) in [(ResourceType.stone, 'build a mine'), (ResourceType.food, 'build a farm')]) {
      final map = grass().withTile(
          Tile(position: const Position(x: 2, y: 2), type: TileType.grass, resourceType: type, resourceAmount: 0));
      final s = stateWith(const [], map: map);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(body: panel(s, const Selection(tile: Position(x: 2, y: 2)))),
      ));
      expect(find.textContaining(text), findsOneWidget);
    }
  });
}
