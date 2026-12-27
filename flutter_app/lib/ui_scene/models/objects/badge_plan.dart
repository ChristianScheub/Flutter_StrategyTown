import 'dart:ui' show Color;

import 'package:game_core/game_core.dart';

/// The units of one owner on one tile, as their badge counts them (pure).
class BadgeGroup {
  /// The unit the badge stands over: the selected one, else the first.
  final Unit lead;
  final bool own;
  final int count;
  final int ready;

  const BadgeGroup({required this.lead, required this.own, required this.count, required this.ready});
}

/// One badge per owner and tile, for the units in [shown] (what the map draws: fog of war has been applied to it).
/// Units on board a ship ([passengers]) are not counted, as on the classic map.
List<BadgeGroup> badgeGroups(
  Iterable<Unit> units,
  Iterable<Unit> enemyUnits, {
  required Set<String> shown,
  Set<String> passengers = const {},
  String? selectedUnitId,
}) {
  final out = <BadgeGroup>[];
  for (final (list, own) in [(units, true), (enemyUnits, false)]) {
    final groups = <(Position, String), List<Unit>>{};
    for (final u in list) {
      if (!shown.contains(u.id) || passengers.contains(u.id)) continue;
      final group = groups[(u.position, u.ownerID)] ??= [];
      u.id == selectedUnitId ? group.insert(0, u) : group.add(u);
    }
    for (final g in groups.values) {
      out.add(BadgeGroup(lead: g.first, own: own, count: g.length, ready: g.where((u) => u.actionsLeft > 0).length));
    }
  }
  return out;
}

/// A badge at its place in the world.
class PlacedBadge {
  final Unit unit;
  final bool own, faded, selected;

  /// The number of aircraft of a base.
  final bool air;
  final String? label;
  final int count, ready;
  final Color color;

  /// Just above the unit: world x, y (up), z.
  final double x, y, z;

  const PlacedBadge({
    required this.unit,
    required this.own,
    required this.faded,
    required this.selected,
    required this.count,
    required this.ready,
    required this.color,
    required this.x,
    required this.y,
    required this.z,
    this.air = false,
    this.label,
  });

  @override
  bool operator ==(Object other) =>
      other is PlacedBadge &&
      identical(other.unit, unit) &&
      other.own == own &&
      other.faded == faded &&
      other.selected == selected &&
      other.count == count &&
      other.ready == ready &&
      other.color == color &&
      other.x == x &&
      other.y == y &&
      other.z == z &&
      other.air == air &&
      other.label == label;

  @override
  int get hashCode => Object.hash(unit.id, own, faded, selected, count, ready, color, x, y, z, air, label);
}
