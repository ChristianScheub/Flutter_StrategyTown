import '../models/same_entry.dart';
import '../agents/rule_based/ai_view.dart';
import '../models/game/game_state.dart';
import '../models/research/player_research.dart';
import '../models/units/unit.dart';

/// The strength of every player's army ([AiView.powerOf] of its fighters,
/// commanders left out, added up in the order of the list of units), as the
/// diplomacy asks for it.
///
/// A command changes a few units, mostly their place only, so a new list is
/// followed from the last one: a player's sum is added up again only when one
/// of its fighters came, went or has another power, or its research changed.
class ArmyStrengths {
  ArmyStrengths._();

  /// The sums for [state], to be read only; a player without fighters has no
  /// entry.
  static Map<String, double> of(GameState state) {
    final units = state.units;
    final last = _last;
    if (last != null && identical(last.units, units) && identical(last.research, state.research)) return last.sums;
    final sums = (last == null ? null : _follow(last, state)) ?? _sum(state, null, {});
    _last = _Sums(units, state.research, sums);
    return sums;
  }

  static _Sums? _last;

  static bool _counts(Unit u) => u.isCombatUnit && u.type != UnitType.commander;

  /// Adds up the fighters of [owners] (null: of everybody) into [into].
  static Map<String, double> _sum(GameState state, Set<String>? owners, Map<String, double> into) {
    final units = state.units;
    // The units of one player mostly stand together in the list: its sum is kept at hand and written back when another
    // player's unit comes (the same additions in the same order).
    String? owner;
    var sum = 0.0;
    var wanted = false, any = false;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (!identical(u.ownerID, owner)) {
        if (any) into[owner!] = sum;
        final next = owner = u.ownerID;
        wanted = owners == null || owners.contains(next);
        final before = wanted ? into[next] : null;
        any = before != null;
        sum = before ?? 0.0;
      }
      if (wanted && _counts(u)) {
        sum = sum + AiView.powerOf(state, u);
        any = true;
      }
    }
    if (any) into[owner!] = sum;
    return into;
  }

  /// The sums for [state] from those of [last], or null when the lists differ
  /// by more than replaced units and one unit that came or went.
  static Map<String, double>? _follow(_Sums last, GameState state) {
    final before = last.units, now = state.units;
    final longer = now.length - before.length;
    if (longer < -1 || longer > 1) return null;
    final changed = <String>{};
    // The powers read the research of their owner.
    if (!identical(last.research, state.research)) {
      for (final owner in {...last.research.keys, ...state.research.keys}) {
        if (!identical(last.research[owner], state.research[owner])) changed.add(owner);
      }
    }
    var j = 0; // the place in [before]
    var skipped = false;
    for (var i = 0; i < now.length; i++, j++) {
      var b = j < before.length ? before[j] : null;
      final n = now[i];
      if (sameEntry(b, n)) continue;
      // The unit that went: passed over once.
      if (longer < 0 && !skipped && b != null && j + 1 < before.length && sameEntry(before[j + 1], n)) {
        skipped = true;
        if (_counts(b)) changed.add(b.ownerID);
        j++;
        continue;
      }
      if (b == null) {
        // The unit that came, at the end.
        if (_counts(n)) changed.add(n.ownerID);
        continue;
      }
      if (b.ownerID != n.ownerID) return null; // the order of a sum may differ: add up anew
      final counted = _counts(b);
      if (counted != _counts(n)) {
        changed.add(n.ownerID);
      } else if (counted && !changed.contains(n.ownerID) && (b.type != n.type || !identical(b.combatCapability, n.combatCapability))) {
        changed.add(n.ownerID);
      }
    }
    // A unit that went from the end.
    if (longer < 0 && !skipped) {
      final gone = before[before.length - 1];
      if (_counts(gone)) changed.add(gone.ownerID);
    }
    if (changed.isEmpty) return last.sums;
    final sums = {...last.sums}..removeWhere((owner, _) => changed.contains(owner));
    return _sum(state, changed, sums);
  }
}

final class _Sums {
  final List<Unit> units;
  final Map<String, PlayerResearch> research;
  final Map<String, double> sums;
  _Sums(this.units, this.research, this.sums);
}
