import 'dart:math';

import '../models/buildings/building.dart';
import '../models/buildings/city_center.dart';
import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/game/text_ref.dart';
import '../models/map/position.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'combat_rules.dart';
import 'fog_of_war.dart';
import 'city_area.dart';
import 'era_rules.dart';
import 'heal_zones.dart';
import 'research_rules.dart';
import 'terrain_events.dart';
import 'trade_rules.dart';
import 'upkeep_rules.dart';

/// What the weather report says about one coming event, for one player.
class EventForecast {
  final EventKind kind;

  /// The round the event starts in.
  final int start;

  /// How many rounds it lasts (0: it happens once).
  final int rounds;

  /// The chance the report shows (the schedule is drawn from the world seed;
  /// one round before, the report knows whether it comes).
  final double chance;

  /// One round before the start: it is settled whether it comes.
  final bool certain;

  /// Only meaningful when [certain]: whether the event comes.
  final bool happens;

  /// A drought that is only a mild one (no spoilage), because the player has
  /// no remedy for the full one yet.
  final bool mild;

  /// What is left of the yield (drought, rich harvest) or the share of health
  /// lost (plague), in percent.
  final int value;

  /// Whether it touches the player at all (it needs a city or units).
  final bool affected;

  /// Why it does not touch the player (empty when it does).
  final String why;

  /// [why] as a key and values, for other languages; null when [why] is empty.
  final TextRef? whyRef;

  /// The player's cities in the region.
  final List<String> cityIds;

  const EventForecast({
    required this.kind,
    required this.start,
    required this.rounds,
    required this.chance,
    required this.certain,
    required this.happens,
    required this.mild,
    required this.value,
    required this.affected,
    required this.cityIds,
    this.why = '',
    this.whyRef,
  });

  /// The key a choice for this event is saved under.
  String keyFor(String player) => EventRules.choiceKey(kind, start, player);

  /// It was announced, and then called off.
  bool get calledOff => certain && !happens;
}

/// Something the weather report suggests doing about a coming event.
enum AdviceKind {
  buildGranary,
  useMarket,
  spendStock,
  bringHome,
  buildHousing,
  researchMedicine,
  explore,
  sendCommander,
  buildDam,
  moveUnits,
  keepWatch,
}

class EventAdvice {
  final AdviceKind kind;

  /// What to do, in a short sentence.
  final String text;

  /// [text] as a key and values, for other languages.
  final TextRef? textRef;

  /// Whether it can be done now. If not, [reason] says what is missing.
  final bool possible;

  /// Already so (a granary stands): shown as good news.
  final bool done;
  final String reason;

  /// [reason] as a key and values, for other languages; null when [reason] is empty.
  final TextRef? reasonRef;

  /// Where to look (a city, the market ...), if there is a place.
  final Position? at;
  final BuildingType? building;

  const EventAdvice(this.kind, this.text,
      {this.textRef,
      this.possible = true,
      this.done = false,
      this.reason = '',
      this.reasonRef,
      this.at,
      this.building});
}

/// One event that is planned: what, when, with what chance, and whether the
/// dice say it comes.
class PlannedEvent {
  final EventKind kind;
  final int round;
  final double chance;
  final bool happens;
  const PlannedEvent(this.kind, this.round, this.chance, this.happens);
}

/// Random events: weather (drought, rich harvest), a plague, ruins with a
/// technology or a magic sword. Everything is worked out from the world seed,
/// the round and the player (no random stream is used up), so a game and its
/// replay agree, and every player gets the same lot ("the same lot for all").
/// With events off nothing of it runs, and the game is what it always was.
class EventRules {
  EventRules._();

  // ---- tuning ----------------------------------------------------------------

  /// How many rounds ahead the report looks.
  static const int foresight = 3;

  /// The radius of a weather region around the player's capital.
  static const int regionRadius = 14;

  static const int droughtRounds = 6;
  static const int mildDroughtRounds = 4;
  static const int harvestRounds = 5;
  static const int plagueRounds = 3;
  static const int swordRounds = 15;

  /// What is left of the yield in a drought (-40%), a mild drought (-25%)
  /// and what a rich harvest gives (+30%), in percent.
  static const int droughtValue = 60;
  static const int mildDroughtValue = 75;
  static const int harvestValue = 130;

  /// The share of the food stock that spoils at the start of a full drought,
  /// and how many rounds of upkeep stay whatever happens.
  static const int spoilPercent = 30;
  static const int spoilKeepRounds = 5;

  /// A drought is a full one from this round, or once the player has reached
  /// the era of the remedies ([EraRules.remediesEra], era III); before, only a mild one.
  static const int fullFromRound = 60;

  /// The plague: reach in tiles, and the share of the health lost.
  static const int plagueRadius = 4;
  static const int plagueLoss = 20;
  static const int plagueLossMedicine = 15;
  static const int plagueLossModern = 10;

  /// While the plague runs, units in a city with housing heal this much more.
  static const double plagueHousingBonus = 0.10;

  /// The sword: reach around its bearer, and the factor on the attack.
  static const int swordRadius = 3;
  static const double swordFactor = 2.0;

  /// A ruin lies this far from the capital, and at least [ruinClearance] from
  /// every unit and building of the player (out of sight).
  static const int ruinMin = 14;
  static const int ruinMax = 24;
  static const int ruinClearance = 13;

  /// How far a unit or building sees a ruin.
  static const int sight = 12;

  /// Rounds between the start of a heavy event and the start of the next.
  static const int heavyGap = droughtRounds + 4;

  /// The rounds between two chances for an event.
  static int spacing(EventFrequency f) => switch (f) {
        EventFrequency.off => 0,
        EventFrequency.rare => 14,
        EventFrequency.normal => 7,
        EventFrequency.wild => 2,
      };

  static const rogueAiRounds = 3;
  static const rogueAiResearchLoss = 2;

  static bool _rogueAiTarget(GameState state, String player) =>
      state.researchOf(player).completed.contains('artificial_intelligence') &&
      state.buildings.any((b) => b.ownerID == player && b.type == BuildingType.dataCentre);

