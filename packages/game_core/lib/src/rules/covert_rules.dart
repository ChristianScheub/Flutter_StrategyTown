import 'air/air_bases.dart';
import 'air/air_defence.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'diplomacy_rules.dart';
import 'fog_of_war.dart';
import 'stealth_rules.dart';
import 'territory.dart';
import 'territory_expulsion.dart';
import 'territory_rules.dart';

/// The consequences of a covert crossing (arsenal concept 6.2.3, D-23 of that document, ADR-009): what happens to a stealth unit that stands
/// on, or went across, land that is closed to its owner. The crossing itself is a move with the flag `MoveUnit.covert`; whether the land
/// owner's side **detects** the unit decides only the consequences, never which land is closed.
///
///  * [settle], called by `DiplomacyRules.endOfRound` between the deals and the expulsion of ordinary units: each stealth unit that stands
///    on land closed to its owner (an *intruder*) that the land owner's side found (or that is exposed) is moved out through
///    [TerritoryExpulsion.expel], and is an incident of its owner against the land owner. An intruder that nobody found
///    stays, with no incident and no expulsion: a covert unit may stay as long as nobody finds it. The overstay of a right of passage is
///    not this function's business (the unit came in by right and `TerritoryExpulsion.settle` moves it out like any ship).
///  * [checkPath], called by `MovementRules.moveUnit` after a covert move that crossed closed land and ended outside it (the round-end check
///    would not see it): the incident is recorded there when the land owner's side would have found the unit on the way.
///
/// One incident per directed pair of players (actor, victim) in [IncidentKind.covertWindow] rounds, so a squadron costs one incident.
abstract final class CovertRules {
  /// The stealth units of [state] on land closed to their owner that the land owner's side found are moved out; returns the new state, the
  /// incidents and the ids of the units that were moved. [passageEnded] are the pairs (`Diplomacy.key`) whose
  /// right of passage ran out in this round: their stealth units are left to `TerritoryExpulsion.settle`.
  static (GameState, List<Incident>, Set<String>) settle(GameState state, Set<String> passageEnded) {
    if (!StealthRules.anyStealth(state.units)) return (state, const [], const {});
    final overPatrols = _patrolCentres(state, passageEnded);
    final land = Territory.of(state);
    if (land.owners.isEmpty) return (state, overPatrols, const {});
    final closedFor = <String, ClosedLand>{};
    final found = <String>[];
    final pairs = <(String, String, IncidentKind)>{};
    for (final u in state.units) {
      // A parked aircraft is no intruder: it is where its base is.
      if (u.spec.stealth == null || (AirBases.isBased(u) && AirBases.hasBaseAt(state, u.ownerID, u.position))) continue;
      final closed = closedFor[u.ownerID] ??= TerritoryRules.closedLand(state, u.ownerID);
      if (!closed.closedAt(u.position.x, u.position.y)) continue;
      final owner = land.ownerIdAt(u.position.x, u.position.y)!;
      if (passageEnded.contains(Diplomacy.key(u.ownerID, owner))) continue;
      // Found by the land owner's side (or exposed: every side sees it): not concealed from it.
      if (StealthRules.concealedFrom(state, Vision.sideOf(state, owner)).contains(u.id)) continue;
      found.add(u.id);
      pairs.add((u.ownerID, owner, u.type == UnitType.spy ? IncidentKind.espionage : IncidentKind.covertIntrusion));
    }
    if (found.isEmpty) return (state, overPatrols, const {});
    final (moved, report) = TerritoryExpulsion.expel(state, found);
    final incidents = <Incident>[
      for (final (actor, victim, kind) in pairs)
        if (!DiplomacyRules.covertRecent(state, actor, victim, kind: kind)) Incident(kind, actor, victim, state.turn),
      for (final i in overPatrols)
        if (!pairs.contains((i.actor, i.victim, i.kind))) i,
    ];
    return (moved, incidents, {for (final e in report) e.unitId});
  }

  /// The incidents of the stealth aircraft found at the centre of their patrol over closed land. They stay: a based
  /// aircraft is not expelled.
  static List<Incident> _patrolCentres(GameState state, Set<String> passageEnded) {
    final pairs = <(String, String)>{};
    for (final patrol in state.patrols) {
      final unit = GameState.unitById(state.units, patrol.unitId);
      if (unit == null || unit.spec.stealth == null) continue;
      final at = patrol.centre;
      if (!TerritoryRules.isClosedAt(state, unit.ownerID, at)) continue;
      final owner = Territory.of(state).ownerAt(at);
      if (owner == null || passageEnded.contains(Diplomacy.key(unit.ownerID, owner))) continue;
      if (AirDefence.sees(state, owner, unit, at)) pairs.add((unit.ownerID, owner));
    }
    return [
      for (final (actor, victim) in pairs)
        if (!DiplomacyRules.covertRecent(state, actor, victim)) Incident(IncidentKind.covertIntrusion, actor, victim, state.turn),
    ];
  }

  /// [state] with the incident of a covert move that crossed closed land, when the move ended outside it and the land owner's side would have
  /// found [unit] on a tile of [path] (`StealthRules.seenOnPath`); the same state otherwise. A unit that **ended** its move on closed land is not
  /// recorded here: [settle] judges it once, at the end of the round.
  static GameState checkPath(GameState state, Unit unit, List<Position> path) {
    if (unit.spec.stealth == null || path.isEmpty) return state;
    final closed = TerritoryRules.closedLand(state, unit.ownerID);
    if (closed.isEmpty) return state;
    final end = path.last;
    if (closed.closedAt(end.x, end.y)) return state;
    final land = Territory.of(state);
    // Whose land the unit crossed and was found on: each owner on the way is judged for its own tiles.
    var next = state;
    final done = <String>{};
    for (final p in path) {
      if (!closed.closedAt(p.x, p.y)) continue;
      final owner = land.ownerIdAt(p.x, p.y);
      if (owner == null || !done.add(owner)) continue;
      if (StealthRules.seenOnPath(state, unit, [for (final q in path) if (land.ownerIdAt(q.x, q.y) == owner) q])) {
        next = DiplomacyRules.recordCovertIntrusion(next, unit.ownerID, owner,
            kind: unit.type == UnitType.spy ? IncidentKind.espionage : IncidentKind.covertIntrusion);
      }
    }
    return next;
  }
}
