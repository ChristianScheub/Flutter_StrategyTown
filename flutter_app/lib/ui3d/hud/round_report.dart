// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/auto_harvest/auto_harvest_service.dart';
import '../../utils/unit_names.dart';
import '../render/defense_view.dart';
import 'air_flights_overlay.dart';
import 'building_fall.dart';
import 'cyber_panel.dart' show CyberView;
import 'hud_style.dart';
import 'rank_widgets.dart' show rankColor;
import '../../l10n/engine_texts.dart';
import '../../l10n/player_names.dart';

/// The sections of the round report, in the order shown.
enum ReportSection { underAttack, needsYou, done }

/// One line of the round report.
class ReportEntry {
  final ReportSection section;
  final IconData icon;

  /// red: a loss; gold: needs the player; green: good news.
  final Color color;
  final String text;

  /// Where it happened (null: nowhere in particular).
  final Position? at;

  /// The place it is grouped under in "Under attack" ("Near Riverford").
  final String? place;

  /// Counted as a hit taken, a loss, or something that needs the player.
  final bool hit, lost, needs;

  /// A button at the end of the line: its label and what it opens ("gift").
  final String? actLabel, act;

  /// A research of the player that was finished: the report offers to choose the next one.
  final bool researched;

  const ReportEntry(this.section, this.icon, this.color, this.text,
      {this.at, this.place, this.hit = false, this.lost = false, this.needs = false, this.actLabel, this.act, this.researched = false});
}

/// What happened while the player waited (the other players' turns and the
/// round's end), worked out by comparing the game at the end of the player's
/// turn with the game at the start of the next one, plus the news of the
/// standing orders at the start of the round.
///
/// The comparison knows what changed, not who did it: a line says what is
/// certain (health lost on balance, a loss, a change of owner) and only the
/// situation next to it ("enemy Knight next to them", "in reach of an enemy
/// tower"), never a guessed attacker.
class RoundReport {
  final int turn;
  final String player;
  final List<ReportEntry> entries;

  const RoundReport(this.turn, this.player, this.entries);

  int get hits => entries.where((e) => e.hit).length;
  int get losses => entries.where((e) => e.lost).length;
  int get needs => entries.where((e) => e.needs).length;
  int get done => entries.where((e) => e.section == ReportSection.done).length;

  /// Whether it opens by itself: something was lost or an order failed.
  bool get urgent => losses > 0 || entries.any((e) => e.needs && e.color == HudStyle.bad);

  bool get isEmpty => entries.isEmpty;

  List<ReportEntry> of(ReportSection s) => [for (final e in entries) if (e.section == s) e];

  /// The report with [more] entries (news that came in after it was made).
  RoundReport plus(List<ReportEntry> more) => RoundReport(turn, player, [...entries, ...more]);

