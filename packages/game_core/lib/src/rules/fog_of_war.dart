import '../models/units/unit_spec.dart';
import 'air/air_patrols.dart';
import 'air/air_report.dart';
import '../models/same_entry.dart';
import 'dart:typed_data';

import '../commands/game_command.dart';
import '../models/buildings/building.dart';
import '../models/game/fog_memory.dart';
import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/id_table.dart';
import '../models/list_changes.dart';
import '../models/units/unit.dart';
import 'combat_rules.dart';
import 'rule_helpers.dart';
import 'stealth_rules.dart';

/// What one player sees now in a game with fog of war: everything within
/// [sight] tiles of its own and its allies' units and buildings (scout planes
/// see farther). Answers by looking only at the eyes near the tile asked.
class Vision {
  /// How far every unit and building sees (as the computer players always did).
  static const int sight = 12;

  /// How far everything sees in [state]: [sight], or half of it in a fog (an
  /// event). Changes only from one round to the next.
  static int sightOf(GameState state) {
    if (state.events.effects.isEmpty) return sight;
    for (final e in state.events.effects) {
      if (e.kind == EventKind.fog && e.runsIn(state.turn)) return e.value;
    }
    return sight;
  }

  /// The reach this view was made with (see [sightOf]).
  final int _range;
  final bool _reveal;

  /// The tiles eyes stand on, by cell of [sight] tiles (a cell also counts how
  /// many eyes stand on each of its tiles).
  final _EyeCells _cells;
  final List<(Position, int)> _far;

  Vision._(this._cells, this._far, this._range, this._reveal);

  /// The cell an eye was added to last (buildings of a city follow each other).
  _Eyes? _lastEyes;
  int _lastCellX = 0, _lastCellY = 0;

  /// A box around every eye of [_cells] there has been (it only grows: a tile
  /// farther than [_range] from it is in reach of none of them). Most tiles a
  /// look asks about lie outside it.
  int _minX = 1 << 30, _maxX = -(1 << 30), _minY = 1 << 30, _maxY = -(1 << 30);

  /// The players who share what they see with [player]: itself and its
  /// allies, and those it has a deal to share sight with.
  static Set<String> sideOf(GameState state, String player) {
    // Asked after every command about the same player of the same alliances
    // (the diplomacy of a state never changes): the last answer is kept, and
    // shared (nobody changes it).
    final diplomacy = state.diplomacy;
    final kept = _sideKept;
    if (kept != null &&
        identical(diplomacy, _sideDiplomacy) &&
        identical(player, _sidePlayer) &&
        state.turn == _sideTurn) {
      return kept;
    }
    final side = {
      player,
      ...diplomacy.alliesOf(player),
      if (diplomacy.deals.isNotEmpty) ...diplomacy.sightPartnersOf(player, state.turn),
    };
    _sideDiplomacy = diplomacy;
    _sidePlayer = player;
    _sideTurn = state.turn;
    return _sideKept = side;
  }

  static Set<String>? _sideKept;
  static Object? _sideDiplomacy;
  static String? _sidePlayer;
  static int _sideTurn = 0;

  /// AGI I grants continuous live sight through the usual sight-sharing side.
  /// Derived from current research so losing the technology revokes it.
  static bool agiSight(GameState state, String player) =>
      _anyHasAgi(state) && sideHasAgi(state, sideOf(state, player));

  /// Whether anybody at all has AGI I, kept for the research it was found in (never changed): asked at every look at
  /// what a player sees, and until late in a game nobody has it, so no side needs to be put together.
  static bool _anyHasAgi(GameState state) {
    final research = state.research;
    if (!identical(research, _agiAsked)) {
      _agiAnswer = research.values.any((r) => r.completed.contains('agi_1'));
      _agiAsked = research;
    }
    return _agiAnswer;
  }

  static Object? _agiAsked;
  static bool _agiAnswer = false;

  static bool sideHasAgi(GameState state, Set<String> side) {
    for (final id in side) {
      if (state.research[id]?.completed.contains('agi_1') == true) return true;
    }
    return false;
  }

  /// The space centre's reveal is personal and does not change ordinary sight.
  static bool spaceReveal(GameState state, String player) =>
      state.fogOfWar && state.turn % 20 == 0 && _spaceCentreOwners(state.buildings).contains(player);

  /// Who has a space centre in [buildings], kept for the list it was found in (a state's list never changes): asked
  /// after every command in those rounds.
  static Set<String> _spaceCentreOwners(List<Building> buildings) => _spaceCentres[buildings] ??= {
        for (final b in buildings)
          if (b.type == BuildingType.spaceCentre) b.ownerID,
      };

  static final Expando<Set<String>> _spaceCentres = Expando();

  factory Vision.of(GameState state, String player, {bool reveal = false}) {
    final side = sideOf(state, player);
    final range = sightOf(state);
    final vision = Vision._(_EyeCells(), [], range, sideHasAgi(state, side) || (reveal && spaceReveal(state, player)));
    // Buildings of one owner follow each other (mostly one string): the side is asked once for a run of them.
    String? owner;
    var ours = false;
    // (By index: an iterator costs more than the question, for every building
    // and unit of the game.)
    final buildings = state.buildings;
    for (var i = 0, n = buildings.length; i < n; i++) {
      final b = buildings[i];
      if (!identical(b.ownerID, owner)) ours = side.contains(owner = b.ownerID);
      if (ours) vision._add(b.position);
    }
    vision._addUnits(state, side);
    vision._addReveals(state, side);
    return vision;
  }

  /// How far beyond the normal sight [unit] sees. A parked aircraft sees only as far as its base.
  static int farSight(GameState state, Unit unit) =>
      unit.spec.vision > 0 && !AirPatrols.grounded(state, unit) ? unit.spec.vision : 0;

  /// What the scouting flights of [side] uncovered.
  void _addReveals(GameState state, Set<String> side) {
    for (final r in state.reveals) {
      if (side.contains(r.playerId)) _far.add((r.centre, r.radius));
    }
  }

  /// The eyes of the units of [side] (units of one owner mostly follow each
  /// other: the side is asked once for a run of them).
  void _addUnits(GameState state, Set<String> side) {
    final units = AirPatrols.deployed(state).units;
    String? owner;
    var ours = false;
    for (var i = 0, n = units.length; i < n; i++) {
      final u = units[i];
      if (!identical(u.ownerID, owner)) ours = side.contains(owner = u.ownerID);
      if (!ours) continue;
      _add(u.position);
      final far = farSight(state, u);
      if (far > 0) _far.add((u.position, _range + far));
    }
  }

  /// [Vision.of] with `reveal` for the end of a round, where every player is
  /// looked at on the same buildings: [owned] holds their places by owner, so
  /// that only the side's are gone through. Which tiles are seen does not
  /// depend on the order the eyes are added in.
  factory Vision._ofOwned(GameState state, String player, Map<String, List<Position>> owned) {
    final side = sideOf(state, player);
    final range = sightOf(state);
    final vision = Vision._(_EyeCells(), [], range, sideHasAgi(state, side) || spaceReveal(state, player));
    for (final id in side) {
      final places = owned[id];
      if (places == null) continue;
      for (var i = 0; i < places.length; i++) {
        vision._add(places[i]);
      }
    }
    vision._addUnits(state, side);
    vision._addReveals(state, side);
    return vision;
  }

  // floor(v / sight) in whole numbers (a division in floating point was a large part of every look)
  static int _cell(int v) => v >= 0 ? v ~/ sight : -((-v + sight - 1) ~/ sight);
  /// The place of the tile (x, y) among those of its cell (cx, cy).
  static int _tile(int x, int y, int cx, int cy) => (x - cx * sight) * sight + (y - cy * sight);

  void _add(Position p) {
    final x = p.x, y = p.y;
    final cx = _cell(x), cy = _cell(y);
    var eyes = _lastEyes;
    if (eyes == null || cx != _lastCellX || cy != _lastCellY) {
      eyes = _lastEyes = _cells.ensure(cx, cy);
      _lastCellX = cx;
      _lastCellY = cy;
    }
    final k = _tile(x, y, cx, cy);
    if (eyes.onTile[k]++ != 0) return;
    eyes.add(x, y);
    if (x < _minX) _minX = x;
    if (x > _maxX) _maxX = x;
    if (y < _minY) _minY = y;
    if (y > _maxY) _maxY = y;
  }

  void _remove(Position p) {
    final x = p.x, y = p.y;
    final cx = _cell(x), cy = _cell(y);
    final eyes = _cells.at(cx, cy);
    if (eyes == null) return;
    final k = _tile(x, y, cx, cy);
    final n = eyes.onTile[k];
    if (n == 0) return;
    eyes.onTile[k] = n - 1;
    if (n == 1) eyes.remove(x, y);
  }

  /// A unit of the side that sees [far] beyond the normal sight came to [at].
  void _open(Position at, int far) {
    _add(at);
    if (far > 0) _far.add((at, _range + far));
  }

  /// Such a unit left [at]; false when it had no such far eye there.
  bool _close(Position at, int far) {
    _remove(at);
    return far == 0 || _removeFar(at, _range + far);
  }

  /// A far eye of reach [reach] on [at] closed (a scout plane or a scouting
  /// flight of the side is gone); false when there is no such eye.
  bool _removeFar(Position at, int reach) {
    for (var i = 0; i < _far.length; i++) {
      final (e, r) = _far[i];
      if (r == reach && e == at) {
        _far.removeAt(i);
        return true;
      }
    }
    return false;
  }

  /// Whether a tile of the box from (x0, y0) to (x1, y1) may be in sight: false only when none is.
  bool seesInto(int x0, int y0, int x1, int y1) {
    if (_reveal) return true;
    final range = _range;
    if (x1 >= _minX - range && x0 <= _maxX + range && y1 >= _minY - range && y0 <= _maxY + range) {
      final cx1 = _cell(x1 + range), cy0 = _cell(y0 - range), cy1 = _cell(y1 + range);
      for (var cx = _cell(x0 - range); cx <= cx1; cx++) {
        for (var cy = cy0; cy <= cy1; cy++) {
          final eyes = _cells.at(cx, cy);
          if (eyes == null) continue;
          final exs = eyes.xs, eys = eyes.ys;
          for (var j = 0, count = eyes.n; j < count; j++) {
            final x = exs[j], y = eys[j];
            if ((x < x0 ? x0 - x : (x > x1 ? x - x1 : 0)) + (y < y0 ? y0 - y : (y > y1 ? y - y1 : 0)) <= range) return true;
          }
        }
      }
    }
    final far = _far;
    for (var j = 0, count = far.length; j < count; j++) {
      final (e, r) = far[j];
      final x = e.x, y = e.y;
      if ((x < x0 ? x0 - x : (x > x1 ? x - x1 : 0)) + (y < y0 ? y0 - y : (y > y1 ? y - y1 : 0)) <= r) return true;
    }
    return false;
  }

  /// Whether [p] is in sight.
  bool sees(Position p) {
    if (_reveal) return true;
    final px = p.x, py = p.y, range = _range;
    if (px >= _minX - range && px <= _maxX + range && py >= _minY - range && py <= _maxY + range) {
      // Only the cells the diamond of [range] around [p] touches can hold an
      // eye in reach: those of the box around it, and of those only the cells
      // whose nearest tile is within reach (the corners of the 3 by 3 are
      // often not). The answer does not depend on the order they are looked at in.
      final x1 = _cell(px + range), y0 = _cell(py - range), y1 = _cell(py + range);
      for (var cx = _cell(px - range); cx <= x1; cx++) {
        final lo = cx * sight;
        final gx = px < lo ? lo - px : (px > lo + sight - 1 ? px - (lo + sight - 1) : 0);
        for (var cy = y0; cy <= y1; cy++) {
          final ylo = cy * sight;
          final gy = py < ylo ? ylo - py : (py > ylo + sight - 1 ? py - (ylo + sight - 1) : 0);
          if (gx + gy > range) continue;
          final eyes = _cells.at(cx, cy);
          if (eyes == null) continue;
          final exs = eyes.xs, eys = eyes.ys;
          for (var j = 0, count = eyes.n; j < count; j++) {
            if ((exs[j] - px).abs() + (eys[j] - py).abs() <= range) return true;
          }
        }
      }
    }
    final far = _far;
    for (var j = 0, count = far.length; j < count; j++) {
      final (e, r) = far[j];
      if (e.manhattanDistance(p) <= r) return true;
    }
    return false;
  }
}

/// The game as one player knows it. Without fog of war that is the game
/// itself (the same object); with it, the others' units out of sight are left
/// out and their buildings out of sight are shown as last seen.
class Perception {
  Perception._();

  /// The work counters of the performance gate for the concealment layer (arsenal concept N-02 (1), N-02b), counted only while
  /// [measure] is on (a tool switches it on), so the normal path pays one boolean test: [perceptionScans] is the number of concealed
  /// sets worked out past the fast path (a game without a stealth unit never counts one), [concealTiles] the tiles those scans looked at.
  static bool measure = false;
  static int perceptionScans = 0, concealTiles = 0;

  static GameState of(GameState state, String player) {
    if (Vision.agiSight(state, player)) return state;
    if (!state.fogOfWar) return conceal(state, player, state);
    return conceal(state, player, _of(state, player, Vision.of(state, player, reveal: true), Vision.sideOf(state, player)));
  }

  /// The concealment layer (arsenal concept 6.2.2 rule 7, D-18): [base], which is [real] with fog of war off and what [_of] made of it with
  /// fog on, **without the units concealed from [player]'s side**, whether fog of war is on or off. When no unit on the map is concealed from
  /// the side it is [base] itself (the real state with fog off, the same fog state as before with fog on: the fast path, one scan of the
  /// unit list per new list). With fog off the filtered state also carries who is still in (`playersIn`, as the fog path does): elimination
  /// is public, and a rival whose only unit is a concealed submarine and who has no base must not read as eliminated on the perception.
  /// Everybody reads this one state: the UI, every agent through `PlayerSession.state`, and the tracker.
  static GameState conceal(GameState real, String player, GameState base, {Vision? sight}) =>
      _airView(real, player, _conceal(real, player, base), sight);

  /// [view] without what [player]'s side cannot know of the air war: the patrols of aircraft it does not see (and the
  /// base of one seen over its patrol only), the scouting of the others, the shots of what it does not know, and the
  /// flights it had no part in and saw nothing of.
  ///
  /// [sight] is [Vision.of] of [real] where the caller has it already.
  static GameState _airView(GameState real, String player, GameState view, Vision? sight) {
    final flights = view.events.airFlights;
    final missing = view.events.airNoBase;
    if (view.patrols.isEmpty && view.reveals.isEmpty && view.shotsUsed.isEmpty && flights.isEmpty && missing.isEmpty) return view;
    final side = Vision.sideOf(real, player);
    // Worked out only when an enemy patrols: the rest is told by what was seen when it happened.
    var vision = sight;
    bool sees(Position p) => !real.fogOfWar || (vision ??= Vision.of(real, player)).sees(p);
    // (Asked by id, one at a time: sets of every unit and building cost more than the whole rest of a look.)
    bool shown(String id) => GameState.unitById(view.units, id) != null;
    bool known(String id) => shown(id) || (_buildingIds[view.buildings] ??= {for (final b in view.buildings) b.id}).contains(id);
    final patrols = [for (final p in view.patrols) if (side.contains(p.ownerId) || shown(p.unitId)) p];
    // An enemy seen over its patrol, from a base out of sight, is handed over where it is seen.
    final moved = <String, Position>{
      for (final p in patrols)
        if (!side.contains(p.ownerId))
          if (GameState.unitById(view.units, p.unitId) case final u? when !sees(u.position)) u.id: p.centre,
    };
    return view.copyWith(
      units: moved.isEmpty
          ? null
          : [for (final u in view.units) if (moved[u.id] case final at?) u.copyWith(position: at) else u],
      patrols: patrols,
      reveals: [for (final r in view.reveals) if (side.contains(r.playerId)) r],
      shotsUsed: {for (final e in view.shotsUsed.entries) if (known(e.key)) e.key: e.value},
      events: flights.isEmpty && missing.isEmpty
          ? null
          : view.events.copyWith(airFlights: [
              for (final f in flights)
                if (_knownFlight(f, side, fog: real.fogOfWar) case final seen?) seen,
            ], airNoBase: [
              for (final a in missing)
                if (side.contains(a.owner)) a,
            ]),
    );
  }

  /// The ids of a list of buildings (made when first asked).
  static final Expando<Set<String>> _buildingIds = Expando();

  /// [flight] as [side] knows it: its own in full; one that shot at or was shot at by the side; else one of aircraft
  /// without a stealth whose base or target the side saw as it flew. An end out of sight is not told: the flight then
  /// starts or ends where the side saw or met it.
  static AirFlightRecord? _knownFlight(AirFlightRecord flight, Set<String> side, {required bool fog}) {
    // Who else saw a flight stays with the rules: no player is told.
    AirFlightRecord told(Position from, Position to, Iterable<AirHit> hits) => AirFlightRecord(
          round: flight.round,
          owner: flight.owner,
          order: flight.order,
          unitType: flight.unitType,
          count: flight.count,
          from: from,
          to: to,
          hits: [for (final h in hits) h.seenBy(const [])],
        );
    if (side.contains(flight.owner)) return told(flight.from, flight.to, flight.hits);
    bool involved(AirHit h) => side.contains(h.shooterOwner) || side.contains(h.targetOwner);
    bool saw(List<String> witnesses) => !fog || witnesses.any(side.contains);
    final sawFrom = saw(flight.sawFrom), sawTo = saw(flight.sawTo);
    final met = flight.hits.where(involved);
    final open = UnitSpecs.of(flight.unitType).stealth == null && (sawFrom || sawTo);
    if (met.isEmpty && !open) return null;
    final from = sawFrom ? flight.from : (sawTo ? flight.to : met.first.at);
    return told(from, sawTo ? flight.to : (met.isEmpty ? from : met.last.at), [
      for (final h in flight.hits)
        if (involved(h) || saw(h.witnesses)) h,
    ]);
  }

  static GameState _conceal(GameState real, String player, GameState base) {
    if (!StealthRules.anyStealth(real.units)) return base;
    final concealed = StealthRules.concealedFrom(real, Vision.sideOf(real, player));
    if (concealed.isEmpty) return base;
    final kept = _concealedKept[player];
    if (kept != null && identical(kept.real, real) && identical(kept.base, base) && identical(kept.concealed, concealed)) return kept.result;
    // The filtered list of a side is the same list while the base list and the concealed set are (the caches downstream, keyed by the
    // identity of a unit list, keep hitting).
    // Every command makes a new state and with it a new set of the concealed, mostly with the same ids in it.
    final List<Unit> units;
    final same = _concealedUnits[player];
    final sameHidden = same != null &&
        (identical(same.concealed, concealed) ||
            same.concealed.length == concealed.length && same.concealed.containsAll(concealed));
    if (sameHidden && identical(same.baseUnits, base.units)) {
      units = same.units;
    } else {
      final patched = sameHidden ? _patchedUnits(same, base.units) : null;
      units = patched ?? _withoutHidden(base.units, concealed);
      // A patched list keeps every id at its place: the hidden ones too.
      final hidden = patched != null ? same!.hidden : _placesHidden(base.units, concealed);
      _concealedUnits[player] = _ConcealedUnits(base.units, concealed, units, hidden);
    }
    final result = real.fogOfWar ? base.copyWith(units: units) : base.copyWith(units: units, playersIn: _playersIn(real));
    _concealedKept[player] = _ConcealedKept(real, base, concealed, result);
    return result;
  }

  /// The places in [units] of the ids in [concealed], ascending.
  static List<int> _placesHidden(List<Unit> units, Set<String> concealed) =>
      [for (final id in concealed) ...GameState.placesOf(units, id)]..sort();

