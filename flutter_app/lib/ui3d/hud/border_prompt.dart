import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'hud_style.dart';

/// The question before a unit crosses the land of a player it is at peace with (concept ConceptBorder.md, D-23): their land is
/// closed to it, and the way over leads through a declaration of war. `MoveUnit` never declares a war by itself; the player says
/// yes here, then the app sends `DeclareWar` for each owner and the move.
abstract final class BorderPrompt {
  /// The owners [unit] has to be at war with to reach [target] this round: empty when the way is free, when the border is not
  /// what is in the way, when a pact or the peace lock forbids a war, or when the unit cannot get there this round even at war.
  static Set<String> owners(GameState state, Unit unit, Position target) {
    if (!unit.canAct || unit.ownerID != state.currentPlayerId) return const {};
    if (!BorderCrossing.closesTheWay(state, unit, target)) return const {};
    return BorderCrossing.ownersToCross(state, unit, target);
  }

  /// The words of the question for [owners] (names, in the order of their ids).
  static String question(GameState state, Set<String> owners, int units) {
    final names = [for (final id in (owners.toList()..sort())) state.playerManager.getPlayer(id)?.name ?? id];
    final who = names.length == 1 ? names.single : '${names.take(names.length - 1).join(', ')} and ${names.last}';
    final what = units == 1 ? 'The way' : 'The way for these $units units';
    final broken = [
      for (final id in owners)
        if (DiplomacyRules.breaksTreaty(state, state.currentPlayerId, id)) state.playerManager.getPlayer(id)?.name ?? id,
    ];
    return '$what leads over the land of $who. You are at peace, so it is closed to you: going there means war.'
        '${broken.isEmpty ? '' : ' It breaks your recent peace treaty with ${broken.join(' and ')}.'}';
  }

  /// Asks whether to go to war for the way; true on yes.
  static Future<bool> ask(BuildContext context, GameState state, Set<String> owners, {int units = 1}) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('borderPrompt'),
        title: const Text('Cross the border?'),
        content: Text(question(state, owners, units)),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            key: const ValueKey('borderPromptWar'),
            style: FilledButton.styleFrom(minimumSize: const Size(96, HudStyle.touch), backgroundColor: HudStyle.bad),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Declare war and go'),
          ),
        ],
      ),
    );
    return yes ?? false;
  }

  /// Declares war on every one of [owners], in the order of their ids, through [dispatch]; false when one declaration is refused
  /// (the rest stays as it was).
  static bool declare(String me, Set<String> owners, ActionResult Function(GameCommand) dispatch) {
    for (final id in owners.toList()..sort()) {
      if (!dispatch(DeclareWar(me, id)).ok) return false;
    }
    return true;
  }
}