  /// The report of [me] for the round [after] begins, compared with
  /// [before] (the game at the end of [me]'s last turn). [visible] says which
  /// tiles [me] sees (enemy losses are told only there).
  static RoundReport between(GameState before, GameState after, String me,
      {bool Function(Position)? visible, List<AirFlightRecord>? flights}) {
    // (which flights are new: told by the caller, who knows what was really flown)
    final flown = flights ?? AirFlightsOverlay.since(before.events.airFlights, after.events.airFlights, before.turn);
    final out = <ReportEntry>[];
    final area = CityArea.of(after);
    String placeOf(Position p) {
      final city = area.countrysideCityOf(me, p) ?? area.cityAt(p);
      return tr('roundReportNews:near', args: {'place': city == null ? nearestCityName(after, me, p) : area.nameOf(city.id)});
    }

    final enemiesAfter = [
      for (final u in after.units)
        if (u.ownerID != me && DiplomacyRules.atWar(after, me, u.ownerID)) u,
    ];
    final towers = DefenseView.enemyTowers(after, me);
    String why(Position p, {bool past = false}) {
      Unit? near;
      for (final e in enemiesAfter) {
        if (!e.isCombatUnit || e.position.manhattanDistance(p) > 1) continue;
        near ??= e;
      }
      if (near != null) {
        return past
            ? tr('roundReportNews:enemyNearPlace', args: {'unit': near.type.nameIn(null)})
            : tr('roundReportNews:enemyNextToThem', args: {'unit': near.type.nameIn(null)});
      }
      if (towers.any((t) => !t.$2.airOnly && t.$1.position.manhattanDistance(p) <= t.$2.range)) {
        return tr('roundReportNews:inReachTower');
      }
      if (after.getPlayerResources(me).getAmount(ResourceType.food) == 0) return tr('roundReportNews:noFood');
      return tr('roundReportNews:causeUnknown');
    }

    // My units: lost, or hurt on balance (grouped by tile and kind).
    // Only my own are looked up: a late game has many thousand units and buildings of others.
    final mine = {for (final u in before.units) if (u.ownerID == me) u.id};
    final nowById = {for (final u in after.units) if (mine.contains(u.id)) u.id: u};
    // (those a mission names are told apart from others of their kind)
    final hurt = <(Position, UnitType, String?), (List<Unit>, int)>{};
    final gone = <(Position, UnitType, String?), List<Unit>>{};
    // (those hit in the air have their line of the air war)
    final air = airNews(flown, me, placeOf);
    final inAir = {
      for (final flight in flown)
        if (flight.owner == me)
          for (final hit in flight.hits)
            if (hit.targetOwner == me) hit.targetId,
    };
    for (final u in before.units) {
      if (u.ownerID != me || inAir.contains(u.id)) continue;
      final now = nowById[u.id];
      final tag = ObjectiveLibrary.namedTagOf(before, u.id);
      if (now == null || now.ownerID != me) {
        (gone[(u.position, u.type, tag)] ??= []).add(u);
      } else if (now.currentHealth < u.currentHealth) {
        final k = (now.position, now.type, tag);
        final (units, d) = hurt[k] ?? (<Unit>[], 0);
        hurt[k] = (units..add(u), d + u.currentHealth - now.currentHealth);
      }
    }
    // Where the aircraft of an enemy struck in the round: that is the cause of what happened there.
    final struck = {
      for (final f in flown)
        // (a flight that was shot down on its way struck nothing)
        if (f.order == AirOrder.attack &&
            f.owner != me &&
            DiplomacyRules.atWar(after, me, f.owner) &&
            f.hits.where((h) => h.killed && h.targetOwner == f.owner).length < f.count)
          f.to,
    };
    // (one unit goes by its name, several with their number)
    String troopOf(String name, int n) => n == 1 ? name : '$n $name';
    for (final e in gone.entries) {
      final (p, type, _) = e.key;
      final n = e.value.length;
      final troop = nameOfUnits(null, before, type, e.value, count: n);
      out.add(ReportEntry(ReportSection.underAttack, Icons.close, HudStyle.bad,
          struck.contains(p)
              ? tr('airReport:strikeLost', args: {'troop': troopOf(troop, n)})
              : tr('roundReportNews:lostUnits', args: {'count': n, 'troop': troop, 'why': why(p, past: true)}),
          at: p, place: placeOf(p), lost: true));
    }
    for (final e in hurt.entries) {
      final (p, type, _) = e.key;
      final (units, d) = e.value;
      final n = units.length;
      final troop = nameOfUnits(null, before, type, units, count: n);
      out.add(ReportEntry(ReportSection.underAttack, Icons.sports_martial_arts, HudStyle.bad,
          struck.contains(p)
              ? tr('airReport:strikeHurt', args: {'troop': troopOf(troop, n), 'damage': d})
              : tr('roundReportNews:hurtUnits', args: {'count': n, 'troop': troop, 'damage': d, 'why': why(p)}),
          at: p, place: placeOf(p), hit: true));
    }

    // Cities that fell in the round: one line each says what it cost (the buildings that went with it, standing in its new core,
    // are not told again below).
    final fallen = [
      for (final c in after.events.captures)
        if (c.victim == me && !before.events.captures.contains(c)) c,
    ];
    final fallenIds = {for (final c in fallen) c.cityId};
    for (final c in fallen) {
      out.add(cityFallEntry(after, c));
    }

    // My buildings: taken, destroyed or damaged on balance.
    final myBuildings = {for (final b in before.buildings) if (b.ownerID == me) b.id};
    final bNow = {for (final b in after.buildings) if (myBuildings.contains(b.id)) b.id: b};
    for (final b in before.buildings) {
      if (b.ownerID != me) continue;
      if (fallenIds.contains(b.id)) continue;
      final now = bNow[b.id];
      if (now != null && now.ownerID != me && fallenIds.contains(area.cityAt(b.position)?.id)) continue;
      final name = b.type.nameIn(null);
      final fromAir = struck.contains(b.position);
      if (now == null) {
        out.add(ReportEntry(ReportSection.underAttack, Icons.close, HudStyle.bad,
            fromAir
                ? tr('airReport:strikeLost', args: {'troop': name})
                : tr('roundReportNews:buildingDestroyed', args: {'name': name}),
            at: b.position, place: placeOf(b.position), lost: true));
      } else if (now.ownerID != me) {
        final who = playerNameIn(after, now.ownerID);
        out.add(ReportEntry(ReportSection.underAttack, Icons.flag, HudStyle.bad, tr('roundReportNews:buildingTaken', args: {'who': who, 'name': name}),
            at: b.position, place: placeOf(b.position), lost: true));
      } else if (now.currentHealth < b.currentHealth) {
        final repaired = after.autoRepair.contains(b.id);
        out.add(ReportEntry(ReportSection.underAttack, Icons.shield_outlined, const Color(0xFFE8A54B),
            fromAir
                ? tr(repaired ? 'airReport:strikeHurtRepaired' : 'airReport:strikeHurt',
                    args: {'troop': name, 'damage': b.currentHealth - now.currentHealth})
                : tr(repaired ? 'roundReportNews:buildingHurtRepaired' : 'roundReportNews:buildingHurt',
                    args: {'name': name, 'damage': b.currentHealth - now.currentHealth}),
            at: b.position, place: placeOf(b.position), hit: true));
      }
    }

    // Enemies my towers hurt, where I see them.
    final myTowers = [
      for (final b in after.buildings)
        if (b.ownerID == me)
          if (DefenseView.reachOf(after, b) case final r? when !r.airOnly) r,
    ];
    if (myTowers.isNotEmpty) {
      final was = {for (final u in before.units) u.id: u};
      for (final e in enemiesAfter) {
        final old = was[e.id];
        if (old == null || e.currentHealth >= old.currentHealth) continue;
        if (visible != null && !visible(e.position)) continue;
        if (!myTowers.any((t) => t.at.manhattanDistance(e.position) <= t.range)) continue;
        out.add(ReportEntry(ReportSection.underAttack, Icons.castle_rounded, HudStyle.good,
            tr('roundReportNews:enemyHurtByTower', args: {'unit': e.type.nameIn(null), 'damage': old.currentHealth - e.currentHealth}),
            at: e.position, place: placeOf(e.position)));
      }
    }

    out.addAll(researchNews(before, after, me));
    out.addAll(rankNews(before, after, me));
    out.addAll(_diplomacyNews(before, after, me));
    out.addAll(capitalNews(before, after, me));
    out.addAll(borderNews(before, after, me, visible: visible));
    out.addAll(stealthNews(before, after, me, visible: visible));
    out.addAll(landNews(before, after, me));
    out.addAll(air);
    out.addAll(noBaseNews(before, after, me));
    return RoundReport(after.turn, me, out);
  }

