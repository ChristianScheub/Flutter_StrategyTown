import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

/// The technologies that were finished when the current turn began, so the
/// research screen can mark what is new. Only a display: it is not saved, and it
/// is over as soon as the turn or the player changes.
class ResearchNews {
  final int turn;
  final String player;
  final Set<String> finished;

  const ResearchNews(this.turn, this.player, this.finished);

  /// What [me] just finished in [state] (empty: nothing, or old news).
  Set<String> of(GameState state, String me) => state.turn == turn && me == player ? finished : const {};

  static const ResearchNews none = ResearchNews(-1, '', {});
}

final researchNewsProvider = NotifierProvider<ResearchNewsNotifier, ResearchNews>(ResearchNewsNotifier.new);

class ResearchNewsNotifier extends Notifier<ResearchNews> {
  @override
  ResearchNews build() => ResearchNews.none;

  /// What became complete for [me] between [before] and [after].
  void record(GameState before, GameState after, String me) {
    final done = after.researchOf(me).completed.difference(before.researchOf(me).completed);
    state = ResearchNews(after.turn, me, done);
  }
}
