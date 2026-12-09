import 'package:riverpod/riverpod.dart';

import '../../models/buildings/building.dart';
import '../../models/game/game_setup.dart';
import '../../models/game/game_state.dart';
import '../../models/game_rng.dart';
import '../../models/units/unit.dart';
import '../../services/controlService/game_controller.dart';
import '../../services/controlService/init_game_for_gui_service.dart';
import '../../services/game/game_state_notifier.dart';
import '../rule_based/ai_difficulty.dart';
import '../rule_based/ai_profile.dart';
import '../rule_based/ai_view.dart';
import '../turn_orchestrator.dart';
import 'mlp.dart';
import 'neural_agent.dart';

/// A rule AI the network can play against: a level, or a harder test opponent.
class Opponent {
  final String name;
  final AiProfile profile;

  /// Set for a league opponent: a frozen network (an earlier training state) that
  /// plays this seat as Hard, instead of a plain rule AI.
  final Mlp? network;
  const Opponent(this.name, this.profile, [this.network]);

  /// A league opponent: the Hard player (Medium logic, no head start) steered by [network].
  factory Opponent.net(String name, Mlp network, {bool advanced = true}) =>
      Opponent(name, AiDifficulty.hard.profile.copyWith(advanced: advanced), network);

  static final veryEasy = Opponent('veryEasy', AiDifficulty.veryEasy.profile);
  static final easy = Opponent('easy', AiDifficulty.easy.profile);
  static final medium = Opponent('medium', AiDifficulty.medium.profile);

  /// Medium that also starts with 3000 of every resource: a stiff test for the
  /// network, used in evaluations.
  static final mediumRich = Opponent(
      'mediumRich',
      AiDifficulty.medium.profile.copyWith(
          handicap: const AiHandicap(
              resourceFactor: 2, visionBonus: 1, extraSettlers: 1, resourceFloor: 3000)));

  /// Medium's logic without a head start, but erratic: random wars, offers, raids
  /// and sloppy moves, like a person (or a language model) who does not think the
  /// way our AI does. A network must not only learn to beat one style of play.
  static final erratic = Opponent(
      'erratic', AiDifficulty.medium.profile.copyWith(handicap: AiHandicap.none, noise: 1.0));

  /// The rich Medium (3000 of every resource, second settler, more sight) that
  /// plays erratically.
  static final erraticRich = Opponent('erraticRich', mediumRich.profile.copyWith(noise: 1.0));

  /// Medium's logic without a head start that digs in all game: towers, walls,
  /// pacts, few attacks. The way a person who walls himself in plays.
  static final turtle = Opponent(
      'turtle', AiDifficulty.medium.profile.copyWith(handicap: AiHandicap.none, fixedDoctrine: 'turtle'));

  /// Medium's logic without a head start that rushes all game: early, hard, close combat.
  static final rusher = Opponent(
      'rusher', AiDifficulty.medium.profile.copyWith(handicap: AiHandicap.none, fixedDoctrine: 'rusher'));

  /// Medium with its head start and the improved strategy and tactics of the quality
  /// work (`AiDifficulty.mediumNext`): a different style of play from plain Medium.
  static final mediumNext = Opponent('mediumNext', AiDifficulty.mediumNext.profile);

  static final all = [veryEasy, easy, medium, mediumRich, erratic, erraticRich, turtle, rusher, mediumNext];

  static Opponent? byName(String n) {
    for (final o in all) {
      if (o.name == n) return o;
    }
    return null;
  }
}

/// The result of one game of a network against a rule AI.
class EpisodeResult {
  /// 1 won, -1 lost, 0 undecided when the round limit came.
  final int outcome;
  final int turns;

  /// From -1 (lost) to +1.2 (won fast): the outcome, and if undecided how well it stood.
  final double fitness;

  const EpisodeResult(this.outcome, this.turns, this.fitness);
}

/// How well [me] stands among the others, from -1 to 1: its share of all
/// cities and army strength, compared with a fair share (1 / players).
double standing(GameState s, String me, List<String> everyone) {
  int cities(String id) =>
      s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
  double army(String id) => s.units
      .where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander)
      .fold(0.0, (a, u) => a + AiView.strengthOf(u));
  final totalCities = everyone.fold(0, (a, id) => a + cities(id));
  final totalArmy = everyone.fold(0.0, (a, id) => a + army(id));
  final fair = 1 / everyone.length;
  // Where nobody has anything yet, everybody stands at a fair share.
  final share = 0.6 * (totalCities == 0 ? fair : cities(me) / totalCities) +
      0.4 * (totalArmy == 0 ? fair : army(me) / totalArmy);
  final span = fair > 1 - fair ? fair : 1 - fair;
  return ((share - fair) / span).clamp(-1.0, 1.0);
}

/// Plays one game of [network] against rule AIs of the levels in [opponents]
/// (so with 1 to 3 opponents it is a game of 2 to 4 players) and scores it. The
/// network sits inside the player's [NeuralAgent], exactly as it does when it
/// plays for real. [slot] is the place of the network among the players (0 is
/// the first). Runs in whatever isolate calls it (a trainer calls it in many
/// at once). The game ends early when the network is out of it.
EpisodeResult playEpisode({
  required Mlp network,
  required List<Opponent> opponents,
  required int seed,
  int slot = 0,
  int maxTurns = 500,
  StartDistance distance = StartDistance.near,
  // Which logic the network's seat plays: the improved one (advanced, as Hard does) or the old plain Medium logic.
  bool hardAdvanced = true,
  // Weight of the standing in the score of an undecided game (a win pays 1 to 1.2).
  double undecidedWeight = 0.8,
}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  try {
    final players = opponents.length + 1;
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: distance);
    final ids = [for (var i = 1; i <= players; i++) 'ai_player_$i'];
    final me = ids[slot % players];
    final notifier = c.read(gameStateProvider.notifier);
    var next = 0;
    for (final id in ids) {
      if (id == me) {
        notifier.setAiPlayerProfile(id, AiDifficulty.hard.profile.copyWith(advanced: hardAdvanced));
      } else {
        final opponent = opponents[next++];
        final profile = opponent.profile;
        notifier.setAiPlayerProfile(id, profile);
        if (opponent.network != null) playerNetworks[id] = opponent.network!;
        // As in a real game, the opponent starts with what its level grants.
        if (!profile.handicap.isNone) {
          notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), id, profile.handicap));
        }
      }
    }
    neuralOverride = network;
    final ctl = c.read(gameControllerProvider);
    for (var i = 0; i < maxTurns; i++) {
      final s = c.read(gameStateProvider);
      if (s.isGameOver || s.isEliminated(me)) break;
      ctl.endTurn();
    }
    final s = c.read(gameStateProvider);
    var outcome = 0;
    if (s.isGameOver) outcome = s.winnerIds.contains(me) ? 1 : -1;
    if (s.isEliminated(me)) outcome = -1;
    final speed = outcome == 1 ? 0.2 * (1 - s.turn / maxTurns) : 0.0;
    final stand = standing(s, me, ids);
    // A lost game still tells how close it was, so candidates can be told apart.
    final fitness = outcome == 0
        ? undecidedWeight * stand
        : outcome == 1
            ? 1 + speed
            : -1 + 0.4 * (stand + 1) / 2;
    return EpisodeResult(outcome, s.turn, fitness);
  } finally {
    neuralOverride = null;
    playerNetworks.clear();
    c.dispose();
  }
}