  /// Reinforcements of mine that are cancelled in the round: aircraft, and no base to take them.
  static List<ReportEntry> noBaseNews(GameState before, GameState after, String me) {
    final old = {...before.events.airNoBase};
    return [
      for (final lost in after.events.airNoBase)
        if (lost.owner == me && lost.round >= before.turn && !old.contains(lost))
          ReportEntry(ReportSection.needsYou, Icons.flight_land, HudStyle.bad,
              tr('airReport:noBase', args: {'name': lost.unitType.nameIn(null, count: lost.count), 'count': lost.count}),
              needs: true),
    ];
  }

  /// The fire on the way of the flights of the round: on my aircraft, and by my patrols and air defence on others'.
  /// Only a display: reads the record of the flights, which is already what the player may know.
  static List<ReportEntry> airNews(List<AirFlightRecord> flown, String me, String Function(Position) placeOf) {
    final out = <ReportEntry>[];
    for (final flight in flown) {
      for (final hit in flight.hits) {
        final mine = hit.targetOwner == me;
        if (!mine && hit.shooterOwner != me) continue;
        // (an escort hitting my patrol is not told as a patrol of theirs: the lines of my units say what it cost)
        if (mine && flight.owner != me) continue;
        final shooter = UnitType.values.asNameMap()[hit.shooterType];
        final patrol = shooter != null && UnitSpecs.of(shooter).role == CombatRole.fighter;
        final key = switch ((mine, patrol, hit.killed)) {
          (true, true, false) => 'airReport:foePatrol',
          (true, true, true) => 'airReport:foePatrolDown',
          (true, false, false) => 'airReport:foeFlak',
          (true, false, true) => 'airReport:foeFlakDown',
          (false, true, false) => 'airReport:ownPatrol',
          (false, true, true) => 'airReport:ownPatrolDown',
          (false, false, false) => 'airReport:ownFlak',
          (false, false, true) => 'airReport:ownFlakDown',
        };
        out.add(ReportEntry(
            mine ? ReportSection.underAttack : ReportSection.done,
            Icons.flight,
            mine ? HudStyle.bad : HudStyle.good,
            tr(key, args: {'name': hit.targetType.nameIn(null), 'damage': hit.damage}),
            at: hit.at,
            place: placeOf(hit.at),
            hit: mine && !hit.killed,
            lost: mine && hit.killed));
      }
    }
    return out;
  }

  /// The land the player won and lost in the round, from the difference between the territory of the two states (a city that
  /// was founded or grew, a source that fell or was taken). Only a display.
  static List<ReportEntry> landNews(GameState before, GameState after, String me) {
    final was = Territory.of(before), now = Territory.of(after);
    if (identical(was, now)) return const [];
    // My tiles of one territory that are not mine in the other.
    int only(Territory t, Territory other) {
      var n = 0;
      t.forEachClaimed((x, y, owner) {
        if (owner == me && other.ownerIdAt(x, y) != me) n++;
      });
      return n;
    }

    final gained = only(now, was), lost = only(was, now);
    // Neutral words: the states are what the player knows, so a rival's land that is discovered can take tiles that were thought free.
    return [
      if (gained > 0)
        ReportEntry(ReportSection.done, Icons.flag_outlined, HudStyle.good, tr('roundReportNews:landGrew', count: gained)),
      if (lost > 0)
        ReportEntry(ReportSection.done, Icons.flag_outlined, HudStyle.gold, tr('roundReportNews:landShrank', count: lost)),
    ];
  }

  /// The news of the stealth layer (arsenal concept 6.4, stage 2): a stealth unit of mine that is exposed now and was not before (it struck, or
  /// it was found), a stealth unit of another player that I see now and did not before (where [visible] says I see it), and a covert
  /// intruder that was found on my land (the incident `covertIntrusion` of the round). Both states are what the player perceived, so a concealed
  /// enemy never shows up here. Only a display.
  static List<ReportEntry> stealthNews(GameState before, GameState after, String me, {bool Function(Position)? visible}) {
    if (!StealthRules.anyStealth(after.units)) return const [];
    final out = <ReportEntry>[];
    final was = {for (final u in before.units) u.id: u};
    String name(String id) => playerNameIn(after, id);
    for (final u in after.units) {
      if (u.spec.stealth == null) continue;
      final old = was[u.id];
      if (u.ownerID == me) {
        if (old == null || !StealthRules.isExposed(after, u) || StealthRules.isExposed(before, old)) continue;
        final rounds = (u.combatCapability?.exposedRound ?? 0) - after.turn;
        out.add(ReportEntry(ReportSection.done, Icons.visibility, HudStyle.gold,
            tr('roundReportNews:exposed', count: rounds, args: {'unit': u.type.nameIn(null)}),
            at: u.position));
      } else if (old == null && (visible == null || visible(u.position))) {
        out.add(ReportEntry(ReportSection.needsYou, Icons.visibility, HudStyle.gold,
            tr('roundReportNews:spotted', args: {'unit': u.type.nameIn(null), 'player': name(u.ownerID)}),
            at: u.position, needs: true));
      }
    }
    final known = before.diplomacy.incidents.toSet();
    for (final i in after.diplomacy.incidents) {
      if (i.kind != IncidentKind.covertIntrusion || i.victim != me || known.contains(i)) continue;
      out.add(ReportEntry(ReportSection.needsYou, Icons.travel_explore, HudStyle.gold,
          tr('roundReportNews:covertIntruder', args: {'player': name(i.actor)}),
          needs: true));
    }
    return out;
  }

