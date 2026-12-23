// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'faction_colors.dart';

/// What the display knows about the factions of a scenario that does not change while the game is played: who owns
/// which tile, the colour of each faction and where its name is written. Made once for a scenario (see
/// `factionTablesProvider`); the counts that change with every round are in [FactionView].
class FactionTables {
  FactionTables._(this.scenarioId, this.layer, this.factions, this.territory, this.centers, this.tiles, this.colors);

  /// The tables of the scenario [scenario] on its region layer [layer].
  factory FactionTables.of(Scenario scenario, RegionLayer layer) {
    final start = scenario.start;
    final factions = start is SiteStart ? start.factionsOn(layer) : const <Faction>[];
    final territory = FactionTerritory(layer, factions);
    final (centers, tiles, neighbours) = _places(layer, territory, factions);
    return FactionTables._(scenario.id, layer, factions, territory, centers, tiles, FactionColors.assign(neighbours));
  }

  final String scenarioId;
  final RegionLayer layer;
  final List<Faction> factions;
  final FactionTerritory territory;

  /// The tile of each faction nearest to the middle of its land, where its name is written, and how many tiles it owns.
  final List<Position> centers;
  final List<int> tiles;

  /// The index of the faction that owns the tile, or -1 (sea, free land, outside the world).
  int indexAt(int x, int y) => territory.factionIndexAt(x, y);

  /// The index of the faction with this id, or -1.
  int indexOf(String factionId) => factions.indexWhere((f) => f.id == factionId);

  /// The colour of faction [i]: the faction's own when it has one, else hues a golden angle apart, so that neighbours in
  /// the list differ, none of them blue (the sea is blue, and a blue country looks like water).
  /// The colour of each faction on the map and in the menus (see [FactionColors]; the colour a scenario names is not used, so
  /// that neighbours can always be told apart).
  final List<Color> colors;

  Color colorOf(int i) => colors[i];

  /// How far across water two countries still count as neighbours, in tiles.
  static const List<int> _reach = [1, 8, 16];

  static (List<Position>, List<int>, List<Set<int>>) _places(RegionLayer layer, FactionTerritory territory, List<Faction> factions) {
    final n = factions.length;
    final f = layer.frame;
    final sx = List.filled(n, 0), sy = List.filled(n, 0), count = List.filled(n, 0);
    final neighbours = List.generate(n, (_) => <int>{});
    for (var y = f.minY; y <= f.maxY; y++) {
      for (var x = f.minX; x <= f.maxX; x++) {
        final i = territory.factionIndexAt(x, y);
        if (i < 0) continue;
        sx[i] += x;
        sy[i] += y;
        count[i]++;
        // Beside each other: across a border, or across a strait.
        for (final d in _reach) {
          for (final (nx, ny) in [(x + d, y), (x, y + d)]) {
            if (nx > f.maxX || ny > f.maxY) continue;
            final j = territory.factionIndexAt(nx, ny);
            if (j >= 0 && j != i) {
              neighbours[i].add(j);
              neighbours[j].add(i);
            }
          }
        }
      }
    }
    final best = List<Position?>.filled(n, null), bestD = List.filled(n, 1 << 30);
    for (var y = f.minY; y <= f.maxY; y++) {
      for (var x = f.minX; x <= f.maxX; x++) {
        final i = territory.factionIndexAt(x, y);
        if (i < 0) continue;
        final dx = x * count[i] - sx[i], dy = y * count[i] - sy[i];
        final d = dx * dx + dy * dy;
        if (d < bestD[i]) {
          bestD[i] = d;
          best[i] = Position(x: x, y: y);
        }
      }
    }
    // A faction without land on the map is written where the layer anchors its first region, else at the middle.
    Position fallback(int i) {
      for (final id in factions[i].regions) {
        final r = layer.indexOf(id);
        if (r >= 0 && layer.regions[r].anchorX != null && layer.regions[r].anchorY != null) {
          return Position(x: layer.regions[r].anchorX!, y: layer.regions[r].anchorY!);
        }
      }
      return Position(x: f.minX + f.width ~/ 2, y: f.minY + f.height ~/ 2);
    }

    return ([for (var i = 0; i < n; i++) best[i] ?? fallback(i)], count, neighbours);
  }
}

