import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

class TurnInfoPanel extends StatelessWidget {
  final GameState gameState;
  final int turn;
  final VoidCallback onNextTurn;
  final VoidCallback onJumpToFirstCity;
  final VoidCallback? onJumpToEnemyHQ;

  const TurnInfoPanel({
    super.key,
    required this.gameState,
    required this.turn,
    required this.onNextTurn,
    required this.onJumpToFirstCity,
    this.onJumpToEnemyHQ,
  });

  // Prüfen, ob es Stadtzentren gibt
  bool _hasCities() {
    return gameState.buildings.any((building) => building.type == BuildingType.cityCenter);
  }
  
  // Konvertiert die interne Strategie-Bezeichnung in einen benutzerfreundlichen Text
  Widget _buildOpponentCard(Player opponent) {
    final units = gameState.units.where((u) => u.ownerID == opponent.id).length;
    final buildings = gameState.buildings.where((b) => b.ownerID == opponent.id);
    final cities = buildings.where((b) => b.type == BuildingType.cityCenter).length;
    final army = gameState.units
        .where((u) => u.ownerID == opponent.id && u.isCombatUnit)
        .length;
    final eliminated = cities == 0 && units == 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.1),
        border: Border.all(color: Colors.red.shade800, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Opponent: ${opponent.name}',
                  style: TextStyle(
                    color: Colors.red.shade800,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              if (onJumpToEnemyHQ != null && cities > 0)
                Icon(Icons.my_location, size: 12, color: Colors.red.shade800),
            ],
          ),
          if (gameState.roundsToTakeCity(opponent.id) != null)
            Text(
              'No city, no settler: ${gameState.roundsToTakeCity(opponent.id)} rounds left',
              style: TextStyle(color: Colors.red.shade900, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          const SizedBox(height: 4),
          Text(
            eliminated
                ? 'Eliminated'
                : '$cities cities, $units units ($army fighters), ${buildings.length} buildings',
            style: TextStyle(color: Colors.red.shade900, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerScores(BuildContext context) {
    final allPlayerPoints = ScoreService.getAllPlayerPoints(gameState);
    final playerRanking = ScoreService.getPlayerRanking(gameState);
    
    if (allPlayerPoints.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        // Show top 3 players or all if less than 4 players
        ...playerRanking.take(3).map((entry) {
          final playerId = entry.key;
          final points = entry.value;
          final player = gameState.playerManager.getPlayer(playerId);
          
          if (player == null) return const SizedBox.shrink();
          
          final isLeader = playerId == ScoreService.getLeadingPlayer(gameState);
          final isHuman = player.isHuman;
          
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isHuman ? Icons.person : Icons.computer,
                  color: isHuman ? Colors.blue : Colors.red.shade700,
                  size: 16,
                ),
                const SizedBox(width: 4),
                if (isLeader)
                  Icon(Icons.emoji_events, color: Colors.amber, size: 14),
                const SizedBox(width: 2),
                Expanded(
                  child: Text(
                    '${player.name}: $points',
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      fontWeight: isLeader ? FontWeight.bold : FontWeight.normal,
                      color: isLeader ? Colors.amber.shade700 : null,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
        
        // Show "..." if there are more than 3 players
        if (playerRanking.length > 3)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              '... and ${playerRanking.length - 3} more',
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                fontStyle: FontStyle.italic,
                color: Colors.grey,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      width: 220,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      // With many opponents the panel scrolls instead of overflowing.
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Turn $turn',
            style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          
          // Current Player Display
          Container(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            decoration: BoxDecoration(
              color: gameState.isCurrentPlayerHuman 
                  ? Colors.blue.withOpacity(0.2) 
                  : Colors.red.withOpacity(0.2),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: gameState.isCurrentPlayerHuman 
                    ? Colors.blue 
                    : Colors.red,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  gameState.isCurrentPlayerHuman ? Icons.person : Icons.computer,
                  color: gameState.isCurrentPlayerHuman ? Colors.blue : Colors.red,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Current: ${gameState.playerManager.getPlayer(gameState.currentPlayerId)?.name ?? gameState.currentPlayerId}',
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      fontWeight: FontWeight.bold,
                      color: gameState.isCurrentPlayerHuman ? Colors.blue.shade700 : Colors.red.shade700,
                    ),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          // No city and no settler: the clock is running.
          if (gameState.roundsToTakeCity(gameState.currentPlayerId) != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.15),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.red),
              ),
              child: Text(
                'No city and no settler: ${gameState.roundsToTakeCity(gameState.currentPlayerId)} '
                'rounds left to take a city, or the game is lost.',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          const SizedBox(height: 8),
          
          // Player scores section
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              children: [
                Text(
                  'Player Scores',
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                _buildPlayerScores(context),
              ],
            ),
          ),
          
          for (final opponent in gameState.playerManager.allPlayers
              .where((p) => p.id != gameState.currentPlayerId)) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: onJumpToEnemyHQ,
              child: _buildOpponentCard(opponent),
            ),
          ],

          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  flex: 1,
                  child: ElevatedButton.icon(
                    onPressed: _hasCities() ? onJumpToFirstCity : null,
                    icon: const Text('🏛️'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _hasCities() ? Colors.green : Colors.grey,
                      minimumSize: const Size(0, 36),
                    ),
                    label: Text(
                      'First City',
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: ElevatedButton.icon(
                    onPressed: onNextTurn,
                    icon: const Text('⏭️'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      minimumSize: const Size(0, 36),
                    ),
                    label: Text(
                      'End Turn',
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }
}