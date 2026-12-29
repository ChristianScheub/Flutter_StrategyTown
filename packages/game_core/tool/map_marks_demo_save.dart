import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';

/// Builds a save to look at the strategic buildings, sea mines, a ruin and the magic sword on the map: takes
/// tool/saves/benchmark_unbesiegbar.json and puts them around the human player's first city (or around a city near water,
/// for the mines).
/// Usage: dart run tool/map_marks_demo_save.dart [save.json] > map_marks_demo.json (a coastal save, for example
/// tool/overseas_demo.json, gives the mines water to lie in)
void main(List<String> args) {
  CentralAi.install();
  final json = jsonDecode(File(args.isEmpty ? 'tool/saves/benchmark_unbesiegbar.json' : args.first).readAsStringSync());
  var s = GameState.fromJson(json as Map<String, dynamic>);
  const me = 'human_player_1';
  var cities = [for (final b in s.buildings) if (b.ownerID == me && b.type == BuildingType.cityCenter) b.position];
  // At the start of a game there is no city yet: the first unit of the player stands for it.
  if (cities.isEmpty) cities = [s.units.firstWhere((u) => u.ownerID == me).position];

  Iterable<Position> around(Position c, int reach) sync* {
    for (var d = 1; d <= reach; d++) {
      for (var dx = -d; dx <= d; dx++) {
        for (var dy = -d; dy <= d; dy++) {
          if (max(dx.abs(), dy.abs()) == d) yield Position(x: c.x + dx, y: c.y + dy);
        }
      }
    }
  }

  // The city with water closest, so that everything is in one view.
  int waterDistance(Position c) {
    for (final p in around(c, 14)) {
      if (s.map.getTile(p).type == TileType.water) return max((p.x - c.x).abs(), (p.y - c.y).abs());
    }
    return 99;
  }

  cities.sort((a, b) => waterDistance(a).compareTo(waterDistance(b)));
  final city = cities.first;
  final taken = {for (final b in s.buildings) b.position, for (final u in s.units) u.position};
  Position land(int min) => around(city, 14).firstWhere((p) {
        final t = s.map.getTile(p);
        if (max((p.x - city.x).abs(), (p.y - city.y).abs()) < min || !t.canBuildOn || taken.contains(p)) return false;
        // Not next to another one of these, so each can be seen on its own.
        if (taken.any((q) => (q.x - p.x).abs() + (q.y - p.y).abs() < 2)) return false;
        // Not behind trees: no forest around it.
        for (var dx = -1; dx <= 1; dx++) {
          for (var dy = -1; dy <= 2; dy++) {
            if (s.map.getTile(Position(x: p.x + dx, y: p.y + dy)).type == TileType.forest) return false;
          }
        }
        taken.add(p);
        return true;
      });

  final added = [
    for (final type in [
      BuildingType.manhattanProject,
      BuildingType.spaceCentre,
      BuildingType.missileSilo,
      BuildingType.dataCentre,
      BuildingType.laserDefence,
      BuildingType.missileDefence,
    ])
      Building.create(type, land(2), ownerID: me),
  ];
  final ruinAt = land(2), swordAt = land(2);
  final water = around(city, 14).where((p) => s.map.getTile(p).type == TileType.water).take(3).toList();
  s = s.copyWith(
    buildings: [...s.buildings, ...added],
    mines: {for (final p in water) '${p.x},${p.y}': me},
    events: s.events.copyWith(sites: [
      FindSite(id: 'demo_ruin', kind: EventKind.find, player: me, x: ruinAt.x, y: ruinAt.y, seen: true),
      FindSite(id: 'demo_sword', kind: EventKind.sword, player: me, x: swordAt.x, y: swordAt.y, seen: true, left: 8),
    ]),
  );
  stderr.writeln('city $city; ${[for (final b in added) '${b.type.name} ${b.position}']}; ruin $ruinAt; sword $swordAt; mines $water');
  print(jsonEncode(s.toJson()));
}