/// The factions of the running scenario as the display shows them: a colour and a name for each, and what the display
/// says about each now (how many cities it holds, whether it is out). Null for every game without a scenario.
/// The display modules (the overview, the mini map) are given one and know no scenario.
class FactionView {
  const FactionView._(this.tables, this.own, this.players, this.cities, this.out, this.showCounts);

  /// The view of the factions in [state] on [tables], or null when the game has no scenario or no tables.
  static FactionView? of(GameState state, FactionTables? tables) {
    final scenario = state.scenario;
    if (scenario == null || tables == null || tables.scenarioId != scenario.id) return null;
    final factionOf = scenario.factionOf;
    final playerOf = <String, String>{for (final e in factionOf.entries) e.value: e.key};
    final players = [for (final f in tables.factions) playerOf[f.id]];
    final cityCount = <String, int>{};
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) cityCount[b.ownerID] = (cityCount[b.ownerID] ?? 0) + 1;
    }
    final mine = factionOf[state.currentPlayerId];
    final own = mine == null ? -1 : tables.indexOf(mine);
    return FactionView._(
      tables,
      own < 0 ? null : own,
      players,
      [for (final p in players) p == null ? 0 : cityCount[p] ?? 0],
      [for (final p in players) p != null && state.isEliminated(p)],
      !state.fogOfWar || Vision.agiSight(state, state.currentPlayerId),
    );
  }

  final FactionTables tables;

  /// The index of the faction the current player plays, if any.
  final int? own;

  /// The player of each faction, and the cities it holds now.
  final List<String?> players;
  final List<int> cities;
  final List<bool> out;

  /// Without fog of war the display says how many cities each faction holds; with it only for the player's own faction
  /// (the others are not known).
  final bool showCounts;

  /// The colour of each player that plays a faction, for everything that colours things by their owner.
  Map<String, Color> get playerColours => {
        for (var i = 0; i < players.length; i++)
          if (players[i] != null) players[i]!: tables.colorOf(i),
      };

  int get length => tables.factions.length;
  String idOf(int i) => tables.factions[i].id;
  String nameOf(int i) => tables.factions[i].name;
  Position centerOf(int i) => tables.centers[i];
  int tilesOf(int i) => tables.tiles[i];
  Color colorOf(int i) => tables.colorOf(i);

  /// What is written under the name of faction [i] on the overview.
  String labelFor(int i) {
    final name = nameOf(i);
    if (!showCounts && i != own) return name;
    if (out[i]) return '$name · out';
    final n = cities[i];
    return '$name\n$n ${n == 1 ? 'city' : 'cities'}';
  }

  @override
  bool operator ==(Object other) =>
      other is FactionView &&
      identical(other.tables, tables) &&
      other.own == own &&
      other.showCounts == showCounts &&
      _same(other.players, players) &&
      _same(other.cities, cities) &&
      _same(other.out, out);

  @override
  int get hashCode => Object.hash(identityHashCode(tables), own, showCounts, Object.hashAll(cities), Object.hashAll(out));

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // ---- colours -----------------------------------------------------------------

  static const Color ownBorder = Color(0xFFE3C27E);

  /// The terrain colour [terrain] as it looks on a faction of the colour [faction]: the colour laid over it; the
  /// player's own faction is gold, whatever its colour.
  static Color tint(Color terrain, Color faction, {bool own = false}) =>
      own ? Color.lerp(terrain, ownBorder, 0.6)! : Color.lerp(terrain, faction, 0.40)!;

  /// The colour of a tile on a border: the tinted one darkened, gold for the own faction.
  static Color border(Color tinted, {bool own = false}) => own ? ownBorder : Color.lerp(tinted, Colors.black, 0.5)!;
}