  /// Units moved out of land they had no right to be on in the round: mine (one line for each player whose land they stood on;
  /// a unit that had nowhere to go is a line of its own, it needs the player), and those of others that stood on my land (where
  /// [visible] says I see it). Only a display: reads the record of expulsions.
  static List<ReportEntry> borderNews(GameState before, GameState after, String me, {bool Function(Position)? visible}) {
    final fresh = [
      for (final e in after.events.expulsions)
        if (!before.events.expulsions.contains(e)) e,
    ];
    String name(String id) => playerNameIn(after, id);
    final out = <ReportEntry>[];
    for (final byLand in _groupBy(fresh.where((e) => e.owner == me && e.to != null), (e) => e.landOwner).entries) {
      out.add(ReportEntry(ReportSection.done, Icons.exit_to_app, HudStyle.gold,
          tr('roundReportNews:unitsLeaveLand', count: byLand.value.length, args: {'land': name(byLand.key)}),
          at: byLand.value.first.to, place: tr('roundReportNews:atBorderOf', args: {'land': name(byLand.key)})));
    }
    for (final byLand in _groupBy(fresh.where((e) => e.owner == me && e.to == null), (e) => e.landOwner).entries) {
      out.add(ReportEntry(ReportSection.underAttack, Icons.warning_amber_rounded, HudStyle.bad,
          tr('roundReportNews:unitsCannotLeave', count: byLand.value.length, args: {'land': name(byLand.key)}),
          at: byLand.value.first.from, place: tr('roundReportNews:inLandOf', args: {'land': name(byLand.key)})));
    }
    final theirs = fresh.where((e) => e.landOwner == me && e.to != null && (visible == null || visible(e.from)));
    for (final byOwner in _groupBy(theirs, (e) => e.owner).entries) {
      out.add(ReportEntry(ReportSection.done, Icons.exit_to_app, HudStyle.good,
          tr('roundReportNews:unitsLeaveYourLand', count: byOwner.value.length, args: {'player': name(byOwner.key)}),
          at: byOwner.value.first.from, place: tr('roundReportNews:atYourBorder')));
    }
    return out;
  }

  static Map<String, List<Expulsion>> _groupBy(Iterable<Expulsion> list, String Function(Expulsion) key) {
    final out = <String, List<Expulsion>>{};
    for (final e in list) {
      (out[key(e)] ??= []).add(e);
    }
    return out;
  }

  /// The line for a city of mine that was taken: who took it, what it is now,
  /// how many buildings went with it and what was looted.
  static ReportEntry cityFallEntry(GameState state, CityCapture c) {
    final who = playerNameIn(state, c.taker);
    final loot = BuildingFall.lootText(c.loot);
    final parts = [
      tr('roundReportNews:nowLevel', args: {'level': c.newLevel}),
      if (c.gained > 0) tr('roundReportNews:wentWithIt', count: c.gained),
      if (loot != null) tr('roundReportNews:looted', args: {'loot': loot}),
    ];
    return ReportEntry(ReportSection.underAttack, Icons.flag, HudStyle.bad,
        tr('roundReportNews:cityTaken',
            args: {'who': who, 'city': c.cityName, 'oldLevel': c.oldLevel, 'details': parts.join(' · ')}),
        at: Position(x: c.x, y: c.y), place: tr('roundReportNews:near', args: {'place': c.cityName}), lost: true);
  }

  /// What happened to capitals in the round: what concerns [me] and, where
  /// everything is known (no fog of war), who took whose capital and whose
  /// realm passed on.
  static List<ReportEntry> capitalNews(GameState before, GameState after, String me) {
    final out = <ReportEntry>[];
    String nameOf(String id) => playerNameIn(after, id);
    for (final n in after.events.capitalNews) {
      if (before.events.capitalNews.contains(n)) continue;
      final mine = n.loser == me, held = n.holder == me;
      // My countdown on another's capital ended or went to somebody else.
      final had = n.former == me && !mine && !held;
      if (!mine && !held && !had && (after.fogOfWar || (n.kind != CapitalNewsKind.taken && n.kind != CapitalNewsKind.fell))) {
        continue;
      }
      // The rounds left, as of the round that begins now.
      final rounds = n.lastRound == 0 ? 0 : (n.lastRound - after.turn + 1).clamp(0, 1 << 20);
      final args = {'holder': nameOf(n.holder), 'loser': nameOf(n.loser), 'city': n.cityName};
      final (String key, int? count) = switch (n.kind) {
        CapitalNewsKind.taken => mine ? ('takenMine', rounds) : (held ? ('takenByMe', rounds) : ('takenOther', null)),
        CapitalNewsKind.passedOn => mine ? ('passedMine', rounds) : (had ? ('passedFromMe', null) : ('passedToMe', rounds)),
        CapitalNewsKind.regained => mine ? ('regainedMine', null) : (had ? ('regainedFromMe', null) : ('regainedOther', null)),
        CapitalNewsKind.moved => mine ? ('movedMine', null) : ('movedOther', null),
        CapitalNewsKind.fell => mine ? ('fellMine', null) : (held ? ('fellToMe', n.cities) : ('fellOther', null)),
      };
      final good = n.kind == CapitalNewsKind.regained && mine ||
          n.kind == CapitalNewsKind.moved && mine ||
          held && !mine && (n.kind == CapitalNewsKind.taken || n.kind == CapitalNewsKind.fell);
      final bad = mine && !good;
      out.add(ReportEntry(
          bad ? ReportSection.underAttack : (good ? ReportSection.done : ReportSection.needsYou),
          Icons.workspace_premium_rounded,
          bad ? HudStyle.bad : (good ? HudStyle.good : HudStyle.gold),
          tr('capital:$key', args: args, count: count),
          needs: bad));
    }
    return out;
  }