  static double chanceOf(EventKind k) => switch (k) {
        EventKind.drought => 0.70,
        EventKind.richHarvest => 0.55,
        EventKind.plague => 0.35,
        EventKind.find => 0.40,
        EventKind.sword => 0.30,
        EventKind.flood => 0.45,
        EventKind.meteor => 1.0,
        EventKind.fog => 0.60,
        EventKind.rogueAi => 0.35,
      };

  static int _weightOf(EventKind k) => switch (k) {
        EventKind.drought => 3,
        EventKind.richHarvest => 3,
        EventKind.plague => 2,
        EventKind.find => 2,
        EventKind.sword => 1,
        EventKind.flood => 2,
        EventKind.meteor => 0,
        EventKind.fog => 2,
        EventKind.rogueAi => 1,
      };

  /// The first round a kind may happen in.
  static int firstRoundOf(EventKind k) => switch (k) {
        EventKind.drought => 10,
        EventKind.richHarvest => 10,
        EventKind.plague => 30,
        EventKind.find => 10,
        EventKind.sword => 25,
        EventKind.flood => 20,
        EventKind.meteor => TerrainEvents.skyFirstRound,
        EventKind.fog => 10,
        EventKind.rogueAi => 60,
      };

  // ---- the schedule ----------------------------------------------------------

  static int _mix(int h, int v) {
    h = ((h ^ (v & 0x7fffffff)) * 40503) & 0x7fffffff;
    return (h ^ (h >> 13)) & 0x7fffffff;
  }

  /// A number drawn from the world seed and the given parts, small enough to
  /// stay exact on the web.
  static int hash(GameState state, List<int> parts) {
    var h = _mix(0x2545, state.map.seed);
    for (final p in parts) {
      h = _mix(h, p);
    }
    return h;
  }

  /// A hash of a text that is the same on every run and platform.
  static int _strHash(String text) {
    var h = 7;
    for (final c in text.codeUnits) {
      h = _mix(h, c);
    }
    return h;
  }

  static Random _rng(GameState state, List<int> parts) => Random(hash(state, parts));

  static int _slotOffset(GameState state, int spacing) => hash(state, const [17]) % spacing;

  /// The event the dice put in the slot at [round], or null (no slot, or no
  /// event may happen in it).
  static PlannedEvent? plan(GameState state, int round) {
    final sp = spacing(state.eventFrequency);
    if (sp == 0 || round < 2) return null;
    final offset = _slotOffset(state, sp);
    if ((round - offset) % sp != 0) return null;
    final k = (round - offset) ~/ sp;
    final raw = _raw(state, k, round);
    if (raw == null) return null;
    if (raw.kind.isHeavy) {
      // No second heavy event too soon after a heavy one.
      var back = k - 1;
      while (back >= 0) {
        final r = offset + back * sp;
        if (round - r >= heavyGap) break;
        final before = _raw(state, back, r);
        if (before != null && before.kind.isHeavy && before.happens) return null;
        back--;
      }
    }
    return raw;
  }

  static PlannedEvent? _raw(GameState state, int k, int round) {
    if (round < 2) return null;
    // Meteorites have a raster of their own (see TerrainEvents.strikeAt); fog
    // only means something in a game with fog of war.
    final kinds = [
      for (final kind in EventKind.values)
        if (firstRoundOf(kind) <= round && kind != EventKind.meteor && (kind != EventKind.fog || state.fogOfWar)) kind,
    ];
    if (kinds.isEmpty) return null;
    var total = 0;
    for (final kind in kinds) {
      total += _weightOf(kind);
    }
    var roll = _rng(state, [101, k]).nextInt(total);
    var picked = kinds.last;
    for (final kind in kinds) {
      roll -= _weightOf(kind);
      if (roll < 0) {
        picked = kind;
        break;
      }
    }
    final chance = chanceOf(picked);
    final happens = _rng(state, [102, k]).nextDouble() < chance;
    return PlannedEvent(picked, round, chance, happens);
  }

  // ---- players ---------------------------------------------------------------

  static Iterable<String> _players(GameState state) =>
      state.playerManager.playerIds.where((id) => !state.isEliminated(id));

  static List<CityCenter> _cities(GameState state, String player) => [
        for (final b in state.buildings)
          if (b is CityCenter && b.ownerID == player) b,
      ];

  /// The city a weather region is drawn around: the capital, or the first city.
  static CityCenter? homeCity(GameState state, String player) {
    final capital = CityArea.capitalOf(state, player);
    if (capital != null) return capital;
    for (final b in state.buildings) {
      if (b is CityCenter && b.ownerID == player) return b;
    }
    return null;
  }

  /// Whether [player]'s units can be taken ill: land units that are not on a boat.
  static bool _canFall(GameState state, Unit u) =>
      !u.isNaval && !u.isAir && !state.isEmbarked(u.id);

  /// The era of the best technology a player has (a find may leave gaps, so
  /// this can be lower than the era that is open to it, [EraRules.eraOf]).
  /// A find ("Fund") gives a technology of this era or an earlier one.
  static int eraOf(GameState state, String player) {
    var era = 1;
    for (final id in state.researchOf(player).completed) {
      final t = TechTree.standard.byId(id);
      if (t != null && t.era > era) era = t.era;
    }
    return era;
  }

  /// Whether the player has the means against the full events (round 60, or era III: [EraRules.remediesEra]).
  static bool remediesOpen(GameState state, String player) =>
      state.turn >= fullFromRound || ResearchRules.eraUnlocked(state, player, EraRules.remediesEra);

  static String choiceKey(EventKind kind, int start, String player) => '${kind.name}@$start|$player';

  // ---- reading the effects ---------------------------------------------------

  /// What is left of a farm's yield at [p] for [player], as a factor (1.0:
  /// nothing changes). Cheap when nothing runs.
  static double foodFactor(GameState state, String player, Position p) {
    if (!state.events.touchesFood) return 1.0;
    var f = 1.0;
    for (final e in state.events.effects) {
      if (e.player != player || !e.runsIn(state.turn)) continue;
      if (e.kind != EventKind.drought && e.kind != EventKind.richHarvest) continue;
      if (p.manhattanDistance(Position(x: e.x, y: e.y)) > e.radius) continue;
      f *= e.value / 100;
    }
    if (state.events.terrain.isNotEmpty) {
      // A farm under water yields nothing; one on the mud of a flood yields more.
      if (TerrainEvents.isFlooded(state, p)) return 0.0;
      if (TerrainEvents.hasMud(state, p)) f *= TerrainEvents.mudFactor;
    }
    return f;
  }

