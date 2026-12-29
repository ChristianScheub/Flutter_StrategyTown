import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';

/// N-02b. Reuse the fixed four-player position without playing another game.
/// Place a supported wing on each side so every scan has airborne targets.
void main() {
  CentralAi.install();
  const dir = 'tool/bench/saves';
  final bytes = File('$dir/mid_r125.json.gz').readAsBytesSync();
  final start = GameState.fromJson(jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>);
  GameRng.seed(505);
  final units = [...start.units];
  final buildings = [...start.buildings];
  final research = {...start.research};
  for (final owner in ['ai_player_1', 'ai_player_2']) {
    final city = buildings.firstWhere((b) => b.ownerID == owner && b.type == BuildingType.cityCenter);
    final at = [
      for (var dx = -3; dx <= 3; dx++)
        for (var dy = -3; dy <= 3; dy++)
          Position(x: city.position.x + dx, y: city.position.y + dy),
    ].firstWhere((p) => start.map.getTile(p).isWalkable &&
        !buildings.any((b) => b.position == p) && !units.any((u) => u.position == p));
    buildings.add(Building.create(BuildingType.airfield, at, ownerID: owner));
    for (final type in [UnitType.awacs, UnitType.stealthFighter, UnitType.stealthBomber]) {
      units.add(UnitFactory.createUnit(type, at, ownerID: owner));
    }
    final before = start.researchOf(owner);
    research[owner] = before.copyWith(completed: {
      ...before.completed, 'flight', 'fighters', 'radar', 'computers', 'stealth_technology', 'aesa_radar',
    });
  }
  final state = start.copyWith(units: units, buildings: buildings, research: research);
  File('$dir/stealth_air_r125.json.gz').writeAsBytesSync(gzip.encode(utf8.encode(jsonEncode(state.toJson()))));
}