  /// For a player whose Combat AI only defends: each city lost in the round says that the AI leaves it lost.
  static List<ReportEntry> notRetakenNews(GameState before, GameState after, String me) => [
        for (final c in after.events.captures)
          if (c.victim == me && !before.events.captures.contains(c))
            ReportEntry(ReportSection.underAttack, Icons.shield_outlined, HudStyle.bad,
                tr('roundReportNews:notRetaken', args: {'city': c.cityName}),
                at: Position(x: c.x, y: c.y), place: tr('roundReportNews:near', args: {'place': c.cityName})),
      ];

  /// Promotions of my units in the round, and the era gift that waits for a
  /// choice. Only a display.
  static List<ReportEntry> rankNews(GameState before, GameState after, String me) {
    final out = <ReportEntry>[];
    final fresh = [
      for (final p in VeteranRules.promotionsOf(after, before.turn))
        if (p.owner == me) p,
    ];
    if (fresh.isNotEmpty) {
      final vets = fresh.where((p) => p.rank == UnitRank.veteran).length;
      final elites = fresh.where((p) => p.rank == UnitRank.elite).length;
      final first = fresh.first;
      out.add(ReportEntry(
          ReportSection.done,
          Icons.military_tech,
          rankColor(elites > 0 ? UnitRank.elite : UnitRank.veteran),
          tr('roundReportNews:promotions', args: {
            'list': [
              if (vets > 0) tr('roundReportNews:promoVeterans', args: {'count': vets}),
              if (elites > 0) tr('roundReportNews:promoElites', args: {'count': elites}),
            ].join(', ')
          }),
          at: Position(x: first.x, y: first.y)));
    }
    final gifts = after.researchOf(me).giftsPending;
    if (gifts > 0) {
      out.add(ReportEntry(ReportSection.needsYou, Icons.card_giftcard, HudStyle.gold,
          tr('roundReportNews:giftWaiting', count: gifts),
          needs: true, actLabel: tr('roundReportNews:choose'), act: 'gift'));
    }
    return out;
  }

  /// The research news of a round: the era reached, technologies finished
  /// (with the catch-up that helped) and technologies that changed hands in a
  /// deal. Only a display: compares the two states.
  static List<ReportEntry> researchNews(GameState before, GameState after, String me) {
    final out = <ReportEntry>[];
    String name(String id) => playerNameIn(after, id);
    final era = EraRules.eraOf(after, me);
    if (era > EraRules.eraOf(before, me)) {
      out.add(ReportEntry(ReportSection.done, Icons.flag, HudStyle.gold,
          tr('roundReportNews:eraReached', args: {'roman': EraRules.romanOf(era), 'name': eraNameIn(null, era)})));
    }
    final got = <String>{
      for (final t in after.diplomacy.techTransfers)
        if (t.to == me && !before.diplomacy.techTransfers.contains(t)) t.techId,
    };
    for (final id in after.researchOf(me).completed.difference(before.researchOf(me).completed)) {
      final tech = TechTree.standard.byId(id);
      if (tech == null || got.contains(id)) continue;
      // The discount a rival or an ally that knew it gave (as it stood when the round began).
      final key = switch (EraRules.catchUpOf(before, me, id)) {
        CatchUp.none => 'roundReportNews:researchDone',
        CatchUp.rival => 'roundReportNews:researchDoneRival',
        CatchUp.ally => 'roundReportNews:researchDoneAlly',
      };
      out.add(ReportEntry(ReportSection.done, Icons.science, HudStyle.good, tr(key, args: {'tech': tech.nameIn(null)}), researched: true));
    }
    // A hack on the player's research (stage 4): it began, or was renewed, since the round before.
    if (after.researchOf(me).hackedUntil > before.researchOf(me).hackedUntil) {
      final slowed = CyberView.slowedLine(after, me);
      if (slowed != null) {
        out.add(ReportEntry(ReportSection.underAttack, Icons.security, HudStyle.bad,
            after.researchOf(me).completed.contains(CyberRules.attributionTech)
                ? slowed
                : tr('roundReportNews:slowedCrypto', args: {'slowed': slowed}),
            place: tr('roundReportNews:yourResearch')));
      }
    }
    for (final t in after.diplomacy.techTransfers) {
      if (before.diplomacy.techTransfers.contains(t)) continue;
      final tech = techNameIn(null, t.techId);
      if (t.to == me) {
        out.add(ReportEntry(ReportSection.done, Icons.swap_horiz, HudStyle.good,
            tr('roundReportNews:techTradedFrom', args: {'tech': tech, 'player': name(t.from)})));
      } else if (t.from == me) {
        out.add(ReportEntry(ReportSection.done, Icons.swap_horiz, HudStyle.good,
            tr('roundReportNews:techTradedTo', args: {'tech': tech, 'player': name(t.to)})));
      }
    }
    return out;
  }