  /// A token for what [foodFactor] of [player] depends on (it changes when
  /// the weather does, without any building changing).
  static String foodKey(GameState state, String player) {
    if (!state.events.touchesFood) return '';
    final b = StringBuffer();
    for (final e in state.events.effects) {
      if (e.player == player && e.runsIn(state.turn) && (e.kind == EventKind.drought || e.kind == EventKind.richHarvest)) {
        b.write('${e.id};');
      }
    }
    // The water and the mud change from round to round.
    if (state.events.terrain.isNotEmpty) b.write('t${state.turn};');
    return b.toString();
  }

  /// Whether a plague runs for [player] now.
  static bool plagueActive(GameState state, String player) {
    if (state.events.effects.isEmpty) return false;
    for (final e in state.events.effects) {
      if (e.kind == EventKind.plague && e.player == player && e.runsIn(state.turn)) return true;
    }
    return false;
  }

  /// The effects of [player] that run now.
  static List<ActiveEffect> activeFor(GameState state, String player) => [
        for (final e in state.events.effects)
          if ((e.player == player || e.player == '*') && e.kind != EventKind.meteor && e.runsIn(state.turn)) e,
      ];

  /// A plague: units away from their cities do not recover ([zones] of [state], worked out once by the caller).
  static bool healBlocked(GameState state, Unit u, HealZones zones) => plagueActive(state, u.ownerID) && !zones.atOwnCentre(u);

  /// A plague: units in a city with housing recover faster.
  static double healBonus(GameState state, Unit u) {
    if (!plagueActive(state, u.ownerID)) return 0;
    final city = _cityOf(state, u);
    if (city == null) return 0;
    final area = CityArea.of(state);
    for (final b in state.buildings) {
      if (b.type == BuildingType.housing && b.ownerID == u.ownerID && area.homeCityOf(u.ownerID, b.position)?.id == city.id) {
        return plagueHousingBonus;
      }
    }
    return 0;
  }

  static CityCenter? _cityOf(GameState state, Unit u) {
    for (final b in state.buildings) {
      if (b is CityCenter && b.ownerID == u.ownerID && b.position.manhattanDistance(u.position) <= 1) return b;
    }
    return null;
  }

  /// The factor on the attack of [attacker] from the magic sword: doubled
  /// within [swordRadius] tiles of the commander who carries it.
  static double attackFactor(GameState state, Unit attacker) {
    if (state.events.sites.isEmpty) return 1.0;
    if (attacker.type == UnitType.virtualTower) return 1.0;
    for (final s in state.events.sites) {
      if (s.kind != EventKind.sword || s.carrier == null || s.player != attacker.ownerID) continue;
      if (state.turn > s.until) continue;
      final bearer = GameState.unitById(state.units, s.carrier!);
      if (bearer == null) continue;
      if (bearer.position.manhattanDistance(attacker.position) <= swordRadius) return swordFactor;
    }
    return 1.0;
  }

  /// The sword [player] carries now, or null.
  static FindSite? swordOf(GameState state, String player) {
    for (final s in state.events.sites) {
      if (s.kind == EventKind.sword && s.player == player && s.carrier != null && state.turn <= s.until) return s;
    }
    return null;
  }

  /// The ruins [player] knows of: those it has seen, or sees now.
  static List<FindSite> visibleSites(GameState state, String player) => [
        for (final s in state.events.sites)
          if (s.player == player && (s.seen || _seenNow(state, s))) s,
      ];

  static bool _seenNow(GameState state, FindSite s) {
    // In a fog (an event) everything sees half as far, a ruin too.
    final sight = state.events.effects.isEmpty ? EventRules.sight : min(EventRules.sight, Vision.sightOf(state));
    final sx = s.x, sy = s.y, player = s.player;
    // The distance first (a few numbers), the owner only for what is near.
    final units = state.units;
    for (var i = 0, n = units.length; i < n; i++) {
      final u = units[i], q = u.position;
      if ((q.x - sx).abs() + (q.y - sy).abs() <= sight && u.ownerID == player) return true;
    }
    final buildings = state.buildings;
    for (var i = 0, n = buildings.length; i < n; i++) {
      final b = buildings[i], q = b.position;
      if ((q.x - sx).abs() + (q.y - sy).abs() <= sight && b.ownerID == player) return true;
    }
    return false;
  }

  // ---- the report ------------------------------------------------------------

  /// What the weather report shows [player]: the events starting in the next
  /// [foresight] rounds, soonest first.
  static List<EventForecast> upcoming(GameState state, String player) {
    if (!state.eventFrequency.isOn) return const [];
    final out = <EventForecast>[];
    for (var r = state.turn + 1; r <= state.turn + foresight; r++) {
      final p = plan(state, r);
      if (p == null) continue;
      out.add(_forecast(state, player, p));
    }
    // Meteorites: the rings are on the map two rounds ahead, and it is sure.
    final byRound = <int, List<ActiveEffect>>{};
    for (final e in TerrainEvents.coming(state)) {
      (byRound[e.start] ??= []).add(e);
    }
    for (final start in byRound.keys.toList()..sort()) {
      out.add(_meteorForecast(state, player, start, byRound[start]!));
    }
    return out;
  }

  static EventForecast _meteorForecast(GameState state, String player, int start, List<ActiveEffect> strikes) {
    final impact = meteorImpact(state, player, strikes);
    final mine = strikes.any((e) => e.player == player);
    final affected = mine || impact.units > 0 || impact.buildings > 0;
    return EventForecast(
      kind: EventKind.meteor,
      start: start,
      rounds: 0,
      chance: 1.0,
      certain: true,
      happens: true,
      mild: false,
      value: strikes.length,
      affected: affected,
      cityIds: const [],
      why: affected ? '' : 'None of the rings is near anything of yours',
      whyRef: affected ? null : const TextRef('eventForecast:noRingNearYou'),
    );
  }