  /// [units] without those of [concealed], in order: the hidden ones are few, so the runs between them are copied
  /// whole instead of asking every unit.
  static List<Unit> _withoutHidden(List<Unit> units, Set<String> concealed) {
    final hidden = _placesHidden(units, concealed);
    final out = units.sublist(0);
    if (hidden.isEmpty) return out;
    var at = hidden.first;
    for (var k = 0; k < hidden.length; k++) {
      final from = hidden[k] + 1;
      final to = k + 1 < hidden.length ? hidden[k + 1] : units.length;
      out.setRange(at, at + to - from, units, from);
      at += to - from;
    }
    out.length = at;
    return out;
  }

  /// The list of [last] with the units replaced that [units] replaced in the list it was made from (the same ids hidden),
  /// noted as such (see [ListChanges]) so that what follows the list looks at these only. Null when the lists differ in
  /// another way, or an entry became hidden or stopped being so.
  static List<Unit>? _patchedUnits(_ConcealedUnits last, List<Unit> units) {
    final changed = ListChanges.between(last.baseUnits, units);
    if (changed == null) return null;
    final hidden = last.hidden;
    final out = last.units.sublist(0);
    final places = <int>[];
    var before = 0; // hidden places before the entry at hand (both lists of places ascend)
    for (final i in changed) {
      final was = last.baseUnits[i], now = units[i];
      if (sameEntry(was, now)) continue;
      while (before < hidden.length && hidden[before] < i) {
        before++;
      }
      final isHidden = before < hidden.length && hidden[before] == i;
      if (was.id != now.id) return null;
      if (isHidden) continue;
      out[i - before] = now;
      places.add(i - before);
    }
    ListChanges.replaced(out, last.units, places);
    return out;
  }

  static final Map<String, _ConcealedKept> _concealedKept = {};
  static final Map<String, _ConcealedUnits> _concealedUnits = {};

  /// [of] with [vision] and [side] as [Vision.of] and [Vision.sideOf] give them.
  /// Where [unitPlaces] and [buildingPlaces] are given (all -1, as long as the
  /// state's lists), the place in the answer of every unit and of every building
  /// shown as it is now is written into them.
  static GameState _of(GameState state, String player, Vision vision, Set<String> side,
      [Int32List? unitPlaces, Int32List? buildingPlaces]) {
    // The answers by tile of this look (units stand in stacks, and the
    // buildings are asked about the same tiles), and by owner (a player's
    // strings are mostly one object).
    if (++_lookGen >= 0x3fffffff) {
      _lookStamp.fillRange(0, _lookStamp.length, 0);
      _lookGen = 1;
    }
    String? owner1, owner2;
    var side1 = false, side2 = false;
    bool onSide(String owner) {
      if (identical(owner, owner1)) return side1;
      if (identical(owner, owner2)) return side2;
      final answer = side.contains(owner);
      owner2 = owner1;
      side2 = side1;
      owner1 = owner;
      side1 = answer;
      return answer;
    }

    final allUnits = state.units;
    // Where they are for being seen: patrolling aircraft at their centres.
    final there = AirPatrols.deployed(state).units;
    final units = <Unit>[];
    for (var i = 0; i < allUnits.length; i++) {
      final u = allUnits[i];
      if (onSide(u.ownerID) || _seesAt(vision, there[i].position)) {
        unitPlaces?[i] = units.length;
        units.add(u);
      }
    }
    final allBuildings = state.buildings;
    final inSight = FogRules._inSight(allBuildings, vision, onSide, own: true);
    final buildings = <Building>[];
    for (var i = 0; i < allBuildings.length; i++) {
      if (inSight[i] != 0) {
        buildingPlaces?[i] = buildings.length;
        buildings.add(allBuildings[i]);
      }
    }
    // Each remembered building is once in the list (by id): only the shown
    // ones need to be looked for.
    final memory = remembered(state, player);
    final shown = IdTable(memory.isEmpty ? 0 : buildings.length);
    if (memory.isNotEmpty) {
      for (var i = 0; i < buildings.length; i++) {
        shown.put(buildings[i].id, 0);
      }
    }
    for (var i = 0; i < memory.length; i++) {
      final b = memory[i].building;
      // A tile in sight shows what stands there now.
      // (The id last: hashing it costs more than the other two questions.)
      if (onSide(b.ownerID) || _seesAt(vision, b.position) || shown.containsKey(b.id)) continue;
      buildings.add(b);
    }
    // Who is still in is known to all (the players list shows it): a player
    // out of sight is not taken for eliminated.
    return state.copyWith(units: units, buildings: buildings, playersIn: _playersIn(state));
  }

  static int _lookGen = 0;
  static final Int32List _lookStamp = Int32List(1024), _lookX = Int32List(1024), _lookY = Int32List(1024);
  static final Uint8List _lookValue = Uint8List(1024);

  /// [Vision.sees] for [p], the answer kept by tile for this look.
  static bool _seesAt(Vision vision, Position p) {
    final x = p.x, y = p.y;
    final slot = (x * 1009 + y) & 1023;
    if (_lookStamp[slot] == _lookGen && _lookX[slot] == x && _lookY[slot] == y) return _lookValue[slot] != 0;
    final answer = vision.sees(p);
    _lookStamp[slot] = _lookGen;
    _lookX[slot] = x;
    _lookY[slot] = y;
    _lookValue[slot] = answer ? 1 : 0;
    return answer;
  }

  static Set<String> _playersIn(GameState state) => {
        for (final id in state.playerManager.playerIds)
          if (!state.isEliminated(id)) id,
      };

  /// What [player] and its allies remember, each building once (the latest
  /// sighting), in the order of the building ids.
  static List<RememberedBuilding> remembered(GameState state, String player) {
    final side = Vision.sideOf(state, player);
    // The memories of the side only change when a new one is made: the list
    // worked out from the same ones is kept per player.
    final memories = <FogMemory>[
      for (final id in side) state.fogMemory[id] ?? FogMemory.empty,
    ];
    final kept = _rememberedKept[player];
    if (kept != null && identical(kept.side, side) && kept.sameMemories(memories)) return kept.result;
    var out = memories.first.buildings;
    if (memories.length > 1) {
      out = <String, RememberedBuilding>{};
      for (final memory in memories) {
        for (final e in memory.buildings.entries) {
          final had = out[e.key];
          if (had == null || e.value.round > had.round) out[e.key] = e.value;
        }
      }
    }
    // The ids in their order: those of the last answer are in order already
    // (the memory changes by a few buildings at a time), so only the new ones
    // are sorted and put in between.
    final was = kept?.ids ?? const <String>[];
    final held = kept?.held ?? <String>{};
    final fresh = <String>[
      for (final id in out.keys)
        if (!held.contains(id)) id,
    ]..sort();
    final ids = <String>[];
    final result = <RememberedBuilding>[];
    var next = 0;
    void take(String id, RememberedBuilding r) {
      ids.add(id);
      result.add(r);
    }

    for (var i = 0; i < was.length; i++) {
      final id = was[i];
      final r = out[id];
      if (r == null) {
        held.remove(id);
        continue;
      }
      while (next < fresh.length && fresh[next].compareTo(id) < 0) {
        take(fresh[next], out[fresh[next]]!);
        next++;
      }
      take(id, r);
    }
    for (; next < fresh.length; next++) {
      take(fresh[next], out[fresh[next]]!);
    }
    held.addAll(fresh);
    _rememberedKept[player] = _RememberedKept(side, memories, result, ids, held);
    return result;
  }

  static final Map<String, _RememberedKept> _rememberedKept = {};

  /// When [player] last saw building [id] (null: it sees it now or never did).
  static int? lastSeen(GameState state, String player, String id) {
    if (Vision.agiSight(state, player)) return null;
    for (final r in remembered(state, player)) {
      if (r.building.id == id) return r.round;
    }
    return null;
  }
}

/// The last [Perception.conceal] of a player and what it was made from.
final class _ConcealedKept {
  final GameState real, base, result;
  final Set<String> concealed;
  const _ConcealedKept(this.real, this.base, this.concealed, this.result);
}

/// The last filtered list of units of a player (the same list while the list it was made from and the concealed set are).
final class _ConcealedUnits {
  final List<Unit> baseUnits, units;
  final Set<String> concealed;
  const _ConcealedUnits(this.baseUnits, this.concealed, this.units, this.hidden);

  /// The places in [baseUnits] of the hidden ones, ascending.
  final List<int> hidden;
}

/// [Perception.of] for one player through a run of commands (a computer
/// player's turn). After a command that only changed a few units (a move, a
/// hit), it changes the same few entries of the known units and notes them
/// (`ListChanges`), so what is worked out from the lists is carried over;
/// whenever anything comes into sight or goes out of it, it starts anew.
class PerceptionTracker {
  final String player;

  PerceptionTracker(this.player);

  /// Tests: every answer is compared with [Perception.of].
  static bool check = false;

  /// Simulations: computer players that see the whole game even with fog of
  /// war (a strong opponent to measure the others against). Empty in play.
  static final Set<String> seesAll = {};

  GameState? _real;
  GameState? _known;
  Vision? _vision;

  /// For each unit of the game itself: its place in the known units (-1: not known).
  Int32List _place = Int32List(0);

  /// The places and tiles of the units of the game itself that are not of the
  /// side, by cell of 16 x 16 tiles. A follow looks at the units near the moves
  /// that are not of the side (only the side's units move in its turn, so these
  /// stand where they stood): it looks at the cells around the moves, not at
  /// every unit.
  final Map<int, _UnitCell> _unitCells = {};

  static int _cellKey(int x, int y) => (Position.floorShift(x, 4) + 4096) * 8192 + (Position.floorShift(y, 4) + 4096);

  /// How many of the known buildings are shown as they are now: they come
  /// first, the remembered ones follow.
  int _shownCount = 0;

  /// The side the last look was made with.
  Set<String> _shownSide = const {};

  /// For each building of the game itself: its place in the known buildings
  /// when it is shown as it is now (-1: not shown, or as remembered).
  List<int> _buildingPlace = const [];

  /// The known buildings of the others (not of the side) by cell: what a follow
  /// asks about is only what others have in sight. The game's buildings are
  /// asked through the cells every tracker shares ([FogRules._gameCells]), so
  /// that they are not grouped again for each player.
  final _BuildingCells _knownCells = _BuildingCells();

