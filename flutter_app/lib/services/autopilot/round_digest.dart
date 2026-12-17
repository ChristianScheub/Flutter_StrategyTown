import 'package:game_core/game_core.dart';

/// What the computer logic did for the player in one round, worked out from the
/// game before and after it: only what happened, not why. Pure.
class RoundDigest {
  final int round;

  /// Units trained, by unit name.
  final Map<String, int> trained;

  /// Buildings built, by building name.
  final Map<String, int> built;

  /// Names of the technologies started and finished.
  final List<String> researchStarted;
  final List<String> researchDone;

  /// How many of the player's units changed place.
  final int moved;

  /// Units of the player lost, and units of others gone from the map.
  final int lost;
  final int enemiesGone;

  /// Cities of the player before and after.
  final int citiesBefore, citiesAfter;

  /// Changes of relations: "Rival 1: peace → war".
  final List<String> diplomacy;

  /// Resource change over the turn (after minus before).
  final Map<ResourceType, int> resources;

  /// Fighters of others standing near the player's cities, by owner name.
  final Map<String, int> threats;

  const RoundDigest({
    required this.round,
    this.trained = const {},
    this.built = const {},
    this.researchStarted = const [],
    this.researchDone = const [],
    this.moved = 0,
    this.lost = 0,
    this.enemiesGone = 0,
    this.citiesBefore = 0,
    this.citiesAfter = 0,
    this.diplomacy = const [],
    this.resources = const {},
    this.threats = const {},
  });

  /// How near (tiles) a fighter of another player counts as a threat to a city.
  static const int nearCity = 6;

  bool get isEmpty =>
      trained.isEmpty &&
      built.isEmpty &&
      researchStarted.isEmpty &&
      researchDone.isEmpty &&
      moved == 0 &&
      lost == 0 &&
      enemiesGone == 0 &&
      citiesBefore == citiesAfter &&
      diplomacy.isEmpty;

  /// What changed for [me] between [before] and [after].
  static RoundDigest between(GameState before, GameState after, String me) {
    String unitName(UnitType t) => UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: '').spec.name;
    final knownUnits = {for (final u in before.units) u.id: u};
    final trained = <String, int>{};
    var moved = 0;
    for (final u in after.units) {
      if (u.ownerID != me) continue;
      final was = knownUnits[u.id];
      if (was == null) {
        trained[unitName(u.type)] = (trained[unitName(u.type)] ?? 0) + 1;
      } else if (was.position != u.position) {
        moved++;
      }
    }
    final afterIds = {for (final u in after.units) u.id};
    final lost = before.units.where((u) => u.ownerID == me && !afterIds.contains(u.id)).length;
    final enemiesGone = before.units.where((u) => u.ownerID != me && !afterIds.contains(u.id)).length;

    final knownBuildings = {for (final b in before.buildings) b.id};
    final built = <String, int>{};
    for (final b in after.buildings) {
      if (b.ownerID == me && !knownBuildings.contains(b.id)) {
        final name = BuildingSpecs.of(b.type).name;
        built[name] = (built[name] ?? 0) + 1;
      }
    }

    String tech(String id) => TechTree.standard.byId(id)?.name ?? id;
    final r0 = before.researchOf(me), r1 = after.researchOf(me);
    final startedIds = {for (final a in r1.active.values) a.techId}..removeAll({for (final a in r0.active.values) a.techId});
    final doneIds = r1.completed.difference(r0.completed);

    final diplomacy = <String>[];
    for (final other in after.playerManager.playerIds) {
      if (other == me) continue;
      final a = before.diplomacy.status(me, other), b = after.diplomacy.status(me, other);
      if (a != b) {
        diplomacy.add('${after.playerManager.getPlayer(other)?.name ?? other}: ${a.name} → ${b.name}');
      }
    }

    final resources = <ResourceType, int>{};
    final rb = before.getPlayerResources(me), ra = after.getPlayerResources(me);
    for (final t in ResourceType.values) {
      final d = ra.getAmount(t) - rb.getAmount(t);
      if (d != 0) resources[t] = d;
    }

    final cities = [
      for (final b in after.buildings)
        if (b.ownerID == me && b.type == BuildingType.cityCenter) b.position,
    ];
    final threats = <String, int>{};
    for (final u in after.units) {
      if (u.ownerID == me || !u.isCombatUnit) continue;
      if (after.diplomacy.status(me, u.ownerID) != DiplomaticStatus.war) continue;
      if (cities.any((c) => c.manhattanDistance(u.position) <= nearCity)) {
        final name = after.playerManager.getPlayer(u.ownerID)?.name ?? u.ownerID;
        threats[name] = (threats[name] ?? 0) + 1;
      }
    }

    return RoundDigest(
      round: before.turn,
      trained: trained,
      built: built,
      researchStarted: [for (final id in startedIds) tech(id)]..sort(),
      researchDone: [for (final id in doneIds) tech(id)]..sort(),
      moved: moved,
      lost: lost,
      enemiesGone: enemiesGone,
      citiesBefore: before.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter).length,
      citiesAfter: cities.length,
      diplomacy: diplomacy,
      resources: resources,
      threats: threats,
    );
  }

  /// The digest as readable lines, grouped per area (what only).
  List<(String, String)> lines() {
    String list(Map<String, int> m) => m.entries.map((e) => '${e.value} × ${e.key}').join(', ');
    return [
      if (trained.isNotEmpty) ('Training', list(trained)),
      if (built.isNotEmpty) ('Building', list(built)),
      if (researchStarted.isNotEmpty || researchDone.isNotEmpty)
        (
          'Research',
          [
            if (researchStarted.isNotEmpty) 'started ${researchStarted.join(', ')}',
            if (researchDone.isNotEmpty) 'finished ${researchDone.join(', ')}',
          ].join('; ')
        ),
      if (moved > 0 || lost > 0 || enemiesGone > 0)
        (
          'Army and units',
          [
            if (moved > 0) '$moved ${moved == 1 ? 'unit' : 'units'} moved',
            if (lost > 0) '$lost lost',
            if (enemiesGone > 0) '$enemiesGone of the others gone',
          ].join(', ')
        ),
      if (citiesBefore != citiesAfter) ('Cities', '$citiesBefore → $citiesAfter'),
      if (diplomacy.isNotEmpty) ('Diplomacy', diplomacy.join('; ')),
    ];
  }
}