  /// What the strikes of [strikes] would hit that is [player]'s.
  static MeteorImpact meteorImpact(GameState state, String player, List<ActiveEffect> strikes) {
    var units = 0, buildings = 0, cities = 0;
    Position? firstUnit, firstBuilding;
    bool inRing(Position p) {
      for (final e in strikes) {
        if (p.manhattanDistance(Position(x: e.x, y: e.y)) <= e.radius) return true;
      }
      return false;
    }

    for (final u in state.units) {
      if (u.ownerID != player || u.isAir || state.isEmbarked(u.id)) continue;
      if (inRing(u.position)) {
        units++;
        firstUnit ??= u.position;
      }
    }
    for (final b in state.buildings) {
      if (b.ownerID != player || !inRing(b.position)) continue;
      buildings++;
      if (b.type == BuildingType.cityCenter) cities++;
      firstBuilding ??= b.position;
    }
    return MeteorImpact(units, buildings, cities, firstUnit, firstBuilding);
  }

  static EventForecast _forecast(GameState state, String player, PlannedEvent p) {
    final certain = p.round - state.turn <= 1;
    final home = homeCity(state, player);
    var mild = false;
    var rounds = 0;
    var value = 0;
    switch (p.kind) {
      case EventKind.drought:
        mild = !remediesOpenAt(state, player, p.round);
        rounds = mild ? mildDroughtRounds : droughtRounds;
        value = mild ? mildDroughtValue : droughtValue;
      case EventKind.richHarvest:
        rounds = harvestRounds;
        value = harvestValue;
      case EventKind.plague:
        rounds = plagueRounds;
        value = _plagueLoss(state, player);
      case EventKind.flood:
        final plan = TerrainEvents.planFor(state, player, p.round);
        rounds = plan.isEmpty ? 0 : 2 * plan.peak;
        value = plan.peak;
        mild = plan.surge;
      case EventKind.fog:
        rounds = TerrainEvents.fogRounds;
        value = TerrainEvents.fogSight;
      case EventKind.rogueAi:
        rounds = rogueAiRounds;
        value = rogueAiResearchLoss;
      case EventKind.find:
      case EventKind.sword:
      case EventKind.meteor:
        break;
    }
    var why = '';
    TextRef? whyRef;
    if (p.kind == EventKind.flood) {
      if (!remediesOpenAt(state, player, p.round)) {
        why = 'It cannot reach you before round $fullFromRound or era ${EraRules.romanOf(EraRules.remediesEra)}';
        whyRef = TextRef('eventForecast:floodNotBefore',
            {'round': fullFromRound, 'era': EraRules.romanOf(EraRules.remediesEra)});
      } else if (TerrainEvents.planFor(state, player, p.round).isEmpty) {
        why = 'No river or coast within ${TerrainEvents.scanRadius} tiles of your capital';
        whyRef = const TextRef('eventForecast:noWaterNear', {'tiles': TerrainEvents.scanRadius});
      }
    }
    final inRegion = <String>[];
    if (home != null && (p.kind == EventKind.drought || p.kind == EventKind.richHarvest)) {
      for (final c in _cities(state, player)) {
        if (c.position.manhattanDistance(home.position) <= regionRadius) inRegion.add(c.id);
      }
    }
    final affected = switch (p.kind) {
      EventKind.drought || EventKind.richHarvest => home != null,
      EventKind.plague => home != null || state.units.any((u) => u.ownerID == player),
      EventKind.find => home != null,
      EventKind.sword => home != null && (state.playerManager.getPlayer(player)?.isHuman ?? false),
      EventKind.flood => home != null && why.isEmpty,
      EventKind.fog => true,
      EventKind.rogueAi => _rogueAiTarget(state, player),
      EventKind.meteor => true,
    };
    return EventForecast(
      kind: p.kind,
      start: p.round,
      rounds: rounds,
      chance: p.chance,
      certain: certain,
      happens: p.happens,
      mild: mild,
      value: value,
      affected: affected,
      cityIds: inRegion,
      why: why,
      whyRef: whyRef,
    );
  }

  /// Like [remediesOpen], for the round the event starts in.
  static bool remediesOpenAt(GameState state, String player, int round) =>
      round >= fullFromRound || ResearchRules.eraUnlocked(state, player, EraRules.remediesEra);

  /// What a full drought would spoil of [player]'s food stock now.
  static int spoilEstimate(GameState state, String player) {
    if (ResearchRules.hasLandmark(state, player, BuildingType.granary)) return 0;
    final stock = state.getPlayerResources(player).getAmount(ResourceType.food);
    final spoil = stock * spoilPercent ~/ 100;
    final reserve = min(stock, spoilKeepRounds * UpkeepRules.upkeepOf(state, player));
    return stock - spoil < reserve ? stock - reserve : spoil;
  }

  /// The full drought [player] has to decide about now, or null: it is
  /// settled that it comes, and nothing was chosen yet.
  static EventForecast? pendingDecision(GameState state, String player) {
    for (final f in upcoming(state, player)) {
      if (f.kind != EventKind.drought || !f.certain || !f.happens || f.mild || !f.affected) continue;
      if (state.events.choices.containsKey(f.keyFor(player))) continue;
      return f;
    }
    return null;
  }

  /// What [player] chose for [f] ('buyFood' or 'sitOut'), or null.
  static String? choiceFor(GameState state, String player, EventForecast f) =>
      state.events.choices[f.keyFor(player)];

