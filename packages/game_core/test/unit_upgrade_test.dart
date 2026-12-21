import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/units/capabilities/combat_capability.dart';
import 'package:game_core/src/models/units/military/spec_unit.dart';
import 'package:test/test.dart';

GameState world({
  required Unit unit,
  List<Building> buildings = const [],
  Set<String> researched = const {},
  Map<String, List<String>> cargo = const {},
}) {
  final base = Barracks(id: 'base', position: unit.position, ownerID: 'p');
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      'p': Player.human(id: 'p', name: 'P', resources: ResourcesCollection.initial()),
    }),
    units: [unit],
    buildings: [base, ...buildings],
    research: {'p': PlayerResearch(completed: researched)},
    cargo: cargo,
  );
}

SpecUnit soldier(UnitType type, {int health = 0, int actions = -1}) {
  final spec = UnitSpecs.of(type);
  return SpecUnit(
    id: 'u', type: type, position: const Position(x: 0, y: 0), ownerID: 'p',
    maxActions: spec.actions, actionsLeft: actions < 0 ? spec.actions : actions,
    combatCapability: CombatCapability(
      attackValue: spec.attack, defenseValue: spec.defense, attackRange: spec.range,
      maxHealth: spec.health, currentHealth: health == 0 ? spec.health : health,
      xp: 17, guardRound: 4, exposedRound: 8,
    ),
  );
}

Set<String> allTech() => TechTree.standard.technologies.map((t) => t.id).toSet();

void main() {
  test('a wounded rider keeps its share without drawing ids and replays exactly', () {
    GameRng.seed(72);
    final old = soldier(UnitType.rider, health: 25);
    final s = world(unit: old, researched: {'cavalry_tactics'}).copyWith(currentPlayerId: 'p');
    final recorder = GameRecorder.start(s);
    final ids = GameRng.idCalls;
    final result = executeCommand(s, UpgradeUnit('p', old.id));
    recorder.endRound(result.state);
    recorder.stop();
    expect(result.ok, isTrue, reason: result.error?.name);
    expect(GameRng.idCalls, ids);
    expect(result.state.units.single.currentHealth, 45);
    expect(GameRecorder.checksum(result.state), GameRecorder.checksumOfText(result.state));
    final replay = GameRecorder.replay(recorder.toText());
    expect(replay.rejected, 0);
    expect(replay.checked, 1);
    expect(replay.mismatches, 0);
  });

  test('price is half the positive list-price difference, rounded up', () {
    expect(UnitUpgradeRules.price(UnitType.rider, UnitType.dragoon), {
      ResourceType.food: 25, ResourceType.iron: 18,
    });
    expect(UnitUpgradeRules.price(UnitType.warship, UnitType.galleon), {
      ResourceType.food: 40, ResourceType.wood: 35, ResourceType.iron: 20,
    });
    expect(UnitUpgradeRules.price(UnitType.legionary, UnitType.musketeer), {
      ResourceType.food: 29,
    });
  });

  test('upgrade replaces in place and keeps id, position, cargo references, xp and health share', () {
    final old = soldier(UnitType.rider, health: 25);
    final state = world(unit: old, researched: allTech());
    final result = UnitUpgradeRules.upgrade(state, 'p', old.id);
    expect(result.ok, isTrue);
    final upgraded = result.state.units.single;
    expect(upgraded.type, UnitType.dragoon);
    expect(upgraded.id, old.id);
    expect(upgraded.position, old.position);
    expect(upgraded.actionsLeft, 0);
    expect(upgraded.maxActions, UnitSpecs.of(UnitType.dragoon).actions);
    expect(upgraded.currentHealth, 54); // all-tech research gives the successor its health bonus
    expect(upgraded.xp, 17);
    expect(upgraded.combatCapability!.guardRound, 4);
    expect(upgraded.combatCapability!.exposedRound, 8);
    expect(result.state.getPlayerResources('p').getAmount(ResourceType.food), 175);
    expect(result.state.getPlayerResources('p').getAmount(ResourceType.iron), 82);
  });

  test('refusals are ordered and the command round trip is exact', () {
    final old = soldier(UnitType.rider);
    final state = world(unit: old);
    expect(UnitUpgradeRules.check(state, 'p', 'missing'), ActionError.unitNotFound);
    expect(UnitUpgradeRules.check(state, 'other', old.id), ActionError.notOwner);
    expect(UnitUpgradeRules.check(state, 'p', old.id), ActionError.notResearched);
    final command = UpgradeUnit('p', old.id);
    expect(CommandCodec.fromJson(CommandCodec.toJson(command)), isA<UpgradeUnit>());
  });

  test('base, cargo and spent-action guards are enforced', () {
    final old = soldier(UnitType.galley);
    final researched = allTech();
    final far = world(unit: old, researched: researched, buildings: [
      Harbour(id: 'harbour', position: const Position(x: 3, y: 0), ownerID: 'p'),
    ]);
    expect(UnitUpgradeRules.check(far, 'p', old.id), ActionError.noUpgradeBase);
    final loaded = world(unit: old, researched: researched, buildings: [
      Harbour(id: 'port', position: const Position(x: 2, y: 0), ownerID: 'p'),
    ], cargo: {old.id: ['passenger']});
    expect(UnitUpgradeRules.check(loaded, 'p', old.id), ActionError.cargoAboard);
    final embarked = world(unit: old, researched: researched, cargo: {'boat': [old.id]});
    expect(UnitUpgradeRules.check(embarked, 'p', old.id), ActionError.embarked);
    final spent = world(unit: soldier(UnitType.rider, actions: 0), researched: researched);
    expect(UnitUpgradeRules.check(spent, 'p', 'missing'), ActionError.unitNotFound);
    expect(UnitUpgradeRules.check(spent, 'p', 'u'), ActionError.actionsSpent);
  });

  test('replacedIn hides only a direct successor that this trainer and owner can train', () {
    final state = world(unit: soldier(UnitType.rider), researched: {'cavalry_tactics'});
    final barracks = state.buildings.first as Barracks;
    expect(UnitUpgradeRules.replacedIn(state, 'p', barracks, UnitType.rider), isTrue);
    expect(UnitUpgradeRules.replacedIn(state, 'p', barracks, UnitType.musketeer), isFalse);
  });
}
