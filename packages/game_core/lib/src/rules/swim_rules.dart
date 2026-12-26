import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';

/// Amphibious units (the marines) swim: they cross water on their own, and a
/// step into water is the last step of their turn. Computer players do not use
/// it, so their games run as before.
class SwimRules {
  SwimRules._();

  /// Switched off by the bots that prove the missions can be won: their plans ferry the marines.
  static bool enabled = true;

  static bool canSwim(GameState state, Unit unit) =>
      enabled && unit.spec.amphibious && state.isHumanPlayer(unit.ownerID) && !state.isEmbarked(unit.id);

  /// [run] with everyone walking as before: for searches that must not take to the water (a march of mixed units).
  static T ashore<T>(T Function() run) {
    final was = enabled;
    enabled = false;
    try {
      return run();
    } finally {
      enabled = was;
    }
  }

  /// Water a unit would have to swim in (a dam is walked over).
  static bool isOpenWater(GameState state, Position p) =>
      state.map.getTileAt(p.x, p.y).type == TileType.water && !state.hasDamAt(p);

  static bool swimsOnto(GameState state, Unit unit, Position p) => canSwim(state, unit) && isOpenWater(state, p);

  /// Whether [unit] is in the water now: it cannot attack from there.
  static bool isSwimming(GameState state, Unit unit) =>
      unit.spec.amphibious &&
      state.isHumanPlayer(unit.ownerID) &&
      !state.isEmbarked(unit.id) &&
      isOpenWater(state, unit.position);
}