  /// Pacts that ran out (pact -> peace), alliances that can be left now and rights of passage that end soon, seen by comparing
  /// the two states: only a display, nothing is changed.
  static List<ReportEntry> _diplomacyNews(GameState before, GameState after, String me) {
    final out = <ReportEntry>[];
    for (final other in after.playerManager.playerIds) {
      if (other == me) continue;
      final was = before.diplomacy.status(me, other), now = after.diplomacy.status(me, other);
      final name = playerNameIn(after, other);
      if (was == DiplomaticStatus.pact && now == DiplomaticStatus.peace) {
        out.add(ReportEntry(ReportSection.needsYou, Icons.handshake_outlined, HudStyle.gold,
            tr('roundReportNews:pactEnded', args: {'player': name}), needs: true));
      } else if (was == DiplomaticStatus.alliance && now == DiplomaticStatus.alliance) {
        final wasLeft = DiplomacyRules.roundsLeft(before, me, other), nowLeft = DiplomacyRules.roundsLeft(after, me, other);
        if (wasLeft != null && wasLeft > 0 && nowLeft == 0) {
          out.add(ReportEntry(ReportSection.done, Icons.handshake_outlined, HudStyle.good,
              tr('roundReportNews:allianceLeavable', args: {'player': name})));
        }
      }
    }
    // A right of passage that is about to end: the troops that are still in the other's land are moved out, and two that stay are
    // an offence.
    for (final d in after.diplomacy.deals) {
      final left = d.roundsLeft(after.turn);
      if (!d.terms.passage || !d.involves(me) || left < 1 || left > DealRules.passageWarning) continue;
      // Between allies there is nothing to leave.
      if (after.diplomacy.status(me, d.otherOf(me)) == DiplomaticStatus.alliance) continue;
      final name = playerNameIn(after, d.otherOf(me));
      out.add(ReportEntry(ReportSection.needsYou, Icons.exit_to_app, HudStyle.gold,
          tr('roundReportNews:passageEnds', count: left, args: {'player': name}),
          needs: true));
    }
    return out;
  }

  /// Wall plan news: a plan that stopped needs the player, the rest is done.
  static List<ReportEntry> fromPlanNotices(GameState state, List<({String unitId, String text, bool warning})> notices) => [
        for (final n in notices)
          ReportEntry(
            n.warning ? ReportSection.needsYou : ReportSection.done,
            n.warning ? Icons.warning_amber_rounded : Icons.fort,
            n.warning ? HudStyle.bad : HudStyle.good,
            n.text,
            at: GameState.unitById(state.units, n.unitId)?.position,
            needs: n.warning,
          ),
      ];

  /// The news of the standing orders at the start of the round as entries:
  /// what waits or failed needs the player, what arrived or was built is done;
  /// progress (walking on) is left out.
  static List<ReportEntry> fromNotices(GameState state, List<AutoNotice> notices) {
    final out = <ReportEntry>[];
    // Units that say the same thing (twenty farmers that wait for a free
    // field) are one line: "Farmer: ... (x20)", shown at the first of them.
    // "Every field has its workers, waiting" is no news for the player: the
    // worker autopilot's window counts the waiting ones.
    notices = [
      for (final n in notices)
        if (!n.everyFieldTaken) n,
    ];
    final counts = <String, int>{};
    for (final n in notices) {
      counts['${n.kind.name}|${n.text}'] = (counts['${n.kind.name}|${n.text}'] ?? 0) + 1;
    }
    final seen = <String>{};
    final merged = <AutoNotice>[];
    for (final n in notices) {
      final key = '${n.kind.name}|${n.text}';
      if (!seen.add(key)) continue;
      final count = counts[key]!;
      merged.add(count == 1 ? n : AutoNotice(n.unitId, n.kind, tr('roundReportNews:repeated', args: {'text': n.text, 'times': count})));
    }
    for (final n in merged) {
      final at = GameState.unitById(state.units, n.unitId)?.position ?? n.at;
      switch (n.kind) {
        case AutoNoticeKind.arrived:
        case AutoNoticeKind.built:
          out.add(ReportEntry(ReportSection.done, Icons.check_circle_outline, HudStyle.good, n.text, at: at));
        case AutoNoticeKind.found:
        case AutoNoticeKind.finished:
          out.add(ReportEntry(ReportSection.done, Icons.explore_outlined, HudStyle.good, n.text, at: at));
        case AutoNoticeKind.upgraded:
          out.add(ReportEntry(ReportSection.done, Icons.keyboard_double_arrow_up_rounded, HudStyle.good, n.text));
        case AutoNoticeKind.upgradeIdle:
          out.add(ReportEntry(ReportSection.done, Icons.keyboard_double_arrow_up_rounded, HudStyle.muted, n.text));
        case AutoNoticeKind.research:
          out.add(ReportEntry(ReportSection.done, Icons.school_outlined, HudStyle.good, n.text));
        case AutoNoticeKind.architect:
          out.add(ReportEntry(ReportSection.done, Icons.architecture, HudStyle.good, n.text));
        case AutoNoticeKind.settling:
          out.add(ReportEntry(ReportSection.done, Icons.add_location_alt_outlined, HudStyle.good, n.text, at: at));
        case AutoNoticeKind.settlerWaits:
          out.add(ReportEntry(ReportSection.needsYou, Icons.add_location_alt_outlined, HudStyle.gold, n.text, at: at, needs: true));
        case AutoNoticeKind.rotation:
          out.add(ReportEntry(ReportSection.done, Icons.healing_outlined, HudStyle.good, n.text));
        case AutoNoticeKind.repair:
          out.add(ReportEntry(ReportSection.done, Icons.build_circle_outlined, HudStyle.good, n.text));
        case AutoNoticeKind.training:
          out.add(ReportEntry(ReportSection.done, Icons.military_tech_outlined, HudStyle.good, n.text));
        case AutoNoticeKind.autopilot:
          out.add(ReportEntry(ReportSection.done, Icons.engineering_outlined, HudStyle.good, n.text));
        case AutoNoticeKind.walking:
          break;
        case AutoNoticeKind.buildFailed:
        case AutoNoticeKind.removed:
        case AutoNoticeKind.cancelled:
          out.add(ReportEntry(ReportSection.needsYou, Icons.warning_amber_rounded, HudStyle.bad, n.text, at: at, needs: true));
        case AutoNoticeKind.enemyNear:
        case AutoNoticeKind.tooRisky:
        case AutoNoticeKind.blocked:
        case AutoNoticeKind.waiting:
        case AutoNoticeKind.waitingToBuild:
          out.add(ReportEntry(ReportSection.needsYou, Icons.pause_circle_outline, HudStyle.gold, n.text, at: at, needs: true));
      }
    }
    return out;
  }
}