  /// The ids of the known buildings (made when first asked; a follow only
  /// replaces buildings by ones of the same id).
  Set<String>? _knownIds;

  /// The last game asked about and the answer: the same game (states never
  /// change) has the same answer, and a turn reads it again and again.
  GameState? _lastReal, _lastOut;

  GameState of(GameState real) {
    if (seesAll.contains(player)) return real;
    if (identical(real, _lastReal)) return _lastOut!;
    final out = _answer(real);
    _lastReal = real;
    return _lastOut = out;
  }

  GameState _answer(GameState real) {
    if (Vision.agiSight(real, player)) return real;
    // Without fog of war there is nothing to follow: the game itself, less the units concealed from the side (6.2.2 rule 7).
    if (!real.fogOfWar) {
      final out = Perception.conceal(real, player, real);
      if (check) _checkConcealed(real, out);
      return out;
    }
    if (identical(real, _real)) return Perception.conceal(real, player, _known!, sight: _sight);
    final known = _follow(real) ?? _anew(real);
    final out = Perception.conceal(real, player, known, sight: _sight);
    if (check) _check(real, out);
    return out;
  }

  /// The vision kept, where it is [Vision.of] of the game looked at (not all revealed).
  Vision? get _sight => _vision?._reveal == false ? _vision : null;

  /// Tests: the answer without fog of war equals what [Perception.of] gives (the concealed units left out, `playersIn` kept).
  void _checkConcealed(GameState real, GameState out) {
    final full = Perception.of(real, player);
    String ids(List<Unit> l) => l.map((u) => '${u.id}@${u.position}').join(',');
    if (ids(full.units) != ids(out.units)) {
      throw StateError('PerceptionTracker of $player differs from Perception.of without fog of war');
    }
  }

  GameState _anew(GameState real) {
    // Only asked with fog of war (see [of]); the view's vision is the one kept.
    final vision = Vision.of(real, player, reveal: true);
    final side = Vision.sideOf(real, player);
    final sideIds = side.toList(growable: false);
    _knownCells.leaveOut(sideIds);
    // Where each unit and building went is noted while the view is made
    // (instead of looking each up by its id afterwards).
    final places = Int32List(real.units.length)..fillRange(0, real.units.length, -1);
    final buildingPlaces = Int32List(real.buildings.length)..fillRange(0, real.buildings.length, -1);
    final known = Perception._of(real, player, vision, side, places, buildingPlaces);
    _place = places;
    _unitCells.clear();
    // Units stand in stacks, and those of one owner follow each other: the
    // cell and the owner of the last one are kept at hand.
    // Where they are for being seen: patrolling aircraft at their centres.
    final all = AirPatrols.deployed(real).units;
    String? owner;
    var ours = false;
    var lastKey = -1;
    _UnitCell? cell;
    for (var i = 0, n = all.length; i < n; i++) {
      final u = all[i];
      if (!identical(u.ownerID, owner)) ours = side.contains(owner = u.ownerID);
      if (ours) continue;
      final p = u.position;
      final x = p.x, y = p.y;
      final key = _cellKey(x, y);
      if (cell == null || key != lastKey) cell = _unitCells[lastKey = key] ??= _UnitCell();
      cell.add(i, x, y);
    }
    var shownCount = 0;
    for (var i = 0; i < buildingPlaces.length; i++) {
      if (buildingPlaces[i] >= 0) shownCount++;
    }
    _shownCount = shownCount;
    _shownSide = side;
    _buildingPlace = buildingPlaces;
    _knownIds = null;
    _vision = vision;
    _real = real;
    return _known = known;
  }

  /// Whether (x, y) lies within the reach [rs] of one of the [count] places
  /// ([xs], [ys]) (a thing inside their box is asked, see [_BuildingCells.anyIn]).
  static bool _within(int x, int y, Int32List xs, Int32List ys, Int32List rs, int count) {
    for (var k = 0; k < count; k++) {
      if ((x - xs[k]).abs() + (y - ys[k]).abs() <= rs[k]) return true;
    }
    return false;
  }

  /// The units not of the side (their places in the list, in no order, written
  /// to [out]) whose tile lies inside the box and within the reach of one of the
  /// [count] places; how many there are.
  static int _unitsNear(Map<int, _UnitCell> cells, int minX, int maxX, int minY, int maxY, Int32List xs, Int32List ys,
      Int32List rs, int count, Int32List out) {
    var found = 0;
    for (var cx = Position.floorShift(minX, 4), last = Position.floorShift(maxX, 4); cx <= last; cx++) {
      for (var cy = Position.floorShift(minY, 4), lastY = Position.floorShift(maxY, 4); cy <= lastY; cy++) {
        final cell = cells[((cx + 4096) * 8192) + (cy + 4096)];
        if (cell == null) continue;
        final ids = cell.ids, cellX = cell.xs, cellY = cell.ys;
        for (var k = 0, n = cell.n; k < n; k++) {
          final px = cellX[k];
          if (px < minX || px > maxX) continue;
          final py = cellY[k];
          if (py < minY || py > maxY) continue;
          if (_within(px, py, xs, ys, rs, count)) out[found++] = ids[k];
        }
      }
    }
    return found;
  }

  /// The places of the units inside the box of a follow (kept between follows).
  static Int32List _unitsInBox = Int32List(256);

  // The answers of [seesNow] by tile (a table of 1024 slots; an answer counts
  // for the follow whose number it carries).
  static int _seeGen = 0;
  static final Int32List _seeStamp = Int32List(1024), _seeX = Int32List(1024), _seeY = Int32List(1024);
  static final Uint8List _seeValue = Uint8List(1024);

