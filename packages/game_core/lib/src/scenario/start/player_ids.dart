/// The ids a start gives its players (the saves, the recordings, the screens and the tools know them): one human player
/// `human_player_1` in a game with a human, and `ai_player_N` for the computer players, N counted from 1.
abstract final class PlayerIds {
  /// The human player of the free game and of a scenario game.
  static const String human = 'human_player_1';

  /// The N-th computer player (N from 1).
  static String ai(int n) => 'ai_player_$n';

  /// The id of the player at [index] (from 0) of a list of seats that name none: `human_player_N` or `ai_player_N`, N from 1.
  static String defaultFor({required bool isAi, required int index}) => '${isAi ? 'ai' : 'human'}_player_${index + 1}';
}

/// The names a game saves for the person who plays, where it has no other: the free game and the games of the tools say
/// "Player", a mission "You". The app shows them in its language.
abstract final class PlayerNames {
  static const player = 'Player';
  static const you = 'You';
}
