// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// The countries of the Europe scenario on the maps: a colour for each, a place for its name, and
/// what the display says about each (how many cities its player holds now, whether it is out).
/// Null for every other game: [of] gives nothing there.
class NationView {
  /// The index in `europeNations` of the country the current player plays, if any.
  final int? own;

  /// The player of each country (by the name the start gives them), and the cities it holds now.
  final List<String?> players;
  final List<int> cities;
  final List<bool> out;

  /// Without fog of war the display says how many cities each country holds; with it only for the
  /// player's own country (the others are not known).
  final bool showCounts;

  const NationView._(this.own, this.players, this.cities, this.out, this.showCounts);

  /// The view of the countries in [state], or null when the game is not the Europe scenario.
  static NationView? of(GameState state) {
    if (state.map.scenario != TileMap.europeScenario) return null;
    final byName = {for (final p in state.playerManager.allPlayers) p.name: p.id};
    final players = [for (final n in europeNations) byName[n.name]];
    final cityCount = <String, int>{};
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) cityCount[b.ownerID] = (cityCount[b.ownerID] ?? 0) + 1;
    }
    final me = state.playerManager.getPlayer(state.currentPlayerId)?.name;
    final own = europeNations.indexWhere((n) => n.name == me);
    return NationView._(
      own < 0 ? null : own,
      players,
      [for (final p in players) p == null ? 0 : cityCount[p] ?? 0],
      [for (final p in players) p != null && state.isEliminated(p)],
      !state.fogOfWar,
    );
  }

  /// What is written under the name of country [i] on the overview.
  String labelFor(int i) {
    final name = europeNations[i].name;
    if (!showCounts && i != own) return name;
    if (out[i]) return '$name · out';
    final n = cities[i];
    return '$name\n$n ${n == 1 ? 'city' : 'cities'}';
  }

  // ---- colours -----------------------------------------------------------------

  /// The colour of country [i]: hues a golden angle apart, so that neighbours in the list differ, none
  /// of them blue (the sea is blue, and a blue country looks like water).
  static Color colorOf(int i) => _colours[i % _colours.length];

  static final List<Color> _colours = [
    // 285 degrees of hue, from 255 round to 180: purple, red, orange, yellow, green, teal.
    for (var i = 0; i < 64; i++) HSLColor.fromAHSL(1, (255 + (i * 137.508) % 285) % 360, 0.55, 0.52).toColor(),
  ];

  static const Color ownBorder = Color(0xFFE3C27E);

  /// The terrain colour [terrain] as it looks on country [i]: the country's colour laid over it; the
  /// player's own country is gold, whatever its colour.
  static Color tint(Color terrain, int i, {bool own = false}) =>
      own ? Color.lerp(terrain, ownBorder, 0.6)! : Color.lerp(terrain, colorOf(i), 0.40)!;

  /// The colour of a tile on a border: the tinted one darkened, gold for the own country.
  static Color border(Color tinted, {bool own = false}) => own ? ownBorder : Color.lerp(tinted, Colors.black, 0.5)!;

  // ---- places of the names -----------------------------------------------------

  static List<Position>? _centers;

  /// The tile of country [i] nearest to the middle of its land, where its name is written.
  static Position centerOf(int i) => (_centers ??= _work())[i];

  static List<Position> _work() {
    final r = EuropeRaster.instance;
    final n = europeNations.length;
    final sx = List.filled(n, 0), sy = List.filled(n, 0), count = List.filled(n, 0);
    for (var y = r.originY; y < r.originY + r.height; y++) {
      for (var x = r.originX; x < r.originX + r.width; x++) {
        final i = r.nationIndexAt(x, y);
        if (i < 0) continue;
        sx[i] += x;
        sy[i] += y;
        count[i]++;
      }
    }
    final best = List<Position?>.filled(n, null), bestD = List.filled(n, 1 << 30);
    for (var y = r.originY; y < r.originY + r.height; y++) {
      for (var x = r.originX; x < r.originX + r.width; x++) {
        final i = r.nationIndexAt(x, y);
        if (i < 0) continue;
        final dx = x * count[i] - sx[i], dy = y * count[i] - sy[i];
        final d = dx * dx + dy * dy;
        if (d < bestD[i]) {
          bestD[i] = d;
          best[i] = Position(x: x, y: y);
        }
      }
    }
    return [for (var i = 0; i < n; i++) best[i] ?? Position(x: europeNations[i].capital.x, y: europeNations[i].capital.y)];
  }
}
