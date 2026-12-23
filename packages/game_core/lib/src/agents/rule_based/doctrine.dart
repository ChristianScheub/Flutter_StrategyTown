import '../../rules/army_strengths.dart';
import 'ai_memory.dart';
import 'ai_profile.dart';
import '../../rules/era_rules.dart';
import 'ai_view.dart';
import 'strategy_knobs.dart';

/// A way of playing: the dials of [StrategyKnobs] set for a purpose. A player
/// that uses doctrines (Medium) picks one from what it sees and changes it when
/// the game turns.
enum Doctrine {
  /// Balanced: the dials as the rules always did.
  balanced('Balanced', StrategyKnobs.neutral),

  /// Early, hard, with close combat: for a near neighbour.
  rusher('Rusher', StrategyKnobs.rusher),

  /// Holds, builds towers and siege weapons, takes pacts: when weak.
  turtle('Turtle', StrategyKnobs.turtle),

  /// Many cities, a smaller army, pacts: room to grow.
  boomer('Boomer', StrategyKnobs.boomer),

  /// Research toward ships and aircraft and use them: a tech lead.
  skyAndSea('Sky and sea', StrategyKnobs.skyAndSea),

  /// Fast strikes at the weakest neighbour, wherever it is.
  raider('Raider', StrategyKnobs.raider);

  final String label;
  final StrategyKnobs knobs;
  const Doctrine(this.label, this.knobs);
}

/// Chooses doctrines for a player from the game, by simple readable rules.
class DoctrineChooser {
  DoctrineChooser._();

  /// How often the choice is looked at again.
  static const int every = 10;

  /// How much stronger an enemy at war must be before a boomer (improved logic) arms.
  static const double warFooting = 1.1;

  /// The doctrine for [me] in [v] now. [previous] is what it played before (null at the start).
  /// [improved]: the improved logic of Medium (see [warFooting]).
  static Doctrine choose(AiView v, AiMemory mem, Doctrine? previous, {bool improved = false}) {
    final turn = v.turn;
    final enemies = v.opponentsAndNeutrals;
    if (enemies.isEmpty || v.myCities.isEmpty) return previous ?? Doctrine.balanced;
    // [AiView.strengthOfPlayer] of every player from one pass over the units, not one per rival.
    final strengths = ArmyStrengths.of(v.state);
    double strengthOf(String o) => strengths[o] ?? 0.0;
    // Improved logic: a boomer at war with a stronger army stops booming.
    if (improved && AiExperiment.on('warFooting') && previous == Doctrine.boomer &&
        v.opponents.any((o) => strengthOf(o) > warFooting * v.armyPower)) {
      return Doctrine.balanced;
    }

    // Near the nearest rival city (in tiles between cities).
    var gap = 1 << 30;
    for (final o in enemies) {
      final d = v.cityDistanceTo(o);
      if (d != null && d < gap) gap = d;
    }
    final mine = v.armyPower;
    final strongest = enemies.map(strengthOf).fold(0.0, (a, b) => a > b ? a : b);

    // Under pressure: dig in.
    if (turn >= 40 && strongest > 1.6 * (mine + 10) && (previous == Doctrine.turtle || strongest > 2.2 * (mine + 10))) {
      return Doctrine.turtle;
    }
    // A clear edge: press it.
    if (turn >= 60 && mine > 1.6 * (strongest + 10) && gap < 60) {
      return previous == Doctrine.raider ? Doctrine.raider : Doctrine.rusher;
    }
    // A tech lead with room around: use the sea and the sky.
    final techs = v.state.researchOf(v.me).completed.length;
    if (techs >= EraRules.skyAndSeaTechs && v.myCities.length >= 5 && previous != Doctrine.rusher) {
      return Doctrine.skyAndSea;
    }
    // Start: by the surroundings.
    if (previous == null || turn < 30) {
      if (enemies.length >= 3 || gap > 50) return Doctrine.boomer;
      if (gap < 28) return Doctrine.rusher;
      // Otherwise by a stable pick from the player's name (so players differ).
      const mix = [Doctrine.turtle, Doctrine.raider, Doctrine.boomer, Doctrine.balanced];
      return mix[v.me.codeUnits.fold(0, (a, c) => a + c) % mix.length];
    }
    return previous;
  }
}