  GameState? _follow(GameState real) {
    final before = _real, known = _known, vision = _vision;
    if (vision?._reveal == true || Vision.spaceReveal(real, player)) return null;
    if (before == null || known == null || vision == null) return null;
    // The memories change in a turn mostly on tiles in sight (which show what
    // is there now; the others are looked for below), and resources do not
    // count here: the round must be the same, and so must those who share their sight. (Of diplomacy nothing else
    // counts: most changes, an offer or a war declared, leave the side as it is.)
    if (before.turn != real.turn) return null;
    if (Vision.sightOf(before) != Vision.sightOf(real)) return null;
    final side = Vision.sideOf(real, player);
    if (!identical(before.diplomacy, real.diplomacy) &&
        (side.length != _shownSide.length || !side.containsAll(_shownSide))) {
      return null;
    }

    // Buildings that only changed (a level, health, a unit trained): the
    // ones shown as they are now change with them; remembered ones stay.
    var buildings = known.buildings;
    if (!identical(before.buildings, real.buildings)) {
      final changed = ListChanges.between(before.buildings, real.buildings);
      if (changed == null) return null;
      List<Building>? next;
      for (final i in changed) {
        final was = before.buildings[i], now = real.buildings[i];
        if (was.id != now.id || was.ownerID != now.ownerID || was.position != now.position) return null;
        final at = _buildingPlace[i];
        if (at >= 0) (next ??= buildings.sublist(0))[at] = now;
      }
      if (next != null) buildings = next;
    }

    // Units that changed, and one new unit of the side at the end (trained)
    // or one unit gone (fallen, with the units that changed in that command).
    final beforeUnits = before.units, realUnits = real.units;
    var changed = ListChanges.between(beforeUnits, realUnits);
    Unit? added;
    // The place of the unit gone in the units before (-1: none gone).
    var gone = -1;
    if (changed == null) {
      final n = beforeUnits.length;
      if (realUnits.length == n + 1) {
        for (var i = 0; i < n; i++) {
          if (!sameEntry(beforeUnits[i], realUnits[i])) return null;
        }
        added = realUnits.last;
        if (!side.contains(added.ownerID) || Vision.farSight(real, added) > 0) return null;
        changed = const [];
      } else if (realUnits.length + 1 == n) {
        gone = _goneAt(beforeUnits, realUnits);
        if (gone < 0) return null;
        changed = [
          for (var i = 0; i < n - 1; i++)
            if (!sameEntry(beforeUnits[i < gone ? i : i + 1], realUnits[i])) i,
        ];
      } else {
        return null;
      }
    }
    // The place in the units before of the unit at [i] now.
    int wasAt(int i) => gone < 0 || i < gone ? i : i + 1;
    // A patrolling aircraft sees, and is seen, at the centre of its patrol. One
    // whose patrol began or ended is looked at like a unit that changed.
    final centresWere = AirPatrols.centresOf(before.patrols), centres = AirPatrols.centresOf(real.patrols);
    if (!identical(before.patrols, real.patrols)) {
      final all = {...changed};
      for (final id in {...centresWere.keys, ...centres.keys}) {
        if (centresWere[id] != centres[id]) all.addAll(GameState.placesOf(realUnits, id));
      }
      // (The new unit has no unit before it to compare with.)
      if (added != null) all.remove(realUnits.length - 1);
      changed = all.toList()..sort();
    }
    // Where sight may have changed: around these places, each this far.
    final around = <(Position, int)>[];
    // The places eyes stand on now after this command (a tile within reach of
    // one of them is in sight without a look into the cells).
    final eyesNow = <Position>[];
    void opened(Position at, int far) {
      vision._open(at, far);
      around.add((at, far > 0 ? _reachOf(vision, far) : Vision.sight));
      eyesNow.add(at);
    }

    bool closed(Position at, int far) {
      around.add((at, far > 0 ? _reachOf(vision, far) : Vision.sight));
      return vision._close(at, far);
    }

    for (final i in changed) {
      final was = beforeUnits[wasAt(i)], now = realUnits[i];
      if (was.id != now.id || was.ownerID != now.ownerID || was.type != now.type) return null;
      final from = centresWere[was.id] ?? was.position, to = centres[now.id] ?? now.position;
      // Only units of the side move in its turn.
      if (!side.contains(now.ownerID)) {
        if (from != to) return null;
        continue;
      }
      // (A parked aircraft has no far sight, one on patrol has: see [Vision.farSight].)
      final farWas = Vision.farSight(before, was), far = Vision.farSight(real, now);
      if (from == to && farWas == far) continue;
      if (!closed(from, farWas)) return null;
      opened(to, far);
    }
    if (added != null) opened(centres[added.id] ?? added.position, Vision.farSight(real, added));
    // The unit gone: one of the side's eyes closed, or it leaves its cell; the
    // places after it come down by one.
    if (gone >= 0) {
      final u = beforeUnits[gone];
      final at = centresWere[u.id] ?? u.position;
      if (side.contains(u.ownerID)) {
        if (!closed(at, Vision.farSight(before, u))) return null;
      } else {
        _unitCells[_cellKey(at.x, at.y)]!.remove(gone);
      }
      for (final cell in _unitCells.values) {
        final ids = cell.ids;
        for (var k = 0, n = cell.n; k < n; k++) {
          if (ids[k] > gone) ids[k]--;
        }
      }
    }
    // What the scouting flights of the side uncovered, or what was hidden again.
    if (!identical(before.reveals, real.reveals)) {
      final uncovered = [for (final r in real.reveals) if (side.contains(r.playerId)) r];
      for (final r in before.reveals) {
        if (!side.contains(r.playerId) || uncovered.remove(r)) continue;
        if (!vision._removeFar(r.centre, r.radius)) return null;
        around.add((r.centre, r.radius));
      }
      for (final r in uncovered) {
        vision._far.add((r.centre, r.radius));
        around.add((r.centre, r.radius));
      }
    }
    // A memory may change out of sight (the target of an air attack, or around
    // a unit that died): the building is then shown as remembered anew.
    if (!identical(before.fogMemory, real.fogMemory)) {
      for (final id in side) {
        final was = before.fogMemory[id] ?? FogMemory.empty, now = real.fogMemory[id] ?? FogMemory.empty;
        if (identical(was, now)) continue;
        final touched = FogRules._touchedSince(was, now);
        if (touched == null) return null;
        for (final key in touched) {
          final a = was.buildings[key]?.building, b = now.buildings[key]?.building;
          // (With allies the newer round decides whose memory is shown.)
          if (identical(a, b) && (side.length == 1 || was.buildings[key]?.round == now.buildings[key]?.round)) continue;
          if ((a != null && !vision.sees(a.position)) || (b != null && !vision.sees(b.position))) return _restart();
        }
      }
    }
    if (around.isNotEmpty) {
      // The places sight may have changed around, as numbers.
      final count = around.length;
      final xs = Int32List(count), ys = Int32List(count), rs = Int32List(count);
      for (var k = 0; k < count; k++) {
        final (at, radius) = around[k];
        xs[k] = at.x;
        ys[k] = at.y;
        rs[k] = radius;
      }
      // The box around all of them: most things lie outside it.
      var boxX0 = xs[0] - rs[0], boxX1 = xs[0] + rs[0], boxY0 = ys[0] - rs[0], boxY1 = ys[0] + rs[0];
      for (var k = 1; k < count; k++) {
        if (xs[k] - rs[k] < boxX0) boxX0 = xs[k] - rs[k];
        if (xs[k] + rs[k] > boxX1) boxX1 = xs[k] + rs[k];
        if (ys[k] - rs[k] < boxY0) boxY0 = ys[k] - rs[k];
        if (ys[k] + rs[k] > boxY1) boxY1 = ys[k] + rs[k];
      }
      final minX = boxX0, maxX = boxX1, minY = boxY0, maxY = boxY1;
      // Whether [p] is in sight: an eye that has just moved there decides at once.
      final range = vision._range;
      // (The answers of this follow are kept by tile: the buildings of the game
      // and the known ones are asked about the same tiles.)
      final gen = ++_seeGen;
      final stamps = _seeStamp, seeX = _seeX, seeY = _seeY, seeValue = _seeValue;
      bool seesNow(Position p) {
        final x = p.x, y = p.y;
        final slot = (x * 1009 + y) & 1023;
        if (stamps[slot] == gen && seeX[slot] == x && seeY[slot] == y) return seeValue[slot] != 0;
        var answer = false;
        for (var k = 0; k < eyesNow.length; k++) {
          final e = eyesNow[k];
          if ((e.x - x).abs() + (e.y - y).abs() <= range) {
            answer = true;
            break;
          }
        }
        if (!answer) answer = vision.sees(p);
        stamps[slot] = gen;
        seeX[slot] = x;
        seeY[slot] = y;
        seeValue[slot] = answer ? 1 : 0;
        return answer;
      }

      // The units in the box (a look at every unit is the bare box test).
      final unitCount = realUnits.length;
      if (_unitsInBox.length < unitCount) _unitsInBox = Int32List(unitCount * 2);
      final inBox = _unitsInBox;
      // What sight changed near the moves: the others' things there must stay
      // as known or unknown as they were, or all is looked at anew.
      final found = _unitsNear(_unitCells, minX, maxX, minY, maxY, xs, ys, rs, count, inBox);
      // Units stand in stacks: what is known about a tile is kept for the
      // next unit on it (the answers depend on the tile alone).
      var lastX = 0, lastY = 0, lastSees = false, lastSet = false;
      for (var j = 0; j < found; j++) {
        final i = inBox[j];
        final p = centres[realUnits[i].id] ?? realUnits[i].position;
        final px = p.x, py = p.y;
        if (!lastSet || px != lastX || py != lastY) {
          lastSet = true;
          lastX = px;
          lastY = py;
          lastSees = seesNow(p);
        }
        if (lastSees != (_place[wasAt(i)] >= 0)) return _restart();
      }
      // The buildings by cell around the moves (whether any is found does
      // not depend on the order they are looked at in).
      // (One shown as it is now is known: nothing to ask.)
      final buildingPlace = _buildingPlace;
      if (FogRules._gameCells.anyIn(real.buildings, minX, maxX, minY, maxY, (i, b) {
        if (buildingPlace[i] >= 0) return false;
        final p = b.position;
        return !side.contains(b.ownerID) &&
            _within(p.x, p.y, xs, ys, rs, count) &&
            seesNow(p) &&
            !(_knownIds ??= {for (final b in buildings) b.id}).contains(b.id);
      })) {
        return _restart();
      }
      // A known building that comes into sight or goes out of it is shown
      // as it is now or as remembered: all anew.
      final shownCount = _shownCount;
      if (_knownCells.anyIn(buildings, minX, maxX, minY, maxY, (i, b) {
        final p = b.position;
        return _within(p.x, p.y, xs, ys, rs, count) && seesNow(p) != (i < shownCount);
      })) {
        return _restart();
      }
    }
    // A copy in one go, with a new unit in it at once (growing a long copy afterwards costs far more than the copy).
    final units = added == null ? known.units.sublist(0) : known.units + [added];
    final places = <int>[];
    for (final i in changed) {
      final at = _place[wasAt(i)];
      if (at < 0) continue;
      units[at] = realUnits[i];
      places.add(at);
    }
    final goneAt = gone >= 0 ? _place[gone] : -1;
    if (added != null) {
      final grown = Int32List(_place.length + 1)..setRange(0, _place.length, _place);
      grown[_place.length] = units.length - 1;
      _place = grown;
    } else if (gone >= 0) {
      // The places after the unit gone move up by one, as do the known ones
      // after it when it was known.
      final place = Int32List(realUnits.length);
      for (var i = 0; i < place.length; i++) {
        final at = _place[wasAt(i)];
        place[i] = goneAt >= 0 && at > goneAt ? at - 1 : at;
      }
      _place = place;
      if (goneAt >= 0) {
        units.removeAt(goneAt);
      } else {
        places.sort();
        ListChanges.replaced(units, known.units, places);
      }
    } else {
      places.sort();
      ListChanges.replaced(units, known.units, places);
    }
    var playersIn = known.playersIn;
    if (gone >= 0) {
      // As a fresh start gives it: who is in may have changed (the last unit
      // of a player fell), and the buildings come as a list of their own
      // (answers are kept per list of buildings).
      final now = Perception._playersIn(real);
      if (playersIn == null || now.length != playersIn.length || !playersIn.containsAll(now)) return null;
      if (identical(buildings, known.buildings)) buildings = [...buildings];
      playersIn = now;
    }
    _real = real;
    return _known = real.copyWith(units: units, buildings: buildings, playersIn: playersIn);
  }

  /// The place in [before] of the one unit that is not in [now] (by id; every
  /// other unit in the same order), -1 when [now] differs otherwise.
  static int _goneAt(List<Unit> before, List<Unit> now) {
    var gone = 0;
    final n = now.length;
    while (gone < n && _sameId(before[gone], now[gone])) {
      gone++;
    }
    for (var i = gone; i < n; i++) {
      if (!_sameId(before[i + 1], now[i])) return -1;
    }
    return gone;
  }

  static bool _sameId(Unit a, Unit b) => sameEntry(a, b) || identical(a.id, b.id) || a.id == b.id;

  GameState? _restart() {
    _real = null;
    return null;
  }

  /// How far around a scout plane (sight [far] beyond the range) sight may change.
  static int _reachOf(Vision vision, int far) =>
      (vision._range > Vision.sight ? vision._range : Vision.sight) + far;

