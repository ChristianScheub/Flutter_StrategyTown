import '../models/game/diplomacy_factors.dart';

/// What a computer player would answer to an offer, or why that cannot be told.
final class AiForecast {
  const AiForecast(DiplomacyAnswer this.answer) : network = false;

  /// Nobody here can tell: a network decides, or somebody else plays the computer players.
  const AiForecast.network()
      : answer = null,
        network = true;

  /// The plan comes from what the computer player remembers: it has none before its first round.
  const AiForecast.notYet()
      : answer = null,
        network = false;

  final DiplomacyAnswer? answer;

  /// Without an [answer]: whether it will never be told (rather than not yet).
  final bool network;
}
