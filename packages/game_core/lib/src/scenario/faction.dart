import 'package:equatable/equatable.dart';
import 'package:game_world/game_world.dart' show RegionLayer;

/// A side in a scenario: who plays and how it is shown. A faction owns the land of zero or more regions of the layer (a
/// people that arrives from the sea owns none), so a country, a bloc or a tribe is the same kind of value.
final class Faction extends Equatable {
  const Faction({required this.id, required this.name, this.regions = const [], this.colour, this.level, this.playable = true});

  final String id;
  final String name;

  /// The ids of the regions this faction owns (in the order of the layer's table, or as the scenario says).
  final List<String> regions;

  /// A colour as 0xAARRGGBB (null: the display chooses).
  final int? colour;

  /// The AI level of this faction when it is a computer player (null: the level of the set-up).
  final String? level;

  /// Whether a player may choose this faction (an AI-only empire is not offered).
  final bool playable;

  @override
  List<Object?> get props => [id, name, regions, colour, level, playable];
}

/// How the factions of a scenario are made.
abstract final class Factions {
  /// One faction per region of [layer], in the order of its table: the countries of today.
  static List<Faction> perRegion(RegionLayer layer) =>
      [for (final r in layer.regions) Faction(id: r.id, name: r.name, regions: [r.id], colour: r.color)];
}

/// Which faction owns a tile: the faction of the region the tile is in (the one lookup that the start and the display
/// both use; a tile of no region, free land and sea belong to nobody).
final class FactionTerritory {
  FactionTerritory(this.layer, this.factions) : _factionOfRegion = _index(layer, factions);

  final RegionLayer layer;
  final List<Faction> factions;
  final List<int> _factionOfRegion;

  static List<int> _index(RegionLayer layer, List<Faction> factions) {
    final byRegion = List<int>.filled(layer.regions.length, -1);
    for (var f = 0; f < factions.length; f++) {
      for (final id in factions[f].regions) {
        final r = layer.indexOf(id);
        if (r >= 0) byRegion[r] = f;
      }
    }
    return byRegion;
  }

  /// The index in [factions] of the faction that owns the tile, or -1.
  int factionIndexAt(int x, int y) {
    final r = layer.regionIndexAt(x, y);
    return r < 0 ? -1 : _factionOfRegion[r];
  }
}