  /// What can be done against [f] (the report's "what you can do"): the
  /// options that are possible and matter now; those that are not, with what
  /// is missing, only when nothing else would help.
  static List<EventAdvice> advice(GameState state, String player, EventForecast f) {
    final all = <EventAdvice>[];
    final cities = _cities(state, player);
    CityCenter? best;
    for (final c in cities) {
      if (best == null || c.level > best.level) best = c;
    }
    final research = state.researchOf(player).completed;
    Building? own(BuildingType t) {
      for (final b in state.buildings) {
        if (b.ownerID == player && b.type == t) return b;
      }
      return null;
    }

    switch (f.kind) {
      case EventKind.drought:
        if (f.mild) break;
        final granary = own(BuildingType.granary);
        if (granary != null) {
          all.add(EventAdvice(AdviceKind.buildGranary, 'Your granary keeps the stock from spoiling',
              textRef: const TextRef('eventAdvice:granaryKeepsStock'), done: true, at: granary.position));
        } else {
          final slots = best == null ? 0 : CityArea.landmarkSlotsFor(best.level);
          final ok = best != null && slots > 0;
          all.add(EventAdvice(AdviceKind.buildGranary, 'Build the granary: the stock will not spoil',
              textRef: const TextRef('eventAdvice:buildGranary'),
              possible: ok,
              reason: best == null ? 'You have no city' : 'Needs a city of level 5',
              reasonRef: TextRef(best == null ? 'eventAdvice:noCity' : 'eventAdvice:needsCityLevel5'),
              at: best?.position,
              building: BuildingType.granary));
        }
        final market = own(BuildingType.market);
        all.add(EventAdvice(AdviceKind.useMarket, 'Trade for food at the market',
            textRef: const TextRef('eventAdvice:tradeForFood'),
            possible: market != null,
            reason: research.contains('trade') ? 'Build a market first' : 'Needs the technology Trade',
            reasonRef:
                TextRef(research.contains('trade') ? 'eventAdvice:buildMarketFirst' : 'eventAdvice:needsTrade'),
            at: market?.position,
            building: BuildingType.market));
        final barracks = own(BuildingType.barracks);
        if (barracks != null && spoilEstimate(state, player) > 0) {
          all.add(EventAdvice(AdviceKind.spendStock, 'Spend food on units before it spoils',
              textRef: const TextRef('eventAdvice:spendBeforeSpoiling'), at: barracks.position));
        }
      case EventKind.richHarvest:
        final market = own(BuildingType.market);
        if (market != null) {
          all.add(EventAdvice(AdviceKind.useMarket, 'Trade the surplus at the market',
              textRef: const TextRef('eventAdvice:tradeSurplus'), at: market.position));
        }
        final barracks = own(BuildingType.barracks);
        if (barracks != null) {
          all.add(EventAdvice(AdviceKind.spendStock, 'Train units: the food will carry them',
              textRef: const TextRef('eventAdvice:trainUnits'), at: barracks.position));
        }
      case EventKind.plague:
        if (best != null) {
          all.add(EventAdvice(AdviceKind.bringHome, 'Bring wounded units into a city: they heal there',
              textRef: const TextRef('eventAdvice:bringWoundedHome'), at: best.position));
        }
        final housing = own(BuildingType.housing);
        all.add(EventAdvice(AdviceKind.buildHousing, 'Housing in a city speeds up healing',
            textRef: const TextRef('eventAdvice:housingHeals'),
            possible: best != null,
            done: housing != null,
            reason: 'You have no city',
            reasonRef: const TextRef('eventAdvice:noCity'),
            at: housing?.position ?? best?.position,
            building: BuildingType.housing));
        if (!research.contains('medicine')) {
          all.add(const EventAdvice(AdviceKind.researchMedicine, 'Research Medicine: the plague hurts less',
              textRef: TextRef('eventAdvice:researchMedicine'), possible: true));
        }
      case EventKind.flood:
        final plan = TerrainEvents.planFor(state, player, f.start);
        final impact = TerrainEvents.impactOf(state, player, plan);
        final dam = own(BuildingType.dam);
        final at = impact.firstBuilding ?? impact.firstUnit ?? (plan.sources.isEmpty ? null : plan.sources.first);
        if (dam != null) {
          all.add(EventAdvice(AdviceKind.buildDam, 'Your dam holds the water back within ${TerrainEvents.damReach} tiles',
              textRef: const TextRef('eventAdvice:damHolds', {'tiles': TerrainEvents.damReach}),
              done: true,
              at: dam.position));
        } else {
          all.add(EventAdvice(AdviceKind.buildDam,
              'Build a dam on the water beside the land you want to keep dry: it holds the flood back within ${TerrainEvents.damReach} tiles',
              textRef: const TextRef('eventAdvice:buildDam', {'tiles': TerrainEvents.damReach}),
              possible: research.contains('hydraulics'),
              reason: 'Needs the technology Hydraulics',
              reasonRef: const TextRef('eventAdvice:needsHydraulics'),
              at: at));
        }
        if (impact.units > 0) {
          all.add(EventAdvice(AdviceKind.moveUnits,
              'Move your ${impact.units} ${impact.units == 1 ? 'unit' : 'units'} off the land that will flood: they would lose half their health',
              textRef: TextRef('eventAdvice:moveOffFlood', const {}, impact.units),
              at: impact.firstUnit));
        }
      case EventKind.meteor:
        final strikes = [for (final e in TerrainEvents.coming(state)) if (e.start == f.start) e];
        final impact = meteorImpact(state, player, strikes);
        if (impact.units > 0) {
          all.add(EventAdvice(AdviceKind.moveUnits,
              'Move your ${impact.units} ${impact.units == 1 ? 'unit' : 'units'} out of the rings: they would lose most of their health',
              textRef: TextRef('eventAdvice:moveOutOfRings', const {}, impact.units),
              at: impact.firstUnit));
        } else {
          all.add(EventAdvice(AdviceKind.moveUnits, 'None of your units stands in a ring',
              textRef: const TextRef('eventAdvice:noUnitInRing'), done: true, at: impact.firstBuilding));
        }
      case EventKind.fog:
        all.add(const EventAdvice(AdviceKind.keepWatch,
            'Keep your army close to home and your scouts safe: you see only half as far',
            textRef: TextRef('eventAdvice:stayCloseInFog')));
      case EventKind.rogueAi:
        all.add(const EventAdvice(AdviceKind.keepWatch, 'Research firewalls to protect your data centres',
            textRef: TextRef('eventAdvice:researchFirewalls')));
      case EventKind.find:
        all.add(const EventAdvice(AdviceKind.explore, 'Send units exploring: a ruin will lie 14 to 24 tiles out',
            textRef: TextRef('eventAdvice:exploreForRuin')));
      case EventKind.sword:
        all.add(const EventAdvice(AdviceKind.sendCommander, 'Explore with a commander: only he can take the sword',
            textRef: TextRef('eventAdvice:sendCommander')));
    }
    final possible = [for (final a in all) if (a.possible || a.done) a];
    return possible.isNotEmpty ? possible : all;
  }

  // ---- choosing --------------------------------------------------------------

