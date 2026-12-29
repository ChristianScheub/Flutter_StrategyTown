import '../../rules/air/air_report.dart';
import 'package:equatable/equatable.dart';

import '../../rules/veteran_rules.dart' show UnitRank, VeteranRules;
import '../map/position.dart' show Position;
import '../resource/resource.dart' show ResourceType;
import '../units/unit.dart' show UnitType;


/// How often random events (weather, plague, finds) happen, chosen when a
/// game starts. Off is the classic game: nothing of it happens, and the game
/// is exactly what it was before events existed.
enum EventFrequency {
  off('Off', 'No random events. The game plays as it always did.'),
  rare('Rare', 'About one event every 30 rounds.'),
  normal('Normal', 'About one event every 15 rounds.'),
  wild('Wild', 'About one event every 6 rounds.');

  final String label;
  final String description;
  const EventFrequency(this.label, this.description);

  bool get isOn => this != off;
}

/// The kinds of events. New kinds are only ever added at the end (the order
/// is part of how a game's schedule is drawn).
enum EventKind {
  /// Less food in a region (and, later in the game, part of the stock spoils).
  drought('Drought'),

  /// More food in a region.
  richHarvest('Rich harvest'),

  /// Units near a city or an army lose health, and do not heal away from cities.
  plague('Plague'),

  /// A ruin on the map: whoever steps on it finds a technology.
  find('Find'),

  /// A ruin on the map: a commander who takes the sword doubles the attack of
  /// everybody around him.
  sword('Magic sword'),

  /// The rivers near a player's capital rise ring by ring and fall back.
  flood('Flood'),

  /// A strike from the sky: a ring on the map two rounds ahead, then a crater
  /// with iron ("Sky events" is a switch of its own).
  meteor('Meteorites'),

  /// Everybody sees only half as far (needs fog of war).
  fog('Fog'),

  /// Temporarily suppresses research savings for vulnerable players.
  rogueAi('Rogue AI');

  final String label;
  const EventKind(this.label);

  /// Kinds that last a few rounds and wear on the economy or the army (at
  /// most one of them at a time, with a pause between two).
  bool get isHeavy => this == drought || this == plague || this == flood;
}

/// An effect that is running for one player until its last round.
class ActiveEffect extends Equatable {
  final String id;
  final EventKind kind;
  final String player;

  /// First and last round of the effect (both included).
  final int start;
  final int end;

  /// The region the effect covers (Manhattan distance from the centre).
  final int x;
  final int y;
  final int radius;

  /// Drought and rich harvest: what share of the yield is left (60: -40%,
  /// 130: +30%). Plague: the share of the maximum health lost, in percent.
  final int value;

  /// A drought that is only a mild one (the player has no remedy yet).
  final bool mild;

  const ActiveEffect({
    required this.id,
    required this.kind,
    required this.player,
    required this.start,
    required this.end,
    required this.x,
    required this.y,
    required this.radius,
    required this.value,
    this.mild = false,
  });

  /// Rounds left including [round] (0 when over).
  int roundsLeft(int round) => end - round + 1 < 0 ? 0 : end - round + 1;

  bool runsIn(int round) => start <= round && round <= end;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'player': player,
        'start': start,
        'end': end,
        'x': x,
        'y': y,
        'radius': radius,
        'value': value,
        if (mild) 'mild': true,
      };

  factory ActiveEffect.fromJson(Map<String, dynamic> json) => ActiveEffect(
        id: json['id'] as String,
        kind: EventKind.values.firstWhere((k) => k.name == json['kind']),
        player: json['player'] as String,
        start: json['start'] as int,
        end: json['end'] as int,
        x: json['x'] as int,
        y: json['y'] as int,
        radius: json['radius'] as int,
        value: json['value'] as int,
        mild: json['mild'] == true,
      );

  @override
  List<Object?> get props => [id, kind, player, start, end, x, y, radius, value, mild];
}

/// What a changed tile of the map was before, and why it changed.
enum TerrainKind {
  /// Land under the water of a flood (until the flood has fallen back).
  flood,

  /// Water that fell dry in a drought (until the water comes back).
  dry,

  /// Fertile mud on a field that was flooded (a farm there yields more).
  mud,
}