  void _check(GameState real, GameState known) {
    final side = Vision.sideOf(real, player);
    final there = AirPatrols.deployed(real).units;
    var inCells = 0, others = 0;
    for (final cell in _unitCells.values) {
      inCells += cell.n;
    }
    for (var i = 0; i < real.units.length; i++) {
      final u = real.units[i];
      if (side.contains(u.ownerID)) continue;
      others++;
      final p = there[i].position;
      final cell = _unitCells[_cellKey(p.x, p.y)];
      var held = false;
      if (cell != null) {
        for (var k = 0; k < cell.n; k++) {
          if (cell.ids[k] == i && cell.xs[k] == p.x && cell.ys[k] == p.y) held = true;
        }
      }
      if (!held) throw StateError('PerceptionTracker of $player has unit $i not in the cell of $p');
    }
    if (inCells != others) {
      throw StateError('PerceptionTracker of $player has $inCells units in cells, the game ${real.units.length} ($others not of the side)');
    }
    final full = Perception.of(real, player);
    String units(GameState s) => s.units.map((u) => '${u.id}@${u.position}:${u.currentHealth}').join(',');
    // The very objects: a remembered building can differ from the standing one with the same id.
    bool sameBuildings() =>
        full.buildings.length == known.buildings.length &&
        [for (var i = 0; i < full.buildings.length; i++) i].every((i) => identical(full.buildings[i], known.buildings[i]));
    String air(GameState s) => '${s.patrols} ${s.reveals} ${s.shotsUsed} ${s.events.airFlights} ${s.events.airNoBase}';
    if (units(full) != units(known) || !sameBuildings() || air(full) != air(known)) {
      final a = units(full).split(','), b = units(known).split(',');
      final fa = [for (final x in full.buildings) '${x.id}:${x.currentHealth}'];
      final fb = [for (final x in known.buildings) '${x.id}:${x.currentHealth}'];
      throw StateError('PerceptionTracker of $player differs from Perception.of: '
          'units only full ${a.where((x) => !b.contains(x)).take(3)} only tracked ${b.where((x) => !a.contains(x)).take(3)} '
          'buildings only full ${fa.where((x) => !fb.contains(x)).take(3)} only tracked ${fb.where((x) => !fa.contains(x)).take(3)} '
          'air ${air(full) != air(known)}');
    }
  }
}

/// How the memories of a game with fog of war follow the game. They change
/// only through commands and the end of a round, so a replay of the same
/// commands remembers the same.
class FogRules {
  FogRules._();

  /// For a memory made by [_remember]: the one it was made from and the ids
  /// put or taken out (the memories in between are not kept).
  static final Expando<_Touched> _touched = Expando();

  /// The ids at which [now] may differ from [was], null when this is not known.
  static List<String>? _touchedSince(FogMemory was, FogMemory now) {
    final from = _touched[was] ??= _Touched(const [], null);
    final ids = <String>[];
    for (var at = _touched[now]; at != null; at = at.before) {
      if (identical(at, from)) return ids;
      ids.addAll(at.ids);
    }
    return null;
  }

  /// After [command] was carried out (from [before] to [after]): its player
  /// remembers the buildings around the unit or building that acted.
  static GameState afterCommand(GameState before, GameState after, GameCommand command) {
    if (!after.fogOfWar) return after;
    // What a strike did at its target is remembered, when one of the attackers came through to see it.
    if (command is AirAttack && command.unitIds.any((id) => GameState.unitById(after.units, id) != null)) {
      return _remember(after, command.playerId, (p) => p == command.target);
    }
    final at = _actorPosition(before, after, command);
    if (at == null) return after;
    final reach = _reachAt(after, command.playerId, at);
    return _remember(after, command.playerId, null, at: at, reach: reach);
  }

  /// At the end of round [round]: every player remembers everything in its
  /// sight, as seen in that round.
  static GameState endOfRound(GameState state, {int? round}) {
    if (!state.fogOfWar) return state;
    var next = state;
    final players = <String>{
      ...state.playerManager.playerIds,
      for (final b in state.buildings) b.ownerID,
      for (final u in state.units) u.ownerID,
    };
    // The looks of all players are at the same buildings (only the memories
    // change from one player to the next): grouped by owner and by id once.
    final all = state.buildings;
    final owned = <String, List<Position>>{};
    final byId = <String, Building>{};
    for (final b in all) {
      (owned[b.ownerID] ??= []).add(b.position);
      byId[b.id] = b;
    }
    // (With an id twice, what is seen of it depends on the player: looked up per look.)
    final unique = byId.length == all.length;
    for (final id in players) {
      final vision = Vision._ofOwned(next, id, owned);
      next = unique
          ? _rememberAll(next, id, vision, byId, round ?? state.turn)
          : _remember(next, id, vision.sees, round: round);
    }
    return next;
  }

  /// [_remember] with everything in [vision], for a list of buildings whose ids
  /// ([byId]) are all different: the side's buildings are not asked about (they
  /// are never remembered), and what stands for a remembered building is found
  /// in [byId] instead of in a table of the buildings seen.
  static GameState _rememberAll(
      GameState state, String player, Vision vision, Map<String, Building> byId, int seenIn) {
    final side = Vision.sideOf(state, player);
    final old = state.fogMemory[player] ?? FogMemory.empty;
    Map<String, RememberedBuilding>? next;
    Map<String, RememberedBuilding> edit() => next ??= Map.of(old.buildings);
    final all = state.buildings;
    final inSight = _inSight(all, vision, side.contains, own: false);
    for (var i = 0; i < all.length; i++) {
      if (inSight[i] == 0) continue;
      final b = all[i];
      final had = old.buildings[b.id];
      if (had == null || had.round != seenIn || !identical(had.building, b)) {
        edit()[b.id] = RememberedBuilding(b, seenIn);
      }
    }
    old.buildings.forEach((key, r) {
      final b = r.building;
      final now = byId[key];
      // Still standing there as remembered (nearly all): nothing to look at.
      if (identical(now, b) && !side.contains(b.ownerID)) return;
      if (!vision.sees(b.position)) return;
      // (One on another tile is forgotten whether it is in sight there or not.)
      if (now == null || now.position != b.position || side.contains(now.ownerID)) edit().remove(key);
    });
    final changed = next;
    if (changed == null) return state;
    return state.copyWith(fogMemory: {...state.fogMemory, player: FogMemory(changed)});
  }

  /// 1 at the place of every building of [all] in sight of [vision]; those of the side ([onSide]) are in as well
  /// when [own] is set and left out when it is not. A side sees a small part of a large map: only the buildings in
  /// cells that sight reaches are asked about.
  static Uint8List _inSight(List<Building> all, Vision vision, bool Function(String owner) onSide, {required bool own}) {
    final out = Uint8List(all.length);
    for (final cell in _gameCells._of(all).values) {
      final x0 = Position.floorShift(cell.xs[0], _BuildingCells._shift) * (1 << _BuildingCells._shift);
      final y0 = Position.floorShift(cell.ys[0], _BuildingCells._shift) * (1 << _BuildingCells._shift);
      // (Multiplied, not shifted: compiled to JavaScript a shifted negative number comes out unsigned.)
      const last = (1 << _BuildingCells._shift) - 1;
      // (A building of the side is an eye: its cell is always reached.)
      if (!vision.seesInto(x0, y0, x0 + last, y0 + last)) continue;
      final at = cell.at;
      for (var j = 0, count = at.length; j < count; j++) {
        final i = at[j];
        final b = all[i];
        if (onSide(b.ownerID) ? own : vision.sees(b.position)) out[i] = 1;
      }
    }
    return out;
  }

  /// How far [player] sees from [at] (farther with a scout plane there).
  static int _reachAt(GameState state, String player, Position at) {
    final sight = Vision.sightOf(state);
    var reach = sight;
    // Only the units standing on the tile count: the index of units by tile
    // finds them (a look through all units was done for every command).
    final places = CombatRules.unitPlacesAt(state.units, at.x, at.y);
    if (places != null) {
      for (final i in places) {
        final u = state.units[i];
        final far = u.ownerID == player ? Vision.farSight(state, u) : 0;
        if (far > 0) {
          final r = sight + far;
          if (r > reach) reach = r;
        }
      }
    }
    return reach;
  }

  static Position? _actorPosition(GameState before, GameState after, GameCommand command) {
    final unitId = switch (command) {
      StealTechnology c => c.spyId,
      MoveUnit c => c.unitId,
      FoundCity c => c.unitId,
      BuildWithUnit c => c.unitId,
      Harvest c => c.unitId,
      Attack c => c.unitId,
      LayMine c => c.unitId,
      Demolish c => c.unitId,
      BuildOnWater c => c.unitId,
      AirJump c => c.unitId,
      Embark c => c.unitId,
      Disembark c => c.unitId,
      UpgradeUnit c => c.unitId,
      _ => null,
    };
    if (unitId != null) {
      return (GameState.unitById(after.units, unitId) ?? GameState.unitById(before.units, unitId))?.position;
    }
    return switch (command) {
      BuildAt c => c.position,
      TrainUnit c => _positionOfBuilding(after.buildings, c.buildingId),
      AirRelocate c => c.base,
      _ => null,
    };
  }

  static Position? _positionOfBuilding(List<Building> buildings, String id) {
    final at = RuleLookup.placeOfBuilding(buildings, id);
    return at < 0 ? null : buildings[at].position;
  }

  /// The cells of the game's buildings (see [afterCommand]).
  static final _BuildingCells _gameCells = _BuildingCells();

  /// The remembered buildings of a memory by cell (a memory never changes).
  static final Expando<_MemoryCells> _memoryCells = Expando();