  /// [player] settles a coming drought: 'buyFood' (trade for food at the
  /// market as it starts) or 'sitOut'.
  static ActionResult choose(GameState state, String player, String key, String option) {
    EventForecast? f;
    for (final c in upcoming(state, player)) {
      if (c.keyFor(player) == key) f = c;
    }
    if (f == null || f.kind != EventKind.drought || !f.certain || !f.happens || f.mild || !f.affected) {
      return ActionResult.fail(state, ActionError.noSuchEvent);
    }
    if (option != 'buyFood' && option != 'sitOut') return ActionResult.fail(state, ActionError.noSuchEvent);
    if (option == 'buyFood' && _marketOf(state, player) == null) {
      return ActionResult.fail(state, ActionError.noMarket);
    }
    return ActionResult.ok(state.copyWith(events: state.events.copyWith(choices: {...state.events.choices, key: option})));
  }

  static Building? _marketOf(GameState state, String player) {
    for (final b in state.buildings) {
      if (b.ownerID == player && b.type == BuildingType.market) return b;
    }
    return null;
  }

  // ---- the start of a round --------------------------------------------------

  /// The end of a round (the new round is [GameState.turn]): effects that are
  /// over end, the event drawn for this round starts, ruins are taken.
  static GameState endOfRound(GameState state) {
    if (!state.eventFrequency.isOn && state.events.isEmpty) return state;
    var s = state;
    final turn = s.turn;
    final log = <EventLogEntry>[];

    // Effects that are over.
    final keep = <ActiveEffect>[];
    var ended = false;
    for (final e in s.events.effects) {
      if (e.end >= turn) {
        keep.add(e);
      } else {
        ended = true;
        if (e.kind != EventKind.meteor && e.player != '*') {
          log.add(EventLogEntry(round: turn, kind: e.kind, player: e.player, phase: 'ended'));
        }
      }
    }
    // Choices for events that started.
    final choices = {
      for (final e in s.events.choices.entries)
        if (_startOf(e.key) >= turn) e.key: e.value,
    };
    if (ended || choices.length != s.events.choices.length) {
      s = s.copyWith(events: s.events.copyWith(effects: keep, choices: choices));
    }

    // The event of this round.
    if (s.eventFrequency.isOn) {
      final p = plan(s, turn);
      if (p != null && p.happens) s = _start(s, p, log);
    }
    // The water rises, falls and comes back; meteorites land and are announced.
    s = TerrainEvents.advance(s, log);
    if (s.eventFrequency.isOn) {
      s = TerrainEvents.strike(s, log);
      s = TerrainEvents.announceStrikes(s);
    }
    s = _syncSites(s, log, atRoundEnd: true);
    if (log.isNotEmpty) s = s.copyWith(events: s.events.withLog(log));
    return s;
  }

  static int _startOf(String key) {
    final at = key.indexOf('@');
    final bar = key.indexOf('|');
    if (at < 0 || bar < at) return 0;
    return int.tryParse(key.substring(at + 1, bar)) ?? 0;
  }

  /// Starts an event of [kind] now for every player, whatever the schedule
  /// says (tools and tests).
  static GameState forceStart(GameState state, EventKind kind) {
    final log = <EventLogEntry>[];
    var s = state;
    if (kind == EventKind.meteor) {
      final found = TerrainEvents.strikesFor(s, s.turn + TerrainEvents.strikeWarning);
      s = s.copyWith(events: s.events.copyWith(effects: [...s.events.effects, ...found]));
    } else {
      s = _start(s, PlannedEvent(kind, state.turn, 1, true), log);
      s = TerrainEvents.advance(s, log);
    }
    return s.copyWith(events: s.events.withLog(log));
  }

  static GameState _start(GameState state, PlannedEvent p, List<EventLogEntry> log) {
    var s = state;
    final turn = s.turn;
    if (p.kind == EventKind.fog) return TerrainEvents.startFog(s, log);
    for (final player in _players(s)) {
      switch (p.kind) {
        case EventKind.drought:
          s = _startDrought(s, player, log);
        case EventKind.richHarvest:
          final home = homeCity(s, player);
          if (home == null) continue;
          s = _addEffect(s, ActiveEffect(
              id: choiceKey(p.kind, turn, player),
              kind: p.kind,
              player: player,
              start: turn,
              end: turn + harvestRounds - 1,
              x: home.position.x,
              y: home.position.y,
              radius: regionRadius,
              value: harvestValue));
          log.add(EventLogEntry(round: turn, kind: p.kind, player: player, phase: 'started'));
        case EventKind.plague:
          s = _startPlague(s, player, log);
        case EventKind.flood:
          s = TerrainEvents.startFlood(s, player, log);
        case EventKind.find:
        case EventKind.sword:
          s = _placeSite(s, player, p.kind, log);
        case EventKind.rogueAi:
          if (!_rogueAiTarget(s, player) || s.researchOf(player).completed.contains('firewalls')) continue;
          s = _addEffect(s, ActiveEffect(
              id: choiceKey(p.kind, turn, player),
              kind: p.kind,
              player: player,
              start: turn,
              end: turn + rogueAiRounds - 1,
              x: 0,
              y: 0,
              radius: 0,
              value: rogueAiResearchLoss));
          log.add(EventLogEntry(round: turn, kind: p.kind, player: player, phase: 'started'));
        case EventKind.fog:
        case EventKind.meteor:
          break;
      }
    }
    return s;
  }

  static GameState _addEffect(GameState s, ActiveEffect e) =>
      s.copyWith(events: s.events.copyWith(effects: [...s.events.effects, e]));