/// The count chips of a report ("3 hits · 2 lost · 1 needs you"), or
/// "Quiet round".
class ReportChips extends StatelessWidget {
  final RoundReport report;
  final double size;

  /// Weather cards (events): coming or running; 0 without events.
  final int weather;

  /// Icon and number only, for a narrow place; the words stay as what is read out and shown on a long press.
  final bool short;

  const ReportChips({super.key, required this.report, this.size = 12, this.weather = 0, this.short = false});

  @override
  Widget build(BuildContext context) {
    Widget box(IconData icon, String text, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: color)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: size + 2, color: color),
            const SizedBox(width: 4),
            Flexible(child: Text(text, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w600))),
          ]),
        );
    Widget chip(IconData icon, String text, Color color, [int? count]) {
      if (!short || count == null) return box(icon, text, color);
      return Tooltip(message: text, child: Semantics(label: text, excludeSemantics: true, child: box(icon, '$count', color)));
    }

    final r = report;
    if (r.hits + r.losses + r.needs == 0) {
      final quiet = chip(
          Icons.history,
          r.done == 0 ? context.t('roundReport:quietRound') : context.t('roundReport:quietRoundDone', args: {'done': r.done}),
          HudStyle.muted);
      if (weather == 0) return quiet;
      return Wrap(spacing: 6, runSpacing: 4, children: [
        quiet,
        chip(Icons.cloud_outlined, context.t('roundReport:weatherChip', args: {'weather': weather}), HudStyle.gold, weather),
      ]);
    }
    return Wrap(spacing: 6, runSpacing: 4, children: [
      if (weather > 0)
        chip(Icons.cloud_outlined, context.t('roundReport:weatherChip', args: {'weather': weather}), HudStyle.gold, weather),
      if (r.hits > 0) chip(Icons.sports_martial_arts, context.t('roundReport:hits', count: r.hits), HudStyle.bad, r.hits),
      if (r.losses > 0)
        chip(Icons.close, context.t('roundReport:lostChip', args: {'count': r.losses}), HudStyle.bad, r.losses),
      if (r.needs > 0)
        chip(Icons.pause_circle_outline, context.t('roundReport:needChip', count: r.needs), HudStyle.gold, r.needs),
    ]);
  }
}

/// The report itself: "While you waited", then Under attack (by place),
/// Needs you and Done (folded). A tap on a line with a place shows it.
class RoundReportView extends StatefulWidget {
  final RoundReport report;
  final ValueChanged<Position> onLookAt;
  final VoidCallback onClose;

  /// Earlier reports (newest first) to page back through.
  final List<RoundReport> earlier;
  final bool big;

  /// What an entry's button opens (its `act`).
  final ValueChanged<ReportEntry>? onAct;

  /// Opens the research screen after a finished research (null: no button).
  final VoidCallback? onResearch;

  /// The weather section (events), shown first; null without events.
  final Widget? weather;

  /// How many weather cards it holds (for the chips).
  final int weatherCount;

  const RoundReportView({
    super.key,
    required this.report,
    required this.onLookAt,
    required this.onClose,
    this.earlier = const [],
    this.big = false,
    this.weather,
    this.weatherCount = 0,
    this.onAct,
    this.onResearch,
  });

  @override
  State<RoundReportView> createState() => _RoundReportViewState();
}

class _RoundReportViewState extends State<RoundReportView> {
  bool _doneOpen = false;
  int _back = 0;

  RoundReport get _shown => _back == 0 ? widget.report : widget.earlier[_back - 1];

