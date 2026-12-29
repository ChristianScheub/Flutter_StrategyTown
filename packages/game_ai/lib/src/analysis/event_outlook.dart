import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';

/// Random events, judged the way a careful player judges them: from the
/// same weather report a human reads ([EventRules.upcoming]) and what is
/// running now ([EventRules.activeFor]).
///
/// Each answer has a name of its own, so it can be switched off on its own
/// ([AiExperiment.off]):
///  * `evPlague`: Medicine first when a plague is announced; from the warning
///    on the wounded go into a city (one with housing first) to heal there.
///  * `evFood`: food that a drought would spoil, or a rich harvest brings in,
///    is turned into soldiers.
///  * `evFlood`: nothing is built on land an announced flood will cover; farms
///    go on the fertile mud a flood leaves behind.
///  * `evCrater`: miners go for the iron of a meteorite's crater.
///  * `evWar`: an enemy whose army an event has just hurt is attacked sooner.
///  * `evDam`: a player a flood threatens researches Hydraulics, and an
///    architect builds a dam on the river where it keeps most of its
///    buildings dry (rivers only: a dam on the coast would shut the harbours).
///  * `evSword`: the bearer of an enemy's magic sword is the first target.
///  * `evFind`: a fighter goes for a ruin of its own once one has been seen
///    (not before, and not while a war is on).
class EventOutlook {
  EventOutlook._();

  /// The answers every computer player plays, on every level (each can be
  /// switched off for a comparison with [AiExperiment.off]); others would
  /// only be played on trial.
  static const Set<String> adopted = {
    'evPlague', 'evFood', 'evFlood', 'evCrater', 'evDam', 'evFind', 'evWar', 'evSword',
  };

  /// Whether [player] plays the answer [name] (events must be on).
  static bool on(GameState state, String player, String name) =>
      state.eventFrequency.isOn &&
      (adopted.contains(name) ? AiExperiment.on(name) : AiExperiment.trial(player, name));

  /// An event of [kind] that may still come (announced, not called off).
  static EventForecast? coming(GameState state, String player, EventKind kind) {
    for (final f in EventReport.of(state, player)) {
      if (f.kind == kind && f.affected && (!f.certain || f.happens)) return f;
    }
    return null;
  }

  static bool running(GameState state, String player, EventKind kind) {
    for (final e in state.events.effects) {
      if (e.kind == kind && e.player == player && e.runsIn(state.turn)) return true;
    }
    return false;
  }

  // ---- plague ----------------------------------------------------------------

  /// A plague is announced or runs: Medicine is worth more now.
  static bool wantsMedicine(GameState state, String player) =>
      on(state, player, 'evPlague') &&
      (running(state, player, EventKind.plague) || coming(state, player, EventKind.plague) != null);

  // ---- food ------------------------------------------------------------------

  /// Extra soldiers to train this round: food that a full drought starting
  /// next round would spoil (no granary), or the surplus of a rich harvest.
  static int extraSoldiers(GameState state, String player) {
    if (!on(state, player, 'evFood')) return 0;
    for (final f in EventReport.of(state, player)) {
      if (f.kind != EventKind.drought || !f.certain || !f.happens || f.mild || !f.affected) continue;
      final spoil = EventRules.spoilEstimate(state, player);
      if (spoil >= 60) return (spoil ~/ 60).clamp(1, 4);
    }
    if (running(state, player, EventKind.richHarvest)) return 1;
    return 0;
  }

  /// The food the trainer keeps back may be spent when it would spoil anyway.
  static bool spendFood(GameState state, String player) {
    if (!on(state, player, 'evFood')) return false;
    for (final f in EventReport.of(state, player)) {
      if (f.kind == EventKind.drought && f.certain && f.happens && !f.mild && f.affected) {
        return EventRules.spoilEstimate(state, player) > 0;
      }
    }
    return false;
  }

  // ---- flood -----------------------------------------------------------------

  /// [EventReport.floodSite], where [player] plays the answer at all.
  static bool floodSite(GameState state, String player, Position p) =>
      on(state, player, 'evFlood') && EventReport.floodSite(state, player, p);

  /// Farms: the fertile mud of a flood first.
  static bool mudFirst(GameState state, String player) =>
      on(state, player, 'evFlood') && state.events.terrain.isNotEmpty;

  static bool mud(GameState state, Tile t) => TerrainEvents.hasMud(state, t.position);

  // ---- dams ------------------------------------------------------------------

  /// A flood is announced, or has struck [player] before.
  static bool floodThreat(GameState state, String player) {
    if (coming(state, player, EventKind.flood) != null) return true;
    for (final e in state.events.log) {
      if (e.kind == EventKind.flood && e.player == player && e.phase == 'started') return true;
    }
    return false;
  }