  /// [player] looks at every tile for which [inSight] holds (or, without it,
  /// every tile within [reach] of [at]): the others' buildings there are
  /// remembered as they are now, remembered ones no longer there (or taken by
  /// its side) are forgotten.
  static GameState _remember(GameState state, String player, bool Function(Position p)? inSight,
      {int? round, Position? at, int reach = 0}) {
    final ax = at?.x ?? 0, ay = at?.y ?? 0;
    bool sees(Position p) => inSight == null ? (p.x - ax).abs() + (p.y - ay).abs() <= reach : inSight(p);
    final seenIn = round ?? state.turn;
    final side = Vision.sideOf(state, player);
    final old = state.fogMemory[player] ?? FogMemory.empty;
    Map<String, RememberedBuilding>? next;
    Map<String, RememberedBuilding> edit() => next ??= Map.of(old.buildings);
    // The ids put or taken out.
    final touched = <String>[];
    final all = state.buildings;
    // Within reach of [at]: only the buildings of the cells around it, in
    // list order.
    final nearCount = inSight == null ? _gameCells.placesNear(all, ax, ay, reach) : -1;
    final near = _BuildingCells.found;
    // The buildings in sight by id (the last one of an id), in a table kept
    // from call to call.
    _SeenNow.begin(nearCount >= 0 ? nearCount : all.length);
    for (var k = 0, n = nearCount >= 0 ? nearCount : all.length; k < n; k++) {
      final b = all[nearCount >= 0 ? near[k] : k];
      if (!sees(b.position)) continue;
      _SeenNow.put(b.id, b);
      if (side.contains(b.ownerID)) continue;
      final had = old.buildings[b.id];
      if (had == null || had.round != seenIn || !identical(had.building, b)) {
        edit()[b.id] = RememberedBuilding(b, seenIn);
        touched.add(b.id);
      }
    }
    void forget(String key, RememberedBuilding r) {
      final b = r.building;
      if (!sees(b.position)) return;
      final now = _SeenNow.get(key);
      if (now == null || now.position != b.position || side.contains(now.ownerID)) {
        edit().remove(key);
        touched.add(key);
      }
    }

    if (inSight == null) {
      // Within reach of [at]: only the remembered buildings in the cells around it
      // can be in sight (each is looked at on its own: the order does not matter).
      (_memoryCells[old] ??= _MemoryCells(old.buildings)).forEachNear(ax, ay, reach, forget);
    } else {
      // (forEach: no entry objects made for every remembered building)
      old.buildings.forEach(forget);
    }
    final changed = next;
    if (changed == null) return state;
    final memory = FogMemory(changed);
    final from = _touched[old] ??= _Touched(const [], null);
    // (A chain that has grown long starts anew: a follow across the break looks at everything.)
    _touched[memory] = _Touched(touched, from.length < 256 ? from : null);
    // After a command: the cells of the new memory are those of the old one
    // with the buildings around the actor replaced (made anew, they cost far
    // more than the look).
    final cells = inSight == null ? _memoryCells[old] : null;
    if (cells != null) _memoryCells[memory] = cells.changed(touched, old.buildings, changed);
    return state.copyWith(fogMemory: {...state.fogMemory, player: memory});
  }
}

/// One link of [FogRules._touchedSince].
final class _Touched {
  final List<String> ids;
  final _Touched? before;
  final int length;
  _Touched(this.ids, this.before) : length = before == null ? 0 : before.length + 1;
}

/// The buildings a player sees by id, for one look of [FogRules._remember]: an
/// open table (no map made per look) that every look starts anew.
final class _SeenNow {
  _SeenNow._();

  static var _keys = List<String?>.filled(256, null);
  static var _values = List<Building?>.filled(256, null);
  static var _stamp = Int32List(256);
  static var _gen = 0;

  /// Starts a table for up to [count] buildings.
  static void begin(int count) {
    var cap = _keys.length;
    if (count * 2 > cap) {
      while (cap < count * 2) {
        cap *= 2;
      }
      _keys = List<String?>.filled(cap, null);
      _values = List<Building?>.filled(cap, null);
      _stamp = Int32List(cap);
      _gen = 0;
    }
    if (++_gen >= 0x3fffffff) {
      _stamp.fillRange(0, _stamp.length, 0);
      _gen = 1;
    }
  }

  /// Notes [b] for [id] (a later one of the same id takes the place).
  static void put(String id, Building b) {
    final keys = _keys, stamp = _stamp, gen = _gen;
    final mask = keys.length - 1;
    var i = id.hashCode & mask;
    while (true) {
      if (stamp[i] != gen) {
        stamp[i] = gen;
        keys[i] = id;
        _values[i] = b;
        return;
      }
      if (identical(keys[i], id) || keys[i] == id) {
        _values[i] = b;
        return;
      }
      i = (i + 1) & mask;
    }
  }

  static Building? get(String id) {
    final keys = _keys, stamp = _stamp, gen = _gen;
    final mask = keys.length - 1;
    var i = id.hashCode & mask;
    while (stamp[i] == gen) {
      if (identical(keys[i], id) || keys[i] == id) return _values[i];
      i = (i + 1) & mask;
    }
    return null;
  }
}

/// What [Perception.remembered] answered for the memories it was made from.
final class _RememberedKept {
  final Set<String> side;
  final List<FogMemory> memories;
  final List<RememberedBuilding> result;

  /// The ids of [result], in its order.
  final List<String> ids;

  /// The same ids as a set; the next answer takes it over and changes it.
  final Set<String> held;
  _RememberedKept(this.side, this.memories, this.result, this.ids, this.held);

  bool sameMemories(List<FogMemory> now) {
    if (now.length != memories.length) return false;
    for (var i = 0; i < now.length; i++) {
      if (!identical(now[i], memories[i])) return false;
    }
    return true;
  }
}

/// The places of a list of buildings by cell of 16 by 16 tiles (each
/// ascending), for the list asked last: a game's building list changes
/// seldom within a turn.
class _BuildingCells {
  List<Building>? _list;
  Map<int, _CellPlaces> _cells = const {};

  /// The owners whose buildings are left out of the cells (null: none are).
  List<String>? _skip;
  String? _lastOwner;
  bool _lastSkipped = false;

  /// Leaves out the buildings of [owners] from now on (a different set of
  /// owners than before makes the cells anew).
  void leaveOut(List<String> owners) {
    final was = _skip;
    if (was != null && was.length == owners.length) {
      var same = true;
      for (var i = 0; i < owners.length; i++) {
        if (was[i] != owners[i]) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    _skip = owners;
    _list = null;
    _lastOwner = null;
  }

  bool _skipped(String owner) {
    if (identical(owner, _lastOwner)) return _lastSkipped;
    var skipped = false;
    final skip = _skip!;
    for (var i = 0; i < skip.length; i++) {
      final id = skip[i];
      if (identical(id, owner) || id == owner) {
        skipped = true;
        break;
      }
    }
    _lastOwner = owner;
    return _lastSkipped = skipped;
  }

  /// Whether [now] has every building of [was] (the list the cells are made
  /// for) at the same tile and, when owners are left out, with the same owner
  /// (the cells hold nothing else of a building).
  bool _samePlaces(List<Building> was, List<Building> now) {
    if (was.length != now.length) return false;
    final hint = ListChanges.between(was, now);
    final owners = _skip != null;
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = was[i], b = now[i];
      if (sameEntry(a, b)) continue;
      final p = a.position, q = b.position;
      if (p.x != q.x || p.y != q.y) return false;
      if (owners && a.ownerID != b.ownerID) return false;
    }
    return true;
  }

  /// Takes the last building of [now] into the cells when [now] is [was] with
  /// one building added at the end (its place is the largest, so its cell stays
  /// ascending); false when [now] differs otherwise.
  bool _appendOne(List<Building> was, List<Building> now) {
    if (now.length != was.length + 1) return false;
    final owners = _skip != null;
    for (var i = 0; i < was.length; i++) {
      final a = was[i], b = now[i];
      if (sameEntry(a, b)) continue;
      final p = a.position, q = b.position;
      if (p.x != q.x || p.y != q.y) return false;
      if (owners && a.ownerID != b.ownerID) return false;
    }
    final added = now[was.length];
    if (owners && _skipped(added.ownerID)) return true;
    final p = added.position;
    final key = _key(Position.floorShift(p.x, _shift), Position.floorShift(p.y, _shift));
    final cell = _cells[key];
    final n = cell?.at.length ?? 0;
    final at = Int32List(n + 1), xs = Int32List(n + 1), ys = Int32List(n + 1);
    if (cell != null) {
      at.setRange(0, n, cell.at);
      xs.setRange(0, n, cell.xs);
      ys.setRange(0, n, cell.ys);
    }
    at[n] = was.length;
    xs[n] = p.x;
    ys[n] = p.y;
    _cells[key] = _CellPlaces(at, xs, ys);
    return true;
  }

  static const _shift = 4;
  static int _key(int cx, int cy) => (cx + 1048576) * 2097152 + (cy + 1048576);

  Map<int, _CellPlaces> _of(List<Building> buildings) {
    final was = _list;
    if (identical(buildings, was)) return _cells;
    // A list that differs only in buildings (a level, a unit trained) has the
    // same cells.
    if (was != null && (_samePlaces(was, buildings) || _appendOne(was, buildings))) {
      _list = buildings;
      return _cells;
    }
    final grouped = <int, List<int>>{};
    final leaveOut = _skip != null;
    // Buildings of a city follow each other in the list: the cell of the last
    // one is kept at hand.
    var lastKey = -1;
    var lastPlaces = <int>[];
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      if (leaveOut && _skipped(b.ownerID)) continue;
      final p = b.position;
      final key = _key(Position.floorShift(p.x, _shift), Position.floorShift(p.y, _shift));
      if (key != lastKey) {
        lastKey = key;
        lastPlaces = grouped[key] ??= [];
      }
      lastPlaces.add(i);
    }
    // Each cell's places and their tiles as numbers (looked through often).
    final cells = <int, _CellPlaces>{};
    grouped.forEach((key, places) {
      final n = places.length;
      final at = Int32List(n), xs = Int32List(n), ys = Int32List(n);
      for (var j = 0; j < n; j++) {
        final i = places[j];
        final p = buildings[i].position;
        at[j] = i;
        xs[j] = p.x;
        ys[j] = p.y;
      }
      cells[key] = _CellPlaces(at, xs, ys);
    });
    _list = buildings;
    return _cells = cells;
  }

