import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/services/stats_service.dart';
import '../models/same_sort.dart';

/// The score. What a player has now is counted by [StatsService] (economy,
/// military, cities, buildings, research); this service keeps the part a
/// snapshot cannot see, the glory of a player ([Player.glory]), and its
/// kills and losses:
///  * a kill: +[unitKillPoints] glory, a kill for the killer and a loss for
///    the owner of the unit
///  * a captured building: +[buildingCapturePoints] + its level, a city
///    +[cityCapturePoints] + its level (what the city itself was worth moves
///    over with it in the snapshot)
/// Founding cities, training units and upgrades count through the snapshot.
class ScoreService {
  static const int unitKillPoints = 5;
  static const int buildingCapturePoints = 5;
  static const int cityCapturePoints = 25;

  /// A city was founded: counted by the snapshot, no glory.
  static GameState addCityFoundationPoints(GameState state, String playerID) => state;

  /// A unit was trained: counted by the snapshot, no glory.
  static GameState addUnitTrainingPoints(GameState state, String playerID) => state;

  /// A unit was destroyed: glory and a kill for the killer, a loss for its owner.
  static GameState handleUnitKill(GameState state, Unit killedUnit, String killerPlayerID, {bool isTowerKill = false}) {
    var players = state.playerManager;
    final killer = players.getPlayer(killerPlayerID);
    if (killer != null && killerPlayerID != killedUnit.ownerID) {
      players = players.updatePlayer(
          killer.copyWith(glory: killer.glory + unitKillPoints, kills: killer.kills + 1));
    }
    final victim = players.getPlayer(killedUnit.ownerID);
    if (victim != null) {
      players = players.updatePlayer(victim.copyWith(losses: victim.losses + 1));
    }
    if (identical(players, state.playerManager)) return state;
    return state.copyWith(playerManager: players);
  }

  /// A building was captured: glory for its new owner.
  static GameState handleBuildingCapture(GameState state, Building capturedBuilding, String newOwnerID) {
    final newOwner = state.playerManager.getPlayer(newOwnerID);
    if (newOwner == null) return state;
    final base = capturedBuilding.type == BuildingType.cityCenter ? cityCapturePoints : buildingCapturePoints;
    return state.copyWith(
        playerManager:
            state.playerManager.updatePlayer(newOwner.copyWith(glory: newOwner.glory + base + capturedBuilding.level)));
  }

  /// A building was upgraded: counted by the snapshot, no glory.
  static GameState addBuildingUpgradePoints(GameState state, Building building, String playerID) => state;

  /// Holt die Punkte eines bestimmten Spielers
  static int getPlayerPoints(GameState state, String playerID) {
    if (!state.playerManager.hasPlayer(playerID)) return 0;
    return StatsService.of(state, playerID).total;
  }

  /// Holt die Punktestände aller Spieler
  static Map<String, int> getAllPlayerPoints(GameState state) {
    final points = <String, int>{};
    for (final player in state.playerManager.allPlayers) {
      // Eliminated players stay listed (the HUD marks them), but with no score.
      points[player.id] = state.isEliminated(player.id) ? 0 : StatsService.of(state, player.id).total;
    }
    return points;
  }

  /// Ermittelt den Spieler mit den meisten Punkten
  static String? getLeadingPlayer(GameState state) {
    final ranking = getPlayerRanking(state);
    return ranking.isEmpty ? null : ranking.first.key;
  }

  /// Ermittelt das Ranking aller Spieler nach Punkten
  static List<MapEntry<String, int>> getPlayerRanking(GameState state) {
    final points = getAllPlayerPoints(state);
    final ranking = points.entries.toList();
    // best first; ties by id so the order stays the same
    ranking.sortSame((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return ranking;
  }

  /// Überprüft, ob ein Spieler eine bestimmte Punktzahl erreicht hat (für Siegbedingungen)
  static bool hasPlayerReachedScore(GameState state, String playerID, int targetScore) {
    return getPlayerPoints(state, playerID) >= targetScore;
  }

  /// Überprüft, ob irgendein Spieler eine bestimmte Punktzahl erreicht hat
  static bool hasAnyPlayerReachedScore(GameState state, int targetScore) {
    return state.playerManager.allPlayers.any((player) => getPlayerPoints(state, player.id) >= targetScore);
  }
}