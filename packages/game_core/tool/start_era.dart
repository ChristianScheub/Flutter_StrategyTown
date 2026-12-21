import 'package:game_core/game_core.dart';

/// `--start-era N` and `--tech ids` of the measuring tools (arsenal concept, stage 0, PR 0.3e).
///
/// Late-era games do not happen in an ordinary game inside the turn limit, and `--alltech` of `tool/tournament.dart` hands
/// every player with a library the whole tree at once, so there is no research left to slow, no ladder of eras and no
/// start in the middle of the tree. This seeds what `EraPresets.techsFor(N)` gives a scenario (every technology of the
/// eras below N and a part of era N, in tree order) and lets research go on:
///
///  * `--start-era N` (1 to 5; later 6): the technologies of [EraPresets.techsFor];
///  * `--tech id,id,...`: those technologies and, for each, everything it `requires` (the closure);
///  * both together: the union.
///
/// [ResearchRules.advance] forgets everything of a player **without a library** at the end of every round (and keeps
/// what a player with a library has, with its running research), so the tools seed again at the start of every round
/// ([seed]): a player without a library plays the round with the seeded technologies and loses them at its end, a player
/// with a library keeps them and researches on. (`--alltech` of the tournament does the same for players with a
/// library, Appendix C of the concept.) Used by `tournament.dart`, `ai_duel.dart` and `determinism_check.dart`; with
/// neither option the tools do exactly what they did.
class SeededResearch {
  /// The technologies that [seed] adds to every player.
  final Set<String> techs;

  /// What the options asked for, in a few words (printed by the tools).
  final String description;

  const SeededResearch._(this.techs, this.description);

  /// The seed of the options in [args], or null when there is neither `--start-era` nor `--tech`. Throws a [FormatException]
  /// for an era out of range or a technology that does not exist, so a tool fails before its first game.
  static SeededResearch? fromArgs(List<String> args, {TechTree tree = TechTree.standard}) {
    String? opt(String name) {
      final i = args.indexOf('--$name');
      return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
    }

    final era = opt('start-era'), ids = opt('tech');
    if (era == null && ids == null) return null;
    final techs = <String>{};
    final parts = <String>[];
    if (era != null) {
      final n = int.tryParse(era);
      if (n == null || n < 1 || n > tree.maxEra) {
        throw FormatException('--start-era wants a number from 1 to ${tree.maxEra}, got "$era"');
      }
      techs.addAll(EraPresets.techsFor(n, tree: tree));
      parts.add('start era $n');
    }
    if (ids != null) {
      final wanted = ids.split(',').where((s) => s.isNotEmpty).toList();
      for (final id in wanted) {
        if (tree.byId(id) == null) throw FormatException('--tech: no technology "$id"');
      }
      techs.addAll(closureOf(wanted, tree: tree));
      parts.add('technologies ${wanted.join(',')}');
    }
    return SeededResearch._(techs, parts.join(', '));
  }

  /// [ids] and everything they require, directly or not.
  static Set<String> closureOf(Iterable<String> ids, {TechTree tree = TechTree.standard}) {
    final out = <String>{};
    void walk(String id) {
      if (!out.add(id)) return;
      for (final r in tree.byId(id)?.requires ?? const <String>[]) {
        walk(r);
      }
    }

    ids.forEach(walk);
    return out;
  }

  /// [state] with [techs] added to the completed technologies of every player still in the game; what is running and the
  /// mastery stay as they are. The same object when nobody lacks one.
  GameState seed(GameState state) {
    Map<String, PlayerResearch>? research;
    for (final id in state.activePlayerIds) {
      final r = state.researchOf(id);
      if (r.completed.containsAll(techs)) continue;
      research ??= {...state.research};
      research[id] = r.copyWith(completed: {...r.completed, ...techs});
    }
    return research == null ? state : state.copyWith(research: research);
  }
}
