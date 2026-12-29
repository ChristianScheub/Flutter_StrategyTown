import '../game/game_state.dart';
import '../resource/resource.dart';
import '../units/unit.dart';
import '../units/unit_factory.dart';

/// What an AI gets on top of the rules: more at the start, and farther sight.
/// A way to make an AI stronger without changing how it plays (a handicap in
/// its favour), and a way to try out what a better level could look like.
class AiHandicap {
  /// Start resources, times this (1 = as everyone).
  final double resourceFactor;

  /// How much farther than the usual 12 tiles the AI sees.
  final int visionBonus;

  /// Settlers on top of the one everybody starts with.
  final int extraSettlers;

  /// Every resource starts at least at this amount (0 = no floor).
  final int resourceFloor;

  const AiHandicap(
      {this.resourceFactor = 1, this.visionBonus = 0, this.extraSettlers = 0, this.resourceFloor = 0});

  static const none = AiHandicap();

  /// Head start of Medium: a second settler and twice the start resources.
  static const headStart = AiHandicap(resourceFactor: 2, extraSettlers: 1);

  /// Head start of Very hard: as [headStart], and one tile more sight.
  static const headStartWithSight = AiHandicap(resourceFactor: 2, extraSettlers: 1, visionBonus: 1);

  bool get isNone => resourceFactor == 1 && visionBonus == 0 && extraSettlers == 0 && resourceFloor == 0;

  /// Gives [playerId] the start resources and settlers of [handicap]: more of
  /// each resource, and the extra settlers next to its first settler.
  static GameState applyAtStart(GameState state, String playerId, AiHandicap handicap) {
    var s = state;
    if (handicap.resourceFactor != 1 || handicap.resourceFloor > 0) {
      var res = s.getPlayerResources(playerId);
      for (final t in ResourceType.values) {
        final have = res.getAmount(t);
        var extra = (have * (handicap.resourceFactor - 1)).round();
        final floorGap = handicap.resourceFloor - (have + extra);
        if (floorGap > 0) extra += floorGap;
        if (extra > 0) res = res.add(t, extra);
      }
      s = s.updatePlayerResources(playerId, res);
    }
    if (handicap.extraSettlers > 0) {
      final first = s.units.where((u) => u.ownerID == playerId && u.type == UnitType.settler).firstOrNull;
      if (first != null) {
        s = s.copyWith(units: [
          ...s.units,
          for (var i = 0; i < handicap.extraSettlers; i++)
            UnitFactory.createUnit(UnitType.settler, first.position, ownerID: playerId, currentTurn: s.turn),
        ]);
      }
    }
    return s;
  }
}
