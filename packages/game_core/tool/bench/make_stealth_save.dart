import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';

/// Makes `tool/bench/saves/stealth_r125.json.gz`, the save of the scenarios `save-stealth` and `calls-stealth` (arsenal concept N-02b):
/// the round-125 save of the benchmark (`mid_r125`, which holds no ship of any kind: the computer players of that game never built a
/// harbour) with **submarines and destroyers on both sides**, so that the concealed set has work to do on every command.
///
///   dart run tool/bench/make_stealth_save.dart            (from packages/game_core; writes the file next to the others)
///
/// The save is an input, not a result (`tool/bench/saves/README.md`): the recipe is deterministic, and a changed recipe is a new save with a
/// new name. For each of the two players with the most water near their cities (`ai_player_1`, `ai_player_2`: 150 and 99 water tiles within 12
/// tiles of their first three cities) it places [subs] submarines and [destroyers] destroyers on the water tiles nearest to its cities (ties
/// by x, then y), one unit to a tile, and gives it `submarines` and `sonar` (a detection bonus of 2 for its destroyers). The two players are
/// then at war with each other (a bump and a tower shot can happen) and the others stay as they were.
const subs = 4, destroyers = 2;

void main() {
  CentralAi.install();
  final src = File('tool/bench/saves/mid_r125.json.gz');
  if (!src.existsSync()) {
    stderr.writeln('run from packages/game_core (tool/bench/saves/mid_r125.json.gz not found)');
    exit(64);
  }
  var state = GameState.fromJson(jsonDecode(utf8.decode(gzip.decode(src.readAsBytesSync()))) as Map<String, dynamic>);
  // The ids of the new units come from the generator of the save's own game, seeded for this recipe.
  GameRng.seed(125);
  final taken = {for (final u in state.units) (u.position.x, u.position.y)};
  final added = <Unit>[];
  for (final owner in const ['ai_player_1', 'ai_player_2']) {
    final cities = state.buildings.where((b) => b.ownerID == owner && b.type == BuildingType.cityCenter).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final water = <(int, int, int)>[];
    for (final c in cities.take(3)) {
      for (var dx = -12; dx <= 12; dx++) {
        for (var dy = -12; dy <= 12; dy++) {
          final p = Position(x: c.position.x + dx, y: c.position.y + dy);
          if (state.map.getTile(p).type != TileType.water || taken.contains((p.x, p.y))) continue;
          water.add((dx.abs() + dy.abs(), p.x, p.y));
        }
      }
    }
    water.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
    // One tile each, the nearest first, skipping duplicates found from two cities.
    final unique = <(int, int)>{};
    final tiles = [
      for (final w in water)
        if (unique.add((w.$2, w.$3))) Position(x: w.$2, y: w.$3),
    ];
    var k = 0;
    for (final type in [for (var i = 0; i < subs; i++) UnitType.submarine, for (var i = 0; i < destroyers; i++) UnitType.destroyer]) {
      if (k >= tiles.length) break;
      // Spread them: every third tile of the near ones, so they do not all stand next to each other (adjacency finds a unit).
      final p = tiles[(k * 3).clamp(0, tiles.length - 1)];
      k++;
      if (!taken.add((p.x, p.y))) continue;
      added.add(UnitFactory.createUnit(type, p, ownerID: owner));
    }
    final research = state.researchOf(owner);
    state = state.copyWith(research: {
      ...state.research,
      owner: research.copyWith(completed: {...research.completed, 'submarines', 'sonar'}),
    });
  }
  state = state.copyWith(units: [...state.units, ...added]);
  state = state.copyWith(diplomacy: state.diplomacy.withRelation('ai_player_1', 'ai_player_2', const Relation(DiplomaticStatus.war, since: 100)));
  final text = jsonEncode(state.toJson());
  File('tool/bench/saves/stealth_r125.json.gz').writeAsBytesSync(gzip.encode(utf8.encode(text)), flush: true);
  stdout.writeln('wrote tool/bench/saves/stealth_r125.json.gz: ${added.length} units added (${added.where((u) => u.spec.stealth != null).length} stealth)');
}
