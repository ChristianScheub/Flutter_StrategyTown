import 'package:game_core/game_core.dart';

import 'territory_view.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/player_names.dart';

/// The name sign of one piece of land (design A): whose land it is and what the diplomacy says about it towards the player.
final class LandSign {
  const LandSign({
    required this.at,
    required this.owner,
    required this.name,
    required this.status,
    required this.open,
    required this.passage,
    required this.tiles,
  });

  /// A tile of the land near its middle.
  final Position at;
  final String owner;
  final String name;

  /// The status towards the player the signs are for (null: the player's own land).
  final DiplomaticStatus? status;

  /// Whether the player's troops may enter (own land, war, alliance, a right of passage).
  final bool open;
  final bool passage;
  final int tiles;
}

/// The signs of the pieces of a [TerritoryView]. The view is made once per territory; the diplomacy changes without the territory
/// (a war declared, a pact signed, a passage that starts or ends), so the signs are worked out apart from it and follow the diplomacy.
abstract final class LandSigns {
  static ({TerritoryView view, Object diplomacy, int turn, Object players, Object texts, List<LandSign> signs})? _last;

  /// The signs of the pieces of [view] for [me] in [state]: the answer of the last question again while the view, the diplomacy,
  /// the round and the language (the names are translated) are the same.
  static List<LandSign> of(GameState state, String me, TerritoryView view) {
    final last = _last;
    if (last != null &&
        identical(last.view, view) &&
        identical(last.diplomacy, state.diplomacy) &&
        last.turn == state.turn &&
        identical(last.players, state.playerManager) &&
        identical(last.texts, AppTexts.current)) {
      return last.signs;
    }
    final signs = List<LandSign>.unmodifiable([
      for (final p in view.pieces)
        LandSign(
          at: p.at,
          owner: p.owner,
          name: playerNameIn(state, p.owner),
          status: p.owner == me ? null : DiplomacyRules.statusOf(state, me, p.owner),
          open: p.owner == me || !TerritoryRules.isClosed(state, me, p.owner),
          passage: p.owner != me && state.diplomacy.hasPassage(me, p.owner, state.turn),
          tiles: p.tiles,
        ),
    ]);
    _last = (view: view, diplomacy: state.diplomacy, turn: state.turn, players: state.playerManager, texts: AppTexts.current, signs: signs);
    return signs;
  }
}
