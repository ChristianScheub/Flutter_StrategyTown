import '../rules/movement_rules.dart';
import '../models/game/game_state.dart';
import 'dart:math';

import '../commands/game_command.dart';
import '../models/game/diplomacy.dart';
import '../models/map/position.dart';
import '../rules/path_finder.dart';
import 'agent_session.dart';
import 'player_agent.dart';
import 'rule_based/ai_view.dart';

/// An opponent that does not behave like our own AI: it plays like the agent it
/// wraps, but now and then does what a person or a language model might: declares
/// war out of the blue, offers peace, pacts or alliances at random, answers offers
/// without thinking, sends its army on a sudden raid, or moves a unit somewhere for
/// no good reason. Test opponents (and training opponents of a neural network)
/// should not all think alike, or the network only learns to beat one style.
///
/// [noise] scales how often this happens (1 is the usual strength).
class ErraticAgent implements PlayerAgent {
  final PlayerAgent inner;
  final Random rng;
  final double noise;

  /// Rounds left of the current raid, and on whom.
  int raidLeft = 0;
  String? raidOn;

  ErraticAgent(this.inner, this.rng, this.noise);

  bool _chance(double p) => rng.nextDouble() < p * noise;

  @override
  void playTurn(AgentSession s) {
    final me = s.playerId;
    final others = [for (final id in s.state.activePlayerIds) if (id != me) id];
    if (others.isNotEmpty && s.state.turn >= 15) {
      final other = others[rng.nextInt(others.length)];
      // Diplomacy on a whim.
      if (_chance(0.03)) s.issue(DeclareWar(me, other));
      if (_chance(0.04)) {
        s.issue(Propose(me, other, const [ProposalKind.peace, ProposalKind.pact, ProposalKind.alliance][rng.nextInt(3)]));
      }
      // Answers an offer at random instead of thinking about it.
      for (final p in s.state.diplomacy.proposals.where((p) => p.to == me).toList()) {
        if (_chance(0.3)) s.issue(Respond(me, p.from, rng.nextBool()));
      }
      // A sudden raid with the whole army.
      if (raidLeft == 0 && s.state.turn >= 25 && _chance(0.02)) {
        raidOn = other;
        raidLeft = 8 + rng.nextInt(12);
        s.issue(DeclareWar(me, other));
      }
    }
    inner.playTurn(s);
    final v = AiView(s.state, me);
    if (raidLeft > 0) {
      raidLeft--;
      final target = raidOn == null ? null : v.citiesOf(raidOn!).firstOrNull;
      if (target != null) {
        for (final u in v.army) {
          final unit = GameState.unitById(s.state.units, u.id);
          if (unit == null || !unit.canAct) continue;
          final path = PathFinder.path(s.state, unit, target.position);
          if (path == null || path.isEmpty) continue;
          final steps = min(path.length, MovementRules.reachBudget(s.state, unit));
          s.move(unit.id, path[steps - 1]);
          if (s.state.units.any((x) => x.id == unit.id)) s.attack(unit.id, target.position);
        }
      }
    }
    // Sloppy moves: a few units step somewhere at random.
    for (final u in v.army) {
      if (!_chance(0.05)) continue;
      final unit = GameState.unitById(s.state.units, u.id);
      if (unit == null || !unit.canAct) continue;
      final d = [(1, 0), (-1, 0), (0, 1), (0, -1)][rng.nextInt(4)];
      s.move(unit.id, Position(x: unit.position.x + d.$1, y: unit.position.y + d.$2));
    }
  }
}