  /// Hydraulics is worth more: a flood threatens and a river runs near.
  static bool wantsHydraulics(GameState state, String player) {
    if (!on(state, player, 'evDam') || !floodThreat(state, player)) return false;
    final home = EventRules.homeCity(state, player);
    return home != null && TerrainEvents.scan(state, home.position).rivers.isNotEmpty;
  }

  /// The least buildings a dam must keep dry to be worth it.
  static const int damWorth = 3;

  /// The best place for a dam of [player]: a river tile, still water and free,
  /// with land beside it, that keeps the most of its buildings out of the
  /// flood (those not kept dry by a dam yet); null when none keeps [damWorth].
  static Position? damSite(GameState state, String player) {
    if (!on(state, player, 'evDam') || !state.researchOf(player).completed.contains('hydraulics')) return null;
    if (!floodThreat(state, player)) return null;
    final home = EventRules.homeCity(state, player);
    if (home == null) return null;
    final dams = TerrainEvents.damsOf(state);
    final exposed = <Position>[
      for (final b in state.buildings)
        if (b.ownerID == player &&
            b.type != BuildingType.cityCenter &&
            b.type != BuildingType.dam &&
            (state.map.getTile(b.position).type == TileType.grass || state.map.getTile(b.position).type == TileType.forest) &&
            !TerrainEvents.protectedBy(dams, b.position))
          b.position,
    ];
    if (exposed.length < damWorth) return null;
    final taken = {for (final b in state.buildings) b.position, for (final u in state.units) u.position};
    Position? best;
    var most = damWorth - 1;
    for (final r in TerrainEvents.scan(state, home.position).rivers) {
      final t = state.map.getTile(r);
      if (t.type != TileType.water || t.hasBuilding || taken.contains(r) || TerrainEvents.isFlooded(state, r)) continue;
      if (BuildRules.zoneError(state, player, BuildingType.dam, r) != null) continue; // another player's water
      var n = 0;
      for (final p in exposed) {
        if (p.manhattanDistance(r) <= TerrainEvents.damReach) n++;
      }
      if (n > most) {
        most = n;
        best = r;
      }
    }
    return best;
  }

  /// An architect to build the dam with (the trainer asks).
  static bool wantsArchitect(GameState state, String player) =>
      damSite(state, player) != null &&
      !state.units.any((u) => u.ownerID == player && u.type == UnitType.architect);

  // ---- crater ----------------------------------------------------------------

  /// A crater: a mountain with at least the iron a meteorite leaves.
  static bool crater(Tile t) =>
      t.type == TileType.mountain && t.resourceType == ResourceType.iron && t.resourceAmount >= TerrainEvents.craterIron;

  static bool craterFirst(GameState state, String player) =>
      on(state, player, 'evCrater') && state.events.log.any((e) => e.kind == EventKind.meteor);

  // ---- the sword -------------------------------------------------------------

  /// What is added to the value of attacking [e]: much when it carries an
  /// enemy's magic sword (its fall leaves the sword lying, and the attack of
  /// everything round it is doubled while it lives).
  static double targetBonus(GameState state, String player, Unit e) {
    if (state.events.sites.isEmpty || e.type != UnitType.commander || !on(state, player, 'evSword')) return 0;
    for (final site in state.events.sites) {
      if (site.kind == EventKind.sword && site.carrier == e.id && site.player != player && state.turn <= site.until) return 8;
    }
    return 0;
  }

  // ---- war -------------------------------------------------------------------

  /// How many rounds after an event an enemy counts as weakened.
  static const int window = 4;

  /// Units of [player] events have hurt in the last [window] rounds.
  static int hurtRecently(GameState state, String player) {
    var n = 0;
    final log = state.events.log;
    for (var i = log.length - 1; i >= 0; i--) {
      final e = log[i];
      if (e.round < state.turn - window) break;
      if (e.player != player) continue;
      if ((e.kind == EventKind.plague && e.phase == 'started') ||
          (e.kind == EventKind.flood && e.phase == 'hit') ||
          (e.kind == EventKind.meteor && e.phase == 'struck')) {
        n += e.amount;
      }
    }
    return n;
  }

  /// What is added to the aggressiveness: an enemy (at war) that events have
  /// hurt clearly more than [player].
  static double aggression(GameState state, String player, Iterable<String> enemies) {
    if (!on(state, player, 'evWar') || state.events.log.isEmpty) return 0;
    final mine = hurtRecently(state, player);
    for (final o in enemies) {
      final theirs = hurtRecently(state, o);
      if (theirs >= 3 && theirs >= 2 * mine + 2) return 0.2;
    }
    return 0;
  }
}