  static GameState _startDrought(GameState state, String player, List<EventLogEntry> log) {
    final home = homeCity(state, player);
    if (home == null) return state;
    var s = state;
    final turn = s.turn;
    final full = remediesOpen(s, player);
    final droughtEffect = ActiveEffect(
        id: choiceKey(EventKind.drought, turn, player),
        kind: EventKind.drought,
        player: player,
        start: turn,
        end: turn + (full ? droughtRounds : mildDroughtRounds) - 1,
        x: home.position.x,
        y: home.position.y,
        radius: regionRadius,
        value: full ? droughtValue : mildDroughtValue,
        mild: !full);
    s = _addEffect(s, droughtEffect);
    // The water along the shores falls back for a few rounds (not in a flood).
    if (full && !s.events.effects.any((e) => e.kind == EventKind.flood && e.player == player && e.runsIn(turn))) {
      s = TerrainEvents.startDry(s, player, droughtEffect, log);
    }
    var spoiled = 0;
    var bought = 0;
    if (full) {
      final granary = ResearchRules.hasLandmark(s, player, BuildingType.granary);
      spoiled = spoilEstimate(s, player);
      if (spoiled > 0) {
        final res = s.getPlayerResources(player);
        s = s.updatePlayerResources(player, res.subtract(ResourceType.food, spoiled));
      }
      final choice = state.events.choices[choiceKey(EventKind.drought, turn, player)];
      if (choice == 'buyFood') {
        final r = _buyFood(s, player);
        s = r.$1;
        bought = r.$2;
      }
      log.add(EventLogEntry(
          round: turn,
          kind: EventKind.drought,
          player: player,
          phase: 'started',
          detail: granary ? 'granary' : (bought > 0 ? 'bought:$bought' : ''),
          amount: spoiled));
    } else {
      log.add(EventLogEntry(round: turn, kind: EventKind.drought, player: player, phase: 'started', detail: 'mild'));
    }
    return s;
  }

  /// Trades for food at the market what the drought will cost in lost yield:
  /// returns the state after, and the food bought (0: nothing could be done).
  static (GameState, int) _buyFood(GameState state, String player) {
    final market = _marketOf(state, player);
    if (market == null) return (state, 0);
    final res = state.getPlayerResources(player);
    ResourceType? from;
    var most = 0;
    for (final t in const [ResourceType.wood, ResourceType.stone, ResourceType.iron]) {
      final have = res.getAmount(t);
      if (have > most) {
        most = have;
        from = t;
      }
    }
    if (from == null) return (state, 0);
    final lost = UpkeepRules.foodIncome(state, player) * (100 - droughtValue) * droughtRounds ~/ 100;
    var amount = min(lost * TradeRules.rate, most ~/ 2);
    amount -= amount % TradeRules.rate;
    if (amount < TradeRules.rate) return (state, 0);
    final before = res.getAmount(ResourceType.food);
    final r = TradeRules.exchange(state, player, market.id, from, ResourceType.food, amount);
    if (!r.ok) return (state, 0);
    final gained = r.state.getPlayerResources(player).getAmount(ResourceType.food) - before;
    return (r.state, gained);
  }

  static int _plagueLoss(GameState state, String player) {
    final done = state.researchOf(player).completed;
    if (done.contains('modern_medicine')) return plagueLossModern;
    if (done.contains('medicine')) return plagueLossMedicine;
    return plagueLoss;
  }

  static GameState _startPlague(GameState state, String player, List<EventLogEntry> log) {
    // The plague breaks out where most of the player's units are: round a
    // city or an army.
    final mine = [for (final u in state.units) if (u.ownerID == player && _canFall(state, u)) u];
    final cities = _cities(state, player);
    if (cities.isEmpty && mine.isEmpty) return state;
    Position? centre;
    var most = -1;
    int reach(Position c) {
      var n = 0;
      for (final u in mine) {
        if (u.position.manhattanDistance(c) <= plagueRadius) n++;
      }
      return n;
    }

    for (final c in cities) {
      final n = reach(c.position);
      if (n > most) {
        most = n;
        centre = c.position;
      }
    }
    for (final u in mine) {
      final n = reach(u.position);
      if (n > most) {
        most = n;
        centre = u.position;
      }
    }
    final at = centre!;
    final turn = state.turn;
    final loss = _plagueLoss(state, player);
    var s = _addEffect(state, ActiveEffect(
        id: choiceKey(EventKind.plague, turn, player),
        kind: EventKind.plague,
        player: player,
        start: turn,
        end: turn + plagueRounds - 1,
        x: at.x,
        y: at.y,
        radius: plagueRadius,
        value: loss));
    var hurt = 0;
    final units = <Unit>[];
    for (final u in s.units) {
      if (u.ownerID == player && _canFall(s, u) && u.position.manhattanDistance(at) <= plagueRadius) {
        final health = max(1, u.currentHealth - (u.maxHealth * loss / 100).round());
        if (health < u.currentHealth) {
          units.add(withHealth(u, health));
          hurt++;
          continue;
        }
      }
      units.add(u);
    }
    if (hurt > 0) s = s.copyWith(units: units);
    log.add(EventLogEntry(round: turn, kind: EventKind.plague, player: player, phase: 'started', amount: hurt));
    return s;
  }

