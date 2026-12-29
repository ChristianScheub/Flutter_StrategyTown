import '../models/ai/ai_setting.dart';
import '../models/game/deal.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/game/text_ref.dart';
import '../ports/computer_players.dart';
import '../rules/diplomacy_opinion.dart';
import 'ai_forecast.dart';
import 'rule_based/ai_difficulty.dart';
import 'rule_based/diplomacy_module.dart';
import 'rule_based/diplomacy_texts.dart';
import 'turn_orchestrator.dart';

export 'rule_based/diplomacy_texts.dart' show SayOccasion;

/// What a screen may ask about a computer player. It only answers; it never moves anything and leaves no trace in what
/// the computer player remembers.
class AiInsight {
  /// For the computer players of the running game. Answers "not known" when somebody else than the central computer
  /// player fills them in.
  AiInsight.of(ComputerPlayers computerPlayers) : _players = computerPlayers is TurnOrchestrator ? computerPlayers : null;

  final TurnOrchestrator? _players;

  /// The level [playerId] plays on: without computer players of our own the one the state records, else Easy.
  AiDifficulty levelOf(GameState state, String playerId) =>
      _players?.profileOf(state, playerId).level ?? _recorded(state, playerId)?.level ?? AiDifficulty.easy;

  /// What [playerId] remembers of the deeds of others (everything when not known).
  DiplomacyMemory memoryOf(GameState state, String playerId) =>
      _players?.profileOf(state, playerId).diplomacyMemory ??
      _recorded(state, playerId)?.profile.diplomacyMemory ??
      DiplomacyMemory.all;

  static AiSetting? _recorded(GameState state, String playerId) =>
      AiSetting.resolve(state.aiLevels[playerId], style: state.aiStyles[playerId]);

  /// What [ai] would answer if [from] offered [kind] now.
  AiForecast forecast(GameState state, String ai, String from, ProposalKind kind, {DealTerms? terms}) {
    final players = _players;
    if (players == null) return const AiForecast.network();
    final profile = players.profileOf(state, ai);
    // The AI's own memory holds the dials of its current plan; an AI wrapped for its moods (or a network) is not
    // listed, so its plan is not known.
    final memory = players.ruleAgents[ai]?.memory;
    if (profile.neural) return const AiForecast.network();
    if (profile.doctrines && memory == null) return const AiForecast.notYet();
    return AiForecast(
        DiplomacyModule.prognosis(state, ai, from, kind, profile: profile, memory: memory, terms: terms));
  }

  /// What [ai] says on [occasion], in the voice of its present style: the key for an app that translates it, and the
  /// English sentence.
  ({TextRef ref, String text}) say(GameState state, String ai, SayOccasion occasion) {
    final doctrine = _players?.ruleAgents[ai]?.memory.doctrine;
    return (
      ref: DiplomacyTexts.sayRef(doctrine, occasion, state.turn, ai),
      text: DiplomacyTexts.say(doctrine, occasion, state.turn, ai),
    );
  }
}
