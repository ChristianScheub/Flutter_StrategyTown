import '../../rules/movement_rules.dart';
import 'dart:math';

import '../../models/game/game_events.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/event_rules.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_view.dart';

/// Random events: a ruin of its own holds a technology for whoever of its
/// units steps on it first. Every player is told that one appeared, not
/// where: it lies [EventRules.ruinMin] to [EventRules.ruinMax] tiles from the
/// capital, out of sight, until a unit sees it. One light fighter goes to a
/// ruin it knows of, or else walks round the ring where ruins lie.
class RuinModule {
  final AgentSession s;
  final AiMemory mem;

  RuinModule(this.s, this.mem);

  /// Points on the ring the seeker walks to, one after the other.
  static const int ringPoints = 8;

  /// A point counts as reached this close.
  static const int reached = 3;

  String get me => s.playerId;

  void run() {
    final real = s.real;
    final mine = [
      for (final site in real.events.sites)
        if (site.player == me && site.kind == EventKind.find) site,
    ];
    if (mine.isEmpty) {
      mem.ruinSeeker = null;
      return;
    }
    final home = EventRules.homeCity(real, me);
    if (home == null) return;
    final seeker = _seeker(home.position);
    if (seeker == null || !seeker.canAct) return;
    final known = {
      for (final site in EventRules.visibleSites(real, me))
        if (site.kind == EventKind.find) Position(x: site.x, y: site.y),
    };
    // The nearest ruin the seeker can walk to (one in land that is closed to it, behind a border, is none for now).
    final reachable = [
      for (final p in known)
        if (PathFinder.path(s.state, seeker, p) != null) p,
    ];
    Position target;
    if (reachable.isNotEmpty) {
      target = reachable.reduce((a, b) =>
          a.manhattanDistance(seeker.position) <= b.manhattanDistance(seeker.position) ? a : b);
    } else {
      target = _ringPoint(home.position, mem.ruinLeg);
      if (target.manhattanDistance(seeker.position) <= reached) {
        mem.ruinLeg++;
        target = _ringPoint(home.position, mem.ruinLeg);
      }
    }
    final route = PathFinder.path(s.state, seeker, target);
    if (route == null || route.isEmpty) {
      if (reachable.isEmpty) mem.ruinLeg++; // that point cannot be reached: the next one
      return;
    }
    final steps = min(route.length, MovementRules.reachBudget(s.state, seeker));
    if (steps > 0) s.move(seeker.id, route[steps - 1]);
  }

  /// A point of the ring halfway between the nearest and the farthest ruin.
  Position _ringPoint(Position home, int leg) {
    final r = (EventRules.ruinMin + EventRules.ruinMax) ~/ 2;
    final a = 2 * pi * (leg % ringPoints) / ringPoints;
    // Manhattan ring: scale the direction so that |dx| + |dy| = r.
    final cx = cos(a), cy = sin(a);
    final k = r / (cx.abs() + cy.abs());
    return Position(x: home.x + (cx * k).round(), y: home.y + (cy * k).round());
  }

  /// The seeker it sent before, or the lightest fighter on land.
  Unit? _seeker(Position home) {
    final kept = mem.ruinSeeker == null ? null : GameState.unitById(s.state.units, mem.ruinSeeker!);
    if (kept != null) return kept;
    final v = AiView(s.state, me);
    Unit? best;
    for (final u in v.army) {
      if (u.isNaval || u.type == UnitType.commander || s.state.isEmbarked(u.id)) continue;
      if (best == null || AiView.strengthOf(u) < AiView.strengthOf(best)) best = u;
    }
    mem.ruinSeeker = best?.id;
    mem.ruinLeg = 0;
    return best;
  }
}
