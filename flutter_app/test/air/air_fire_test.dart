import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/ui3d/hud/fire_stats.dart';
import 'package:flutter_city_frontend/ui3d/render/air_bases_view.dart';
import 'package:flutter_city_frontend/ui3d/render/defense_view.dart';

const _here = Position(x: 2, y: 2);

GameState _state(Building b) => GameState(
    map: TileMap(),
    buildings: [b],
    units: const [],
    resources: ResourcesCollection.initial(),
    cameraPosition: const Position(x: 0, y: 0),
    turn: 1,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player');

void main() {
  test('the shown fire of a flak tower is that of the rule at its level', () {
    for (final level in [1, 8, 15]) {
      final tower = FlakTower(id: 'f', position: _here, level: level, ownerID: 'player');
      final shown = TowerFire.of(_state(tower), tower)!;
      final rule = AirDefence.ofBuilding(_state(tower), tower)!;
      expect((shown.range, shown.shots, shown.damage, shown.airOnly), (rule.range, rule.shots, rule.attack, true),
          reason: 'level $level');
    }
  });

  test('an airfield shows its own flak from the level that has it, and not before', () {
    Building field(int level) => Building.create(BuildingType.airfield, _here, ownerID: 'player').copyWith(level: level);
    final low = field(AirDefence.airfieldFlakLevel - 1);
    expect(TowerFire.of(_state(low), low), isNull);
    final high = field(AirDefence.airfieldFlakLevel);
    final rule = AirDefence.ofBuilding(_state(high), high)!;
    final reach = DefenseView.reachOf(_state(high), high)!;
    expect((reach.range, reach.kind), (rule.range, ReachKind.air));
    expect(TowerFire.of(_state(high), high)!.damage, rule.attack);
  });

  test('a patrolling AWACS is a radar around its centre and has a patrol area, a parked one neither', () {
    const centre = Position(x: 9, y: 9);
    final plane = UnitFactory.createUnit(UnitType.awacs, _here, ownerID: 'player', currentTurn: 1);
    final parked = _state(FlakTower(id: 'f', position: _here, ownerID: 'player')).copyWith(units: [plane]);
    expect(DefenseView.reachesOfUnit(parked, plane), isEmpty);
    expect(AirBaseView.patrolAreas(parked, 'player'), isEmpty);
    final flying = parked.copyWith(patrols: [Patrol(unitId: plane.id, ownerId: 'player', centre: centre)]);
    final radar = DefenseView.reachesOfUnit(flying, plane).single;
    expect((radar.kind, radar.at), (ReachKind.radar, centre));
    expect(AirBaseView.patrolAreas(flying, 'player'), [(centre, true, AirBaseView.patrolReach(flying, plane))]);
  });

  test('a patrol area ends where the patrol no longer finds what it looks for', () {
    const centre = Position(x: 30, y: 30);
    for (final type in [UnitType.awacs, UnitType.patrolBomber, UnitType.aswHelicopter]) {
      final plane = UnitFactory.createUnit(type, _here, ownerID: 'player', currentTurn: 1);
      final state = _state(FlakTower(id: 'f', position: _here, ownerID: 'player')).copyWith(
          units: [plane], patrols: [Patrol(unitId: plane.id, ownerId: 'player', centre: centre)]);
      final sought = type == UnitType.awacs ? UnitType.stealthBomber : UnitType.submarine;
      final reach = AirBaseView.patrolReach(state, plane);
      bool found(int distance) => StealthRules.detectedAt(
          state, {'player'}, Position(x: centre.x + distance, y: centre.y), UnitSpecs.of(sought).stealth!);
      expect((found(reach), found(reach + 1)), (true, false), reason: '$type at $reach');
    }
  });
}