/// One tile that an event changed for a while: the flood and the drought put
/// the tile of the map under a new type and remember here what it was, and the
/// mud only marks a tile. The tile of the map is only ever put back by
/// changing the type of the tile that lies there then, never by writing the
/// old tile back (a building may have fallen, a resource may be gone).
class TerrainChange extends Equatable {
  final int x;
  final int y;
  final TerrainKind kind;

  /// The effect it belongs to (a flood or a drought).
  final String effect;

  /// Flood: the ring the tile belongs to (1 is the one at the water).
  final int ring;

  /// What the tile was: its type (a [TileType] index), and the resource on it
  /// (a [ResourceType] index, -1: none) with its amount.
  final int type;
  final int resource;
  final int amount;

  /// Whether the tile is changed now (flood: its ring is under water).
  final bool on;

  /// A flooded field a farm stands on or could stand on: it turns to mud.
  final bool farmland;

  /// Dry: the round the water comes back. Mud: the last round of the mud.
  final int until;

  const TerrainChange({
    required this.x,
    required this.y,
    required this.kind,
    required this.effect,
    this.ring = 0,
    this.type = 0,
    this.resource = -1,
    this.amount = 0,
    this.on = false,
    this.farmland = false,
    this.until = 0,
  });

  TerrainChange copyWith({TerrainKind? kind, bool? on, int? until}) => TerrainChange(
        x: x,
        y: y,
        kind: kind ?? this.kind,
        effect: effect,
        ring: ring,
        type: type,
        resource: resource,
        amount: amount,
        on: on ?? this.on,
        farmland: farmland,
        until: until ?? this.until,
      );

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'kind': kind.name,
        'effect': effect,
        if (ring != 0) 'ring': ring,
        'type': type,
        if (resource >= 0) 'resource': resource,
        if (amount != 0) 'amount': amount,
        if (on) 'on': true,
        if (farmland) 'farmland': true,
        if (until != 0) 'until': until,
      };

  factory TerrainChange.fromJson(Map<String, dynamic> json) => TerrainChange(
        x: json['x'] as int,
        y: json['y'] as int,
        kind: TerrainKind.values.firstWhere((k) => k.name == json['kind']),
        effect: json['effect'] as String,
        ring: json['ring'] as int? ?? 0,
        type: json['type'] as int? ?? 0,
        resource: json['resource'] as int? ?? -1,
        amount: json['amount'] as int? ?? 0,
        on: json['on'] == true,
        farmland: json['farmland'] == true,
        until: json['until'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [x, y, kind, effect, ring, type, resource, amount, on, farmland, until];
}

/// A ruin on the map ([EventKind.find] or [EventKind.sword]), made for one
/// player. It is the one new thing on the map that events bring.
class FindSite extends Equatable {
  final String id;
  final EventKind kind;
  final String player;
  final int x;
  final int y;

  /// Whether one of the player's units or buildings has been within sight of it.
  final bool seen;

  /// The sword: the commander who carries it (null: it lies on the ground).
  final String? carrier;

  /// The sword in hand: the last round it works. On the ground: the rounds
  /// it still has to give once somebody picks it up.
  final int until;
  final int left;

  const FindSite({
    required this.id,
    required this.kind,
    required this.player,
    required this.x,
    required this.y,
    this.seen = false,
    this.carrier,
    this.until = 0,
    this.left = 0,
  });

  FindSite copyWith({int? x, int? y, bool? seen, String? carrier, bool dropCarrier = false, int? until, int? left}) =>
      FindSite(
        id: id,
        kind: kind,
        player: player,
        x: x ?? this.x,
        y: y ?? this.y,
        seen: seen ?? this.seen,
        carrier: dropCarrier ? null : (carrier ?? this.carrier),
        until: until ?? this.until,
        left: left ?? this.left,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'player': player,
        'x': x,
        'y': y,
        if (seen) 'seen': true,
        if (carrier != null) 'carrier': carrier,
        if (until != 0) 'until': until,
        if (left != 0) 'left': left,
      };

  factory FindSite.fromJson(Map<String, dynamic> json) => FindSite(
        id: json['id'] as String,
        kind: EventKind.values.firstWhere((k) => k.name == json['kind']),
        player: json['player'] as String,
        x: json['x'] as int,
        y: json['y'] as int,
        seen: json['seen'] == true,
        carrier: json['carrier'] as String?,
        until: json['until'] as int? ?? 0,
        left: json['left'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [id, kind, player, x, y, seen, carrier, until, left];
}

/// What happened (the history the statistics show). Not part of the checksum.
class EventLogEntry extends Equatable {
  final int round;
  final EventKind kind;

  /// The player it concerns.
  final String player;

  /// 'started', 'ended', 'found', 'taken', 'dropped', 'expired'.
  final String phase;

  /// A technology id (found), or a short text of what it did.
  final String detail;

  /// A number that goes with it (food spoiled, units hurt, rounds, era).
  final int amount;

  const EventLogEntry({
    required this.round,
    required this.kind,
    required this.player,
    required this.phase,
    this.detail = '',
    this.amount = 0,
  });

  Map<String, dynamic> toJson() => {
        'round': round,
        'kind': kind.name,
        'player': player,
        'phase': phase,
        if (detail.isNotEmpty) 'detail': detail,
        if (amount != 0) 'amount': amount,
      };

  factory EventLogEntry.fromJson(Map<String, dynamic> json) => EventLogEntry(
        round: json['round'] as int,
        kind: EventKind.values.firstWhere((k) => k.name == json['kind']),
        player: json['player'] as String,
        phase: json['phase'] as String,
        detail: json['detail'] as String? ?? '',
        amount: json['amount'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [round, kind, player, phase, detail, amount];
}

/// A unit that was promoted: what the round report shows. Kept in
/// [GameEvents.promotions] (a record for the round report, not part of the checksum).
class Promotion {
  final int round;
  final String unitId;
  final UnitType unitType;
  final String owner;
  final UnitRank rank;
  final int x;
  final int y;

  const Promotion({
    required this.round,
    required this.unitId,
    required this.unitType,
    required this.owner,
    required this.rank,
    required this.x,
    required this.y,
  });

  Map<String, dynamic> toJson() => {
        'round': round,
        'unit': unitId,
        'type': unitType.name,
        'owner': owner,
        'rank': rank.name,
        'x': x,
        'y': y,
      };

  factory Promotion.fromJson(Map<String, dynamic> json) => Promotion(
        round: json['round'] as int,
        unitId: json['unit'] as String,
        unitType: UnitType.values.firstWhere((t) => t.name == json['type']),
        owner: json['owner'] as String,
        rank: UnitRank.values.firstWhere((r) => r.name == json['rank']),
        x: json['x'] as int,
        y: json['y'] as int,
      );

  @override
  bool operator ==(Object other) =>
      other is Promotion &&
      other.round == round &&
      other.unitId == unitId &&
      other.unitType == unitType &&
      other.owner == owner &&
      other.rank == rank &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(round, unitId, unitType, owner, rank, x, y);
}

/// A unit that was moved out of land it had no right to be on (the peace came, a city was founded or grew around it): what the
/// round report shows. Kept in [GameEvents.expulsions] (a record like [GameEvents.captures], not part of the checksum). [to] is
/// null when no tile was found: the unit stayed (and is told of once).
class Expulsion extends Equatable {
  final int round;
  final String unitId;
  final UnitType unitType;

  /// The owner of the unit.
  final String owner;

  /// The owner of the land it stood on.
  final String landOwner;
  final Position from;
  final Position? to;

  /// Whether the unit fights (a combat unit, not a commander): what the border incidents count.
  final bool fights;

  const Expulsion({
    required this.round,
    required this.unitId,
    required this.unitType,
    required this.owner,
    required this.landOwner,
    required this.from,
    required this.to,
    this.fights = false,
  });

  Map<String, dynamic> toJson() => {
        'round': round,
        'unit': unitId,
        'type': unitType.name,
        'owner': owner,
        'land': landOwner,
        'x': from.x,
        'y': from.y,
        if (to != null) 'toX': to!.x,
        if (to != null) 'toY': to!.y,
        if (fights) 'fights': true,
      };

  factory Expulsion.fromJson(Map<String, dynamic> json) => Expulsion(
        round: json['round'] as int,
        unitId: json['unit'] as String,
        unitType: UnitType.values.firstWhere((t) => t.name == json['type']),
        owner: json['owner'] as String,
        landOwner: json['land'] as String,
        from: Position(x: json['x'] as int, y: json['y'] as int),
        to: json['toX'] == null ? null : Position(x: json['toX'] as int, y: json['toY'] as int),
        fights: json['fights'] == true,
      );

  @override
  List<Object?> get props => [round, unitId, unitType, owner, landOwner, from, to, fights];
}

/// A city that fell: what the round report shows. Kept in
/// [GameEvents.captures] (a record like [GameEvents.promotions], not part of
/// the checksum).
class CityCapture extends Equatable {
  final int round;
  final String cityId;
  final String cityName;
  final int x;
  final int y;
  final String taker;
  final String victim;
  final int oldLevel;
  final int newLevel;

  /// The radius of the city after the capture.
  final int newRadius;

  /// What the taker got from the stores of the victim (and the victim lost).
  final Map<ResourceType, int> loot;

  /// How many buildings went over to the taker (the buildings of the victim inside the new core).
  final int gained;

  const CityCapture({
    required this.round,
    required this.cityId,
    required this.cityName,
    required this.x,
    required this.y,
    required this.taker,
    required this.victim,
    required this.oldLevel,
    required this.newLevel,
    required this.newRadius,
    required this.loot,
    required this.gained,
  });

  Map<String, dynamic> toJson() => {
        'round': round,
        'city': cityId,
        'name': cityName,
        'x': x,
        'y': y,
        'taker': taker,
        'victim': victim,
        'oldLevel': oldLevel,
        'newLevel': newLevel,
        'radius': newRadius,
        'loot': {for (final e in loot.entries) e.key.name: e.value},
        'gained': gained,
      };

  factory CityCapture.fromJson(Map<String, dynamic> json) => CityCapture(
        round: json['round'] as int,
        cityId: json['city'] as String,
        cityName: json['name'] as String,
        x: json['x'] as int,
        y: json['y'] as int,
        taker: json['taker'] as String,
        victim: json['victim'] as String,
        oldLevel: json['oldLevel'] as int,
        newLevel: json['newLevel'] as int,
        newRadius: json['radius'] as int,
        loot: {
          for (final e in (json['loot'] as Map<String, dynamic>).entries)
            ResourceType.values.firstWhere((t) => t.name == e.key): e.value as int,
        },
        gained: json['gained'] as int,
      );

  @override
  List<Object?> get props =>
      [round, cityId, cityName, x, y, taker, victim, oldLevel, newLevel, newRadius, ...loot.entries.map((e) => '${e.key.name}=${e.value}'), gained];
}

/// What happened to a capital (see `CapitalRules`).
enum CapitalNewsKind {
  /// A capital was captured: its countdown started.
  taken,

  /// The old capital went to a third player, who needs time to hold it.
  passedOn,

  /// The old capital is its owner's again (retaken, or given back by an ally).
  regained,

  /// The loser named another city its capital.
  moved,

  /// The countdown ran out: the realm of the loser passed to the holder.
  fell,
}

/// One line about a capital for the round report. Kept in [GameEvents.capitalNews]
/// (a record like [GameEvents.captures], not part of the checksum).
class CapitalNews extends Equatable {
  final int round;
  final CapitalNewsKind kind;

  /// Whose capital it is about.
  final String loser;

  /// Who holds the old capital (for [CapitalNewsKind.moved]: who still has it).
  final String holder;

  /// Who held it until this change ([CapitalNewsKind.passedOn] and
  /// [CapitalNewsKind.regained]), else empty.
  final String former;

  /// The city's name at the time.
  final String cityName;

  /// The last round of the countdown ([CapitalNewsKind.taken] and
  /// [CapitalNewsKind.passedOn]), else 0.
  final int lastRound;

  /// How many cities passed on ([CapitalNewsKind.fell]), else 0.
  final int cities;

  const CapitalNews({
    required this.round,
    required this.kind,
    required this.loser,
    required this.holder,
    required this.cityName,
    this.former = '',
    this.lastRound = 0,
    this.cities = 0,
  });

  Map<String, dynamic> toJson() => {
        'round': round,
        'kind': kind.name,
        'loser': loser,
        'holder': holder,
        'name': cityName,
        if (former.isNotEmpty) 'former': former,
        if (lastRound != 0) 'lastRound': lastRound,
        if (cities != 0) 'cities': cities,
      };

  factory CapitalNews.fromJson(Map<String, dynamic> json) => CapitalNews(
        round: json['round'] as int,
        kind: CapitalNewsKind.values.byName(json['kind'] as String),
        loser: json['loser'] as String,
        holder: json['holder'] as String,
        cityName: json['name'] as String,
        former: json['former'] as String? ?? '',
        lastRound: json['lastRound'] as int? ?? 0,
        cities: json['cities'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [round, kind, loser, holder, cityName, former, lastRound, cities];
}

/// What events have put into the game: the effects that are running, the
/// ruins on the map, the choices the players made. Empty in a game without
/// events (and then nothing of it is saved).
class GameEvents extends Equatable {
  final List<ActiveEffect> effects;
  final List<FindSite> sites;

  /// The tiles of the map that floods and droughts have changed for a while
  /// (and the mud that follows a flood).
  final List<TerrainChange> terrain;

  /// What a player chose for a coming event: "drought@99|player" -> option.
  final Map<String, String> choices;

  /// The newest entries last.
  final List<EventLogEntry> log;

  /// The units promoted lately (a record like [log]: for the round report,
  /// not part of the checksum, newest last).
  final List<Promotion> promotions;

  /// The cities that fell lately (a record like [promotions], newest last).
  final List<CityCapture> captures;

  /// The units moved out of land they had no right to be on lately (a record like [captures], newest last).
  final List<Expulsion> expulsions;

  /// What happened to capitals lately (a record like [captures], newest last).
  final List<CapitalNews> capitalNews;

  /// The flights flown lately (a record like [captures], newest last).
  final List<AirFlightRecord> airFlights;

  /// The aircraft that did not arrive lately for want of a base (a record like [captures], newest last).
  final List<AirNoBase> airNoBase;

  const GameEvents({
    this.effects = const [],
    this.sites = const [],
    this.terrain = const [],
    this.choices = const {},
    this.log = const [],
    this.promotions = const [],
    this.captures = const [],
    this.expulsions = const [],
    this.capitalNews = const [],
    this.airFlights = const [],
    this.airNoBase = const [],
  });

  static const GameEvents none = GameEvents();

  /// How many log entries are kept.
  static const int logLimit = 60;

  /// Nothing that changes the game (the log is only a record).
  bool get isEmpty => effects.isEmpty && sites.isEmpty && choices.isEmpty && terrain.isEmpty;

  /// Whether anything can change what a farm yields (the weather, a flood,
  /// the mud after it).
  bool get touchesFood => effects.isNotEmpty || terrain.isNotEmpty;

  GameEvents copyWith(
          {List<ActiveEffect>? effects,
          List<FindSite>? sites,
          List<TerrainChange>? terrain,
          Map<String, String>? choices,
          List<EventLogEntry>? log,
          List<Promotion>? promotions,
          List<CityCapture>? captures,
          List<Expulsion>? expulsions,
          List<CapitalNews>? capitalNews,
          List<AirFlightRecord>? airFlights,
          List<AirNoBase>? airNoBase}) =>
      GameEvents(
        effects: effects ?? this.effects,
        sites: sites ?? this.sites,
        terrain: terrain ?? this.terrain,
        choices: choices ?? this.choices,
        log: log ?? this.log,
        promotions: promotions ?? this.promotions,
        captures: captures ?? this.captures,
        expulsions: expulsions ?? this.expulsions,
        capitalNews: capitalNews ?? this.capitalNews,
        airFlights: airFlights ?? this.airFlights,
        airNoBase: airNoBase ?? this.airNoBase,
      );

  /// How many fallen cities are kept.
  static const int captureLimit = 50;

  /// [capture] added to the record of fallen cities.
  GameEvents withCapture(CityCapture capture) {
    final all = [...captures, capture];
    return copyWith(captures: all.length > captureLimit ? all.sublist(all.length - captureLimit) : all);
  }

  /// How many lines about capitals are kept.
  static const int capitalNewsLimit = 50;

  /// [news] added to the record about capitals.
  GameEvents withCapitalNews(CapitalNews news) {
    final all = [...capitalNews, news];
    return copyWith(capitalNews: all.length > capitalNewsLimit ? all.sublist(all.length - capitalNewsLimit) : all);
  }

  /// How many flights are kept.
  static const int airFlightLimit = 200;

  /// [flight] added to the record of flights.
  GameEvents withAirFlight(AirFlightRecord flight) {
    final all = [...airFlights, flight];
    return copyWith(airFlights: all.length > airFlightLimit ? all.sublist(all.length - airFlightLimit) : all);
  }

  /// [more] added to the record of aircraft without a base (as many are kept as flights).
  GameEvents withAirNoBase(Iterable<AirNoBase> more) {
    if (more.isEmpty) return this;
    final all = [...airNoBase, ...more];
    return copyWith(airNoBase: all.length > airFlightLimit ? all.sublist(all.length - airFlightLimit) : all);
  }

  /// How many expulsions are kept.
  static const int expulsionLimit = 100;

  /// [more] added to the record of expulsions.
  GameEvents withExpulsions(Iterable<Expulsion> more) {
    if (more.isEmpty) return this;
    final all = [...expulsions, ...more];
    return copyWith(expulsions: all.length > expulsionLimit ? all.sublist(all.length - expulsionLimit) : all);
  }

  /// [more] added to the record of promotions (the newest 200 are kept).
  GameEvents withPromotions(Iterable<Promotion> more) {
    if (more.isEmpty) return this;
    final all = [...promotions, ...more];
    return copyWith(
        promotions: all.length > VeteranRules.promotionLimit
            ? all.sublist(all.length - VeteranRules.promotionLimit)
            : all);
  }

  GameEvents withLog(Iterable<EventLogEntry> more) {
    if (more.isEmpty) return this;
    final all = [...log, ...more];
    return copyWith(log: all.length > logLimit ? all.sublist(all.length - logLimit) : all);
  }

  /// [withLog] false leaves the record out (what a checksum takes).
  Map<String, dynamic> toJson({bool withLog = true}) => {
        if (effects.isNotEmpty) 'effects': [for (final e in effects) e.toJson()],
        if (sites.isNotEmpty) 'sites': [for (final s in sites) s.toJson()],
        if (terrain.isNotEmpty) 'terrain': [for (final t in terrain) t.toJson()],
        if (choices.isNotEmpty) 'choices': {for (final k in choices.keys.toList()..sort()) k: choices[k]},
        if (withLog && log.isNotEmpty) 'log': [for (final e in log) e.toJson()],
        if (withLog && promotions.isNotEmpty) 'promotions': [for (final p in promotions) p.toJson()],
        if (withLog && captures.isNotEmpty) 'captures': [for (final c in captures) c.toJson()],
        if (withLog && expulsions.isNotEmpty) 'expulsions': [for (final e in expulsions) e.toJson()],
        if (withLog && capitalNews.isNotEmpty) 'capitalNews': [for (final n in capitalNews) n.toJson()],
        if (withLog && airFlights.isNotEmpty) 'airFlights': [for (final f in airFlights) f.toJson()],
        if (withLog && airNoBase.isNotEmpty) 'airNoBase': [for (final a in airNoBase) a.toJson()],
      };

  factory GameEvents.fromJson(Map<String, dynamic>? json) {
    if (json == null) return none;
    return GameEvents(
      effects: [for (final e in (json['effects'] as List? ?? const [])) ActiveEffect.fromJson(e as Map<String, dynamic>)],
      sites: [for (final e in (json['sites'] as List? ?? const [])) FindSite.fromJson(e as Map<String, dynamic>)],
      terrain: [for (final e in (json['terrain'] as List? ?? const [])) TerrainChange.fromJson(e as Map<String, dynamic>)],
      choices: {for (final e in (json['choices'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as String},
      log: [for (final e in (json['log'] as List? ?? const [])) EventLogEntry.fromJson(e as Map<String, dynamic>)],
      promotions: [for (final e in (json['promotions'] as List? ?? const [])) Promotion.fromJson(e as Map<String, dynamic>)],
      captures: [for (final e in (json['captures'] as List? ?? const [])) CityCapture.fromJson(e as Map<String, dynamic>)],
      expulsions: [for (final e in (json['expulsions'] as List? ?? const [])) Expulsion.fromJson(e as Map<String, dynamic>)],
      capitalNews: [for (final n in (json['capitalNews'] as List? ?? const [])) CapitalNews.fromJson(n as Map<String, dynamic>)],
      airFlights: [for (final f in (json['airFlights'] as List? ?? const [])) AirFlightRecord.fromJson(f as Map<String, dynamic>)],
      airNoBase: [for (final a in (json['airNoBase'] as List? ?? const [])) AirNoBase.fromJson(a as Map<String, dynamic>)],
    );
  }

  @override
  List<Object?> get props =>
      [effects, sites, terrain, choices, log, promotions, captures, expulsions, capitalNews, airFlights, airNoBase];
}