  static Unit withHealth(Unit u, int health) => u.combatCapability != null
      ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health))
      : (u as CivilianUnit).copyWithBase(currentHealth: health);

  // ---- ruins -----------------------------------------------------------------

  static GameState _placeSite(GameState state, String player, EventKind kind, List<EventLogEntry> log) {
    final turn = state.turn;
    // The sword is for human players (the computer players ignore it).
    if (kind == EventKind.sword && !(state.playerManager.getPlayer(player)?.isHuman ?? false)) return state;
    // One ruin of a kind at a time.
    if (state.events.sites.any((x) => x.player == player && x.kind == kind)) return state;
    final home = homeCity(state, player);
    if (home == null) return state;
    final mine = <Position>[
      for (final u in state.units) if (u.ownerID == player) u.position,
      for (final b in state.buildings) if (b.ownerID == player) b.position,
    ];
    final playerIndex = state.playerManager.playerIds.indexOf(player);
    final rng = _rng(state, [301, turn, playerIndex, kind.index]);
    final occupied = {for (final u in state.units) u.position, for (final b in state.buildings) b.position};
    for (var attempt = 0; attempt < 80; attempt++) {
      final dist = ruinMin + rng.nextInt(ruinMax - ruinMin + 1);
      final dx = rng.nextInt(2 * dist + 1) - dist;
      final dy = (rng.nextBool() ? 1 : -1) * (dist - dx.abs());
      final p = Position(x: home.position.x + dx, y: home.position.y + dy);
      if (occupied.contains(p)) continue;
      if (mine.any((m) => m.manhattanDistance(p) < ruinClearance)) continue;
      final tile = state.map.getTile(p);
      if (!tile.isWalkable || tile.hasBuilding) continue;
      if (state.events.sites.any((x) => x.x == p.x && x.y == p.y)) continue;
      if (CityArea.of(state).cityAt(p) != null) continue;
      final id = 'ruin_${hash(state, [302, turn, playerIndex, kind.index]).toRadixString(36)}';
      final site = FindSite(
          id: id, kind: kind, player: player, x: p.x, y: p.y, left: kind == EventKind.sword ? swordRounds : 0);
      log.add(EventLogEntry(round: turn, kind: kind, player: player, phase: 'started'));
      return state.copyWith(events: state.events.copyWith(sites: [...state.events.sites, site]));
    }
    return state;
  }

  /// The ruins after a command: units that stepped on one take it, a sword
  /// whose bearer fell is left lying, and a ruin that has been seen is noted.
  static GameState afterCommand(GameState state) {
    if (state.events.sites.isEmpty) return state;
    return _syncSites(state, null, atRoundEnd: false);
  }

  static GameState _syncSites(GameState state, List<EventLogEntry>? logOut, {required bool atRoundEnd}) {
    if (state.events.sites.isEmpty) return state;
    var s = state;
    final log = logOut ?? <EventLogEntry>[];
    final turn = s.turn;
    final out = <FindSite>[];
    var changed = false;
    for (final site in s.events.sites) {
      var x = site;
      final at = Position(x: site.x, y: site.y);
      if (x.kind == EventKind.sword && x.carrier != null) {
        final bearer = GameState.unitById(s.units, x.carrier!);
        if (bearer == null) {
          // The bearer fell: the sword stays where he stood, with the rounds it has left.
          final left = x.until - turn + 1;
          changed = true;
          if (left <= 0) {
            log.add(EventLogEntry(round: turn, kind: EventKind.sword, player: x.player, phase: 'expired'));
            continue;
          }
          log.add(EventLogEntry(round: turn, kind: EventKind.sword, player: x.player, phase: 'dropped', amount: left));
          x = x.copyWith(dropCarrier: true, left: left, until: 0);
        } else {
          if (turn > x.until) {
            changed = true;
            log.add(EventLogEntry(round: turn, kind: EventKind.sword, player: x.player, phase: 'expired'));
            continue;
          }
          if (bearer.position != at) {
            x = x.copyWith(x: bearer.position.x, y: bearer.position.y);
            changed = true;
          }
        }
      }
      if (x.carrier == null) {
        final taker = _taker(s, x);
        if (taker != null) {
          if (x.kind == EventKind.find) {
            s = _take(s, x, taker, log);
            changed = true;
            continue;
          }
          x = x.copyWith(carrier: taker.id, until: turn + x.left - 1, left: 0);
          log.add(EventLogEntry(round: turn, kind: EventKind.sword, player: x.player, phase: 'taken', amount: swordRounds));
          changed = true;
        }
      }
      if (!x.seen && _seenNow(s, x)) {
        x = x.copyWith(seen: true);
        changed = true;
      }
      out.add(x);
    }
    if (!changed) {
      return s;
    }
    s = s.copyWith(events: s.events.copyWith(sites: out));
    if (logOut == null && log.isNotEmpty) s = s.copyWith(events: s.events.withLog(log));
    return s;
  }

  /// The unit of the site's player standing on it who can take it.
  static Unit? _taker(GameState state, FindSite site) {
    // The units on the site's tile, in list order (the index gives their
    // places in no order).
    final units = state.units;
    final places = CombatRules.unitPlacesAt(units, site.x, site.y);
    if (places == null || places.isEmpty) return null;
    var best = -1;
    for (var k = 0, n = places.length; k < n; k++) {
      final i = places[k];
      if (best >= 0 && i > best) continue;
      final u = units[i];
      if (u.ownerID != site.player) continue;
      if (state.isEmbarked(u.id) || u.isNaval) continue;
      if (site.kind == EventKind.sword && u.type != UnitType.commander) continue;
      best = i;
    }
    return best < 0 ? null : units[best];
  }

  /// A technology fitting the player's era that it has not got (nor works
  /// on): the gap in the tree is allowed. Null when there is none.
  static Technology? pickFind(GameState state, String player, String siteId, {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(player);
    final running = {for (final a in r.active.values) a.techId};
    final era = eraOf(state, player);
    for (var e = era; e >= 1; e--) {
      final candidates = [
        for (final t in tree.technologies)
          if (t.implemented && t.tradable && t.era == e && !r.completed.contains(t.id) && !running.contains(t.id)) t,
      ];
      if (candidates.isEmpty) continue;
      final rng = Random(hash(state, [401, _strHash(siteId), e]));
      return candidates[rng.nextInt(candidates.length)];
    }
    return null;
  }

  static GameState _take(GameState state, FindSite site, Unit by, List<EventLogEntry> log) {
    var s = state;
    final player = site.player;
    final left = [for (final x in s.events.sites) if (x.id != site.id) x];
    s = s.copyWith(events: s.events.copyWith(sites: left));
    final tech = ResearchRules.hasLibrary(s, player) ? pickFind(s, player, site.id) : null;
    if (tech != null) {
      s = ResearchRules.grant(s, player, tech.id);
      log.add(EventLogEntry(round: s.turn, kind: EventKind.find, player: player, phase: 'found', detail: tech.id, amount: tech.era));
    } else {
      // No library to keep knowledge in (or nothing left to learn): some materials.
      final era = eraOf(s, player);
      var res = s.getPlayerResources(player);
      res = res.add(ResourceType.wood, 150 * era).add(ResourceType.stone, 100 * era).add(ResourceType.iron, 50 * era);
      s = s.updatePlayerResources(player, res);
      log.add(EventLogEntry(round: s.turn, kind: EventKind.find, player: player, phase: 'found', detail: 'resources', amount: era));
    }
    return s;
  }

  // ---- the record ------------------------------------------------------------

  /// The log entries of [player], newest first.
  static List<EventLogEntry> historyOf(GameState state, String player) =>
      [for (final e in state.events.log.reversed) if (e.player == player) e];
}

/// What the strikes of a shower would hit that belongs to one player.
class MeteorImpact {
  final int units;
  final int buildings;
  final int cities;
  final Position? firstUnit;
  final Position? firstBuilding;
  const MeteorImpact(this.units, this.buildings, this.cities, this.firstUnit, this.firstBuilding);
}
