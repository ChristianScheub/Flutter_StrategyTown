import 'package:game_core/src/models/buildings/building.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/models/resource/resource.dart';
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/commands/commands.dart';
import 'package:game_core/src/rules/action_result.dart';
import 'package:game_core/src/services/game/selection.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';

/// Base class for all game services providing common functionality
abstract class BaseGameService {
  final GameStateNotifier _notifier;

  BaseGameService(this._notifier);

  /// Get current game state
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  GameState get state => _notifier.state;

  /// Update game state
  void updateState(GameState newState) {
    _notifier.updateState(newState);
  }

  /// Applies a command to the game; see [GameStateNotifier.dispatch].
  ActionResult dispatch(GameCommand command) => _notifier.dispatch(command);

  /// Current interaction selection (not part of the game state).
  Selection get selection => _notifier.selection;

  void setSelection(Selection selection) => _notifier.setSelection(selection);

  /// Get selected unit safely
  Unit? get selectedUnit => ResolvedSelection(selection, state).selectedUnit;

  /// Get selected building safely
  Building? get selectedBuilding => ResolvedSelection(selection, state).selectedBuilding;

  /// Check if player has enough resources
  bool hasEnoughResources(Map<ResourceType, int> cost) {
    return state.resources.hasEnoughMultiple(cost);
  }

  /// Update resources after spending
  GameState subtractResources(GameState currentState, Map<ResourceType, int> cost) {
    return currentState.copyWith(
      resources: currentState.resources.subtractMultiple(cost)
    );
  }
}
