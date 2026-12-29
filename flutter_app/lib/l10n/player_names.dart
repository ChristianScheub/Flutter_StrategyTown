import 'package:game_core/game_core.dart';

import 'app_texts.dart';
import 'engine_texts.dart';

/// What the player [id] of [state] is called on the screen, in the language of the app; [orElse] (else the id) where there
/// is no such player. The names in a game are saved in English (or in the language a leader was drawn in) and are not
/// rewritten: a scenario's side is translated by its id (`faction:<scenario>.<side>`), the placeholder names and the
/// leaders of the free game by the English name they were saved with.
String playerNameIn(GameState state, String id, {String? orElse}) {
  final player = state.playerManager.getPlayer(id);
  if (player == null) return orElse ?? id;
  final name = player.name;
  if (name == PlayerNames.player) return tr('playerName:player', fallback: name);
  if (name == PlayerNames.you) return tr('playerName:you', fallback: name);
  final scenario = state.scenario;
  final side = scenario?.factionOf[id];
  if (side != null) return tr('faction:${scenario!.id}.$side', fallback: name);
  final leader = player.isAI ? Leaders.all.where((l) => l.name == name).firstOrNull : null;
  return leader == null ? name : leaderNameOf(leader);
}