  @override
  Widget build(BuildContext context) {
    final r = _shown;
    final row = widget.big ? 44.0 : 30.0;
    final font = widget.big ? 13.5 : 12.5;
    final attack = r.of(ReportSection.underAttack);
    final places = <String, List<ReportEntry>>{};
    for (final e in attack) {
      (places[e.place ?? context.t('roundReportView:elsewhere')] ??= []).add(e);
    }
    final needs = r.of(ReportSection.needsYou);
    final done = r.of(ReportSection.done);
    Widget section(IconData icon, String title, Color color, {VoidCallback? onTap, bool? open}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 3),
            child: Row(children: [
              Icon(icon, size: font + 1, color: color),
              const SizedBox(width: 6),
              Text(title,
                  style: TextStyle(color: color, fontSize: font - 2, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
              if (open != null) Icon(open ? Icons.expand_less : Icons.expand_more, size: font + 4, color: color),
            ]),
          ),
        );
    Widget line(ReportEntry e) => InkWell(
          key: ValueKey('report-${e.text}'),
          onTap: e.at == null ? null : () => widget.onLookAt(e.at!),
          child: Container(
            constraints: BoxConstraints(minHeight: row),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFF222C3A)))),
            padding: const EdgeInsets.only(left: 4),
            child: Row(children: [
              Icon(e.icon, size: font + 3, color: e.color),
              const SizedBox(width: 8),
              Expanded(child: Text(e.text, style: TextStyle(color: HudStyle.text, fontSize: font))),
              if (e.act != null && widget.onAct != null)
                TextButton(
                  key: ValueKey('report-act-${e.act}'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                  onPressed: () => widget.onAct!(e),
                  child: Text(e.actLabel ?? context.t('roundReport:open'), style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
                ),
              if (e.at != null) Icon(Icons.my_location, size: font + 3, color: HudStyle.gold),
            ]),
          ),
        );
    final first = [...attack, ...needs].where((e) => e.at != null).firstOrNull;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Icon(Icons.history, color: HudStyle.gold, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: _back == 0 ? context.t('roundReport:whileWaited') : context.t('roundReport:earlierRound'),
                style: TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: font + 1.5)),
            TextSpan(
                text: context.t('roundReport:roundRange', args: {'from': r.turn - 1, 'to': r.turn}),
                style: TextStyle(color: HudStyle.muted, fontSize: font - 1.5)),
          ])),
        ),
        IconButton(
          key: const ValueKey('reportClose'),
          tooltip: context.t('common:close'),
          onPressed: widget.onClose,
          icon: const Icon(Icons.close, color: HudStyle.muted),
          style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
        ),
      ]),
      ReportChips(report: r, size: font - 1, weather: _back == 0 ? widget.weatherCount : 0),
      Flexible(
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_back == 0 && widget.weather != null) widget.weather!,
            if (needs.isNotEmpty) ...[
              section(Icons.pause_circle_outline, context.t('roundReport:needsYou', args: {'count': needs.length}), HudStyle.gold),
              for (final e in needs) line(e),
            ],
            if (attack.isNotEmpty) ...[
              section(
                  Icons.sports_martial_arts,
                  r.hits + r.losses > 0
                      ? context.t('roundReport:underAttackPlaces', count: places.length)
                      : context.t('roundReport:fightingPlaces', count: places.length),
                  HudStyle.bad),
              for (final p in places.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 1),
                  child: Text(p.key, style: TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: font)),
                ),
                for (final e in p.value) line(e),
              ],
            ],
            if (done.isNotEmpty) ...[
              section(Icons.check_circle_outline, context.t('roundReport:done', args: {'count': done.length}), HudStyle.good,
                  open: _doneOpen, onTap: () => setState(() => _doneOpen = !_doneOpen)),
              if (_doneOpen) for (final e in done) line(e),
            ],
            if (r.isEmpty && (_back != 0 || widget.weather == null))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(context.t('roundReport:nothingHappened'), style: TextStyle(color: HudStyle.muted, fontSize: font)),
              ),
          ]),
        ),
      ),
      if (widget.onResearch != null && _back == 0 && done.any((e) => e.researched))
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 6),
          child: FilledButton(
            key: const ValueKey('chooseNextResearch'),
            style: FilledButton.styleFrom(
                backgroundColor: HudStyle.gold,
                foregroundColor: const Color(0xFF241A08),
                minimumSize: const Size(HudStyle.touch, 48),
                shape: const StadiumBorder()),
            onPressed: widget.onResearch,
            child: Text(context.t('roundReport:chooseResearch'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      const SizedBox(height: 4),
      Row(children: [
        if (first != null)
          TextButton.icon(
            key: const ValueKey('reportShowFirst'),
            onPressed: () => widget.onLookAt(first.at!),
            icon: const Icon(Icons.my_location, size: 16),
            label: Text(context.t('roundReport:showFirst')),
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
          ),
        const Spacer(),
        if (widget.earlier.isNotEmpty)
          TextButton.icon(
            key: const ValueKey('reportEarlier'),
            onPressed: () => setState(() => _back = (_back + 1) % (widget.earlier.length + 1)),
            icon: const Icon(Icons.history, size: 16),
            label: Text(_back < widget.earlier.length ? context.t('roundReport:earlierRound') : context.t('roundReport:latest')),
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch), foregroundColor: HudStyle.muted),
          ),
      ]),
    ]);
  }
}

/// The nearest city of [me] within 10 tiles of [p] by name, else the tile
/// ("(12, -4)"): places read as places, not as coordinates.
String nearestCityName(GameState state, String me, Position p) {
  Building? best;
  var dist = 11;
  for (final b in state.buildings) {
    if (b.type != BuildingType.cityCenter || b.ownerID != me) continue;
    final d = b.position.manhattanDistance(p);
    if (d < dist) (best, dist) = (b, d);
  }
  return best == null ? tileText(p) : CityArea.of(state).nameOf(best.id);
}
