import 'package:game_core/game_core.dart';

import '../../ui3d/input/tap_resolver.dart';

/// What to do when several of my things stand on the tapped tile (the same
/// rules as the classic map's choice).
sealed class ChoicePlan {
  const ChoicePlan();
}

/// Select a troop of one unit type at once.
class SelectTroop extends ChoicePlan {
  final UnitType type;
  const SelectTroop(this.type);
}

/// Ask the player which one is meant.
class AskPlayer extends ChoicePlan {
  const AskPlayer();
}

/// Decides between selecting a troop and asking, for the things on [position].
/// A tile with one troop only, or with only workers, selects at once; units on
/// board a ship and any building on the tile need a question. Without
/// [hasTroopCallback] a question is always needed.
ChoicePlan planChoice({
  required List<Building> buildings,
  required List<Unit> units,
  required Set<String> passengers,
  required bool hasTroopCallback,
}) {
  if (!hasTroopCallback) return const AskPlayer();
  final troops = <UnitType, List<Unit>>{};
  var aboard = 0;
  for (final u in units) {
    if (passengers.contains(u.id)) {
      aboard++;
    } else {
      (troops[u.type] ??= []).add(u);
    }
  }
  if (buildings.isEmpty && aboard == 0 && troops.length == 1) return SelectTroop(troops.keys.single);
  if (aboard == 0 && troops.isNotEmpty && units.every((u) => !u.isCombatUnit)) {
    final kinds = troops.entries.toList()
      ..sort((a, b) {
        final ready = (b.value.any((u) => u.canAct) ? 1 : 0).compareTo(a.value.any((u) => u.canAct) ? 1 : 0);
        return ready != 0 ? ready : b.value.length.compareTo(a.value.length);
      });
    return SelectTroop(kinds.first.key);
  }
  return const AskPlayer();
}

/// The resolver of the classic map, filled from the game state.
TapResolver resolverFor({
  required List<Unit> units,
  required List<Building> buildings,
  List<Unit>? enemyUnits,
  List<Building>? enemyBuildings,
  String? selectedUnitId,
  List<Position> validMoves = const [],
  bool picksTile = false,
  bool Function(Position at)? boards,
  bool Function(Position at)? gathers,
}) =>
    TapResolver(
      units: units,
      buildings: buildings,
      enemyUnits: enemyUnits ?? const [],
      enemyBuildings: enemyBuildings ?? const [],
      selectedUnitId: selectedUnitId,
      validMoves: validMoves,
      picksTile: picksTile,
      boards: boards,
      gathers: gathers,
    );