  /// The places in [buildings] of those within [reach] of (x, y), ascending:
  /// how many there are, they are the first of [found] (which the next
  /// question overwrites).
  int placesNear(List<Building> buildings, int x, int y, int reach) {
    final cells = _of(buildings);
    var a = _bufA;
    var n = 0, segs = 0;
    final x0 = Position.floorShift(x - reach, _shift), x1 = Position.floorShift(x + reach, _shift);
    final y0 = Position.floorShift(y - reach, _shift), y1 = Position.floorShift(y + reach, _shift);
    for (var cx = x0; cx <= x1; cx++) {
      for (var cy = y0; cy <= y1; cy++) {
        final cell = cells[_key(cx, cy)];
        if (cell == null) continue;
        final at = cell.at, xs = cell.xs, ys = cell.ys;
        final start = n;
        if (n + at.length > a.length) {
          final bigger = Int32List((n + at.length) * 2)..setRange(0, n, a);
          a = _bufA = bigger;
        }
        for (var j = 0, count = at.length; j < count; j++) {
          if ((xs[j] - x).abs() + (ys[j] - y).abs() <= reach) a[n++] = at[j];
        }
        // Each cell's places ascend: the cells are runs to merge.
        if (n > start) {
          if (segs == _segEnds.length) _segEnds = Int32List(segs * 2)..setRange(0, segs, _segEnds);
          _segEnds[segs++] = n;
        }
      }
    }
    if (segs <= 1) {
      found = a;
      return n;
    }
    if (_bufB.length < n) _bufB = Int32List(n * 2);
    var src = a, dst = _bufB;
    final ends = _segEnds;
    while (segs > 1) {
      var start = 0;
      for (var i = 0; i < segs; i += 2) {
        final mid = ends[i];
        if (i + 1 < segs) {
          final end = ends[i + 1];
          var p = start, q = mid, w = start;
          while (p < mid && q < end) {
            dst[w++] = src[p] < src[q] ? src[p++] : src[q++];
          }
          while (p < mid) {
            dst[w++] = src[p++];
          }
          while (q < end) {
            dst[w++] = src[q++];
          }
          ends[i >> 1] = end;
          start = end;
        } else {
          for (var k = start; k < mid; k++) {
            dst[k] = src[k];
          }
          ends[i >> 1] = mid;
          start = mid;
        }
      }
      segs = (segs + 1) >> 1;
      final t = src;
      src = dst;
      dst = t;
    }
    found = src;
    return n;
  }

  /// The answer of [placesNear].
  static Int32List found = Int32List(0);
  static Int32List _bufA = Int32List(512), _bufB = Int32List(512), _segEnds = Int32List(32);

  /// Whether [test] holds for a building of [buildings] in the box from
  /// (x0, y0) to (x1, y1), in no order (those outside the box are not asked).
  bool anyIn(List<Building> buildings, int x0, int x1, int y0, int y1, bool Function(int i, Building b) test) {
    final cells = _of(buildings);
    for (var cx = Position.floorShift(x0, _shift), cx1 = Position.floorShift(x1, _shift); cx <= cx1; cx++) {
      for (var cy = Position.floorShift(y0, _shift), cy1 = Position.floorShift(y1, _shift); cy <= cy1; cy++) {
        final cell = cells[_key(cx, cy)];
        if (cell == null) continue;
        final at = cell.at, xs = cell.xs, ys = cell.ys;
        for (var j = 0, count = at.length; j < count; j++) {
          final bx = xs[j], by = ys[j];
          if (bx < x0 || bx > x1 || by < y0 || by > y1) continue;
          if (test(at[j], buildings[at[j]])) return true;
        }
      }
    }
    return false;
  }
}

/// The buildings of one cell: their places in the list, and their tiles.
final class _CellPlaces {
  _CellPlaces(this.at, this.xs, this.ys);
  final Int32List at, xs, ys;
}

/// The ids of a memory's buildings by cell of 16 by 16 tiles (with what is
/// remembered of each).
class _MemoryCells {
  _MemoryCells(Map<String, RememberedBuilding> buildings) : _cells = {} {
    buildings.forEach((id, r) {
      final cell = _cells[_cellKey(r)] ??= _MemoryCell();
      cell.ids.add(id);
      cell.remembered.add(r);
    });
  }

  _MemoryCells._(this._cells);

  final Map<int, _MemoryCell> _cells;

  static int _cellKey(RememberedBuilding r) {
    final p = r.building.position;
    return _BuildingCells._key(
        Position.floorShift(p.x, _BuildingCells._shift), Position.floorShift(p.y, _BuildingCells._shift));
  }

  /// The cells of [now], which differs from [before] (the buildings these cells
  /// are of) in the ids [touched] only. Cells without one of them are shared.
  _MemoryCells changed(
      List<String> touched, Map<String, RememberedBuilding> before, Map<String, RememberedBuilding> now) {
    final cells = Map<int, _MemoryCell>.of(_cells);
    final own = <int>{};
    _MemoryCell edit(int key) => own.add(key) ? cells[key] = _MemoryCell.of(cells[key]) : cells[key]!;
    for (final id in touched) {
      final was = before[id], r = now[id];
      if (was != null) {
        final cell = edit(_cellKey(was));
        // (Twice in [touched]: gone from its old cell already.)
        final at = cell.ids.indexOf(id);
        if (at >= 0) {
          cell.ids.removeAt(at);
          cell.remembered.removeAt(at);
        }
      }
      if (r != null) {
        final cell = edit(_cellKey(r));
        final at = cell.ids.indexOf(id);
        if (at >= 0) {
          cell.remembered[at] = r;
        } else {
          cell.ids.add(id);
          cell.remembered.add(r);
        }
      }
    }
    return _MemoryCells._(cells);
  }

  /// Calls [visit] with the id and the memory of every building in the cells
  /// touched by the box of [reach] tiles around (x, y) (a few more than
  /// within reach, in no order).
  void forEachNear(int x, int y, int reach, void Function(String id, RememberedBuilding r) visit) {
    if (_cells.isEmpty) return;
    final x0 = Position.floorShift(x - reach, _BuildingCells._shift), x1 = Position.floorShift(x + reach, _BuildingCells._shift);
    final y0 = Position.floorShift(y - reach, _BuildingCells._shift), y1 = Position.floorShift(y + reach, _BuildingCells._shift);
    for (var cx = x0; cx <= x1; cx++) {
      for (var cy = y0; cy <= y1; cy++) {
        final cell = _cells[_BuildingCells._key(cx, cy)];
        if (cell == null) continue;
        final ids = cell.ids, remembered = cell.remembered;
        for (var j = 0, count = ids.length; j < count; j++) {
          visit(ids[j], remembered[j]);
        }
      }
    }
  }
}

final class _MemoryCell {
  _MemoryCell()
      : ids = [],
        remembered = [];
  _MemoryCell.of(_MemoryCell? from)
      : ids = from == null ? [] : [...from.ids],
        remembered = from == null ? [] : [...from.remembered];
  final List<String> ids;
  final List<RememberedBuilding> remembered;
}

/// The eyes of a [Vision] by cell, in an open-addressing table over the cell's
/// coordinates (every question about a tile looks into up to nine cells; a hash
/// map of integer keys cost a hundred instructions a look-up). A cell keeps its
/// list when it empties.
final class _EyeCells {
  Int32List _xs = Int32List(64), _ys = Int32List(64);
  List<_Eyes?> _lists = List.filled(64, null);
  int _used = 0;

  static int _slot(int x, int y) => (x * 73856093) ^ (y * 19349663);

  /// The eyes in the cell ([x], [y]), or null when it never had any.
  _Eyes? at(int x, int y) {
    final lists = _lists, xs = _xs, ys = _ys, mask = lists.length - 1;
    var i = _slot(x, y) & mask;
    while (true) {
      final l = lists[i];
      if (l == null) return null;
      if (xs[i] == x && ys[i] == y) return l;
      i = (i + 1) & mask;
    }
  }

  /// The eyes in the cell ([x], [y]), the list made when there is none yet.
  _Eyes ensure(int x, int y) {
    if (2 * (_used + 1) > _lists.length) _grow();
    final lists = _lists, xs = _xs, ys = _ys, mask = lists.length - 1;
    var i = _slot(x, y) & mask;
    while (true) {
      final l = lists[i];
      if (l == null) {
        final made = _Eyes();
        lists[i] = made;
        xs[i] = x;
        ys[i] = y;
        _used++;
        return made;
      }
      if (xs[i] == x && ys[i] == y) return l;
      i = (i + 1) & mask;
    }
  }

  void _grow() {
    final oldLists = _lists, oldXs = _xs, oldYs = _ys;
    final size = oldLists.length * 2;
    final lists = List<_Eyes?>.filled(size, null);
    final xs = Int32List(size), ys = Int32List(size);
    final mask = size - 1;
    for (var k = 0; k < oldLists.length; k++) {
      final l = oldLists[k];
      if (l == null) continue;
      var i = _slot(oldXs[k], oldYs[k]) & mask;
      while (lists[i] != null) {
        i = (i + 1) & mask;
      }
      lists[i] = l;
      xs[i] = oldXs[k];
      ys[i] = oldYs[k];
    }
    _lists = lists;
    _xs = xs;
    _ys = ys;
  }
}

/// The eyes standing in one cell, as numbers (in no order: a look asks whether
/// any is in reach).
final class _Eyes {
  Int32List xs = Int32List(4), ys = Int32List(4);
  int n = 0;

  /// How many eyes stand on each tile of the cell (see [Vision._tile]).
  final Int32List onTile = Int32List(Vision.sight * Vision.sight);

  void add(int x, int y) {
    if (n == xs.length) {
      final nx = Int32List(n * 2)..setRange(0, n, xs);
      final ny = Int32List(n * 2)..setRange(0, n, ys);
      xs = nx;
      ys = ny;
    }
    xs[n] = x;
    ys[n] = y;
    n++;
  }

  /// Takes one eye on (x, y) out (the last one takes its place).
  void remove(int x, int y) {
    for (var i = 0; i < n; i++) {
      if (xs[i] == x && ys[i] == y) {
        n--;
        xs[i] = xs[n];
        ys[i] = ys[n];
        return;
      }
    }
  }
}

/// The units of one cell of a [PerceptionTracker]: their places in the list
/// of the game's units and their tiles (in no order).
final class _UnitCell {
  Int32List ids = Int32List(8), xs = Int32List(8), ys = Int32List(8);
  int n = 0;

  void add(int i, int x, int y) {
    if (n == ids.length) {
      ids = Int32List(n * 2)..setRange(0, n, ids);
      xs = Int32List(n * 2)..setRange(0, n, xs);
      ys = Int32List(n * 2)..setRange(0, n, ys);
    }
    ids[n] = i;
    xs[n] = x;
    ys[n++] = y;
  }

  void remove(int i) {
    for (var k = 0; k < n; k++) {
      if (ids[k] == i) {
        n--;
        ids[k] = ids[n];
        xs[k] = xs[n];
        ys[k] = ys[n];
        return;
      }
    }
  }
}
