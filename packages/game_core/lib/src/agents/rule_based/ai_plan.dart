import 'dart:math';
import 'dart:typed_data';

import '../../rules/capital_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile_map.dart';
import '../../models/resource/resource.dart';
import '../../models/research/technology.dart';
import '../../models/units/unit.dart';
import '../../rules/upkeep_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/territory.dart';
import 'ai_levels.dart';
import 'ai_memory.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';
import 'farm_work.dart';
import 'idle_army.dart';

/// What the AI is mainly trying to do this turn. Economy upkeep happens in
/// every phase; the phase decides what extra effort goes where.
enum AiPhase {
  /// No city yet: get the first one founded.
  found,

  /// Build up farms, camps and mines.
  grow,

  /// Economy is healthy: look for new land and settle it.
  expand,

  /// Build barracks and an army.
  armUp,

  /// Enemy fighters are close to my things.
  defend,

  /// The army is strong enough: take enemy cities.
  attack,
}

/// Targets, posture and the current phase, derived from the game state, the
/// threat model and the AI's profile.
class AiPlan {
  /// Cities the improved logic wants at most ('expandMax').
  static const expandMaxCities = 30;

  /// Cities the improved logic wants at most ('expandAll'): late in a long game
  /// the two Medium rivals hold about thirty cities each, and the free land
  /// still left decides who is ahead.
  static const expandAllCities = 50;

  /// Cities the next logic wants at most ('expandHuge'): on wide maps the
  /// improved logic reached the cap of fifty with land still free.
  static const expandHugeCities = 80;

  final AiPhase phase;
  final Posture posture;
  final ThreatAssessment threat;

  /// One farm, one lumber camp and one mine stand: from here on the economy
  /// can survive, so military spending is allowed beyond a real emergency.
  final bool economyGate;

  /// Worked out when first asked (see [decide]).
  late final int farmsTarget = _farms ?? _farmsWhenAsked!();
  final int? _farms;
  final int Function()? _farmsWhenAsked;
  final int lumberTarget;
  final int minesTarget;
  final int citiesTarget;
  final int armyTarget;

  /// How many barracks the AI wants (0 until an army is wanted).
  final int barracksTarget;

  /// Food kept back when training civilians, so a soldier is always affordable
  /// when the posture asks for one.
  final int foodReserve;

  /// True while the AI wants an army but has no barracks yet: other spending
  /// must leave enough for one, otherwise it is never affordable.
  final bool savingForBarracks;

  /// The enemy player this AI would attack (the weakest neighbour), if any.
  final String? targetOwner;

  /// Keep the army out of reach of visible enemy towers (set while it is too
  /// small to survive a siege: every tower fells units each round, AiView.towerKills).
  final bool avoidTowers;

  /// The AI researches (its level allows it and its economy runs).
  final bool wantsResearch;

  /// The dials of the player's level (see `AiLevels`); the modules read them
  /// through the getters below, never a level.
  final AiProfile profile;

  /// The economy can carry another city and there are fewer than wanted:
  /// settlers are trained in any phase but defence.
  final bool wantsExpansion;

  /// The wall the whole army should break open (null if none is in the way).
  final String? breachId;

  /// Enemy fighters stand close to one of my cities (not only to a farm or a
  /// tower out in the field). Only such a fight stops the settling in the
  /// defence phase of the next logic.
  final bool doorstep;

  /// The player also plays the parts in development (see [AiProfile.next]).
  bool get next => profile.next;

  /// Ambition's first package: wealth into soldiers, towers per city,
  /// upgrades by payback (see `AiLevels.strategicArmy`).
  bool get strategicArmy => profile.has(AiLevels.strategicArmy);

  /// Ambition's second package: land past ten cities, more towers, keeping up
  /// with the largest army, war aims (see `AiLevels.playsToWin`).
  bool get playsToWin => profile.has(AiLevels.playsToWin);

  /// The army gathers before it storms: a campaign city, staging at the edge
  /// of tower reach, siege towers, defenders and attackers apart.
  bool get gathers => profile.coordination.atLeast(Coordination.gathered);

  /// The army acts on every front at once: a group per enemy group, field
  /// war, counter-strikes, siege crews, air power.
  bool get allFronts => profile.coordination == Coordination.full;

  /// Focused fire, free hits on anything in reach, closing in to strike first.
  bool get focusedFire => profile.tactics.atLeast(TacticsLevel.standard);

  /// Evading a stronger group, kiting, reckoning the order of turns.
  bool get fullTactics => profile.tactics == TacticsLevel.full;

  /// The army is strong enough to attack [targetOwner] (whatever the phase).
  final bool attackReady;

  /// The city of [targetOwner] the whole army goes for (improved logic: where
  /// its defence is thinnest for the way there); null to let every unit take
  /// the nearest.
  final Position? campaignTarget;

  /// No city of [targetOwner] can be reached by
  /// land (water between, no dam): the army holds instead of walking into the
  /// shore, and the sky or the sea is the way.
  final bool landShut;

  /// "AI defends" of the Combat AI (see [defendingOnly]); never set for a computer player.
  final bool defendOnly;

  /// Whether a building at [p] may be chosen as a target: always, except when only defending, where it has to stand on my land.
  bool mayTarget(GameState state, String me, Position p) => !defendOnly || Territory.of(state).claimedBy(me, p);

  /// This plan without any campaign: the army defends while enemies are near ([threatened]) and holds otherwise.
  AiPlan defendingOnly({required bool threatened}) => AiPlan(
        phase: threatened ? AiPhase.defend : AiPhase.grow,
        posture: posture,
        threat: threat,
        economyGate: economyGate,
        farmsWhenAsked: () => farmsTarget,
        lumberTarget: lumberTarget,
        minesTarget: minesTarget,
        citiesTarget: citiesTarget,
        armyTarget: armyTarget,
        barracksTarget: barracksTarget,
        foodReserve: foodReserve,
        savingForBarracks: savingForBarracks,
        targetOwner: null,
        avoidTowers: avoidTowers,
        wantsResearch: wantsResearch,
        profile: profile,
        wantsExpansion: wantsExpansion,
        breachId: null,
        doorstep: doorstep,
        landShut: landShut,
        defendOnly: true,
      );

  /// Give [farmsTarget], or [farmsWhenAsked] to work it out only if it is read.
  AiPlan({
    required this.phase,
    required this.posture,
    required this.threat,
    required this.economyGate,
    int? farmsTarget,
    int Function()? farmsWhenAsked,
    required this.lumberTarget,
    required this.minesTarget,
    required this.citiesTarget,
    required this.armyTarget,
    required this.barracksTarget,
    required this.foodReserve,
    required this.savingForBarracks,
    required this.targetOwner,
    required this.avoidTowers,
    required this.wantsResearch,
    this.profile = AiProfile.balanced,
    required this.wantsExpansion,
    required this.breachId,
    this.doorstep = true,
    this.attackReady = false,
    this.campaignTarget,
    this.landShut = false,
    this.defendOnly = false,
  })  : _farms = farmsTarget,
        _farmsWhenAsked = farmsWhenAsked;

  static AiPlan decide(AiView v, AiMemory mem, AiProfile profile) {
    final cities = v.myCities.length;
    final turn = v.turn;
    final farms = v.buildingCount(BuildingType.farm);

    final gate = farms >= 1 &&
        v.buildingCount(BuildingType.lumberCamp) >= 1 &&
        v.buildingCount(BuildingType.mine) >= 1;
    final threat = ThreatModel.assess(v, mem, profile, economyGate: gate);
    final posture = threat.posture;

    // More farms when the units eat more than the farms bring in. The pass that
    // only looks for a war target never asks, and the food balance is not free.
    int farmsTarget() {
      final foodNet = UpkeepRules.netFood(v.state, v.me);
      final hungry = foodNet < 0 && v.amount(ResourceType.food) < -foodNet * 25;
      final extraFarms = hungry ? ((-foodNet) / 12).ceil().clamp(1, 6) : 0;
      return ((2 + 2 * cities + turn ~/ 12).clamp(2, 5 * cities + 2)) + extraFarms;
    }

    final lumberTarget = (1 + cities + turn ~/ 30).clamp(1, 2 * cities + 1);
    final minesTarget = (1 + cities + turn ~/ 25).clamp(1, 2 * cities + 1);
    final k = mem.knobs;
    // The improved logic prefers a rival whose army is busy with somebody else.
    final busy = AiExperiment.on('busyTarget') ? 0.7 : 1.0;
    // Improved logic: free land is worth settling past ten cities (each one
    // raises the army the AI keeps and what it produces).
    final landGrab = profile.has(AiLevels.playsToWin);
    final moreCities = landGrab && AiExperiment.on('expandMore');
    // Improved logic ('expandMax'): while free land is left, a long game is decided
    // by land; the cap of sixteen cities left it to the rival.
    final maxCities = landGrab && AiExperiment.on('expandMax');
    final allCities = landGrab && AiExperiment.on('expandAll');
    final hugeCities = profile.next && AiExperiment.on('expandHuge');
    final citiesTarget = ((2 + turn ~/ (moreCities ? 16 : 20)) * k.citiesFactor * profile.settlingFactor)
        .round()
        .clamp(2, maxCities ? (allCities ? (hugeCities ? expandHugeCities : expandAllCities) : expandMaxCities) : moreCities ? 16 : 10);

    // Where the siege would happen, and how big an army it needs.
    final leader = profile.arsenal.watchesResearchRace && v.state.researchVictory
        ? v.state.activePlayerIds.where((id) => id != v.me && ResearchRules.runningFinal(v.state, id)).firstOrNull
        : null;
    // Whoever holds its captured capital is the one to fight, while they are at war.
    final claim = CapitalRules.claimOf(v.state, v.me);
    // Not across the water while another enemy can be walked to: the countdown would be spent at the shore.
    final retake = claim != null &&
            DiplomacyRules.atWar(v.state, v.me, claim.holder) &&
            IdleArmy.preferReachable(v, mem, profile, claim.holder) == claim.holder
        ? claim
        : null;
    // A war enemy the army can walk to goes before one it cannot.
    final targetOwnerEarly = retake?.holder ??
        leader ??
        IdleArmy.preferReachable(v, mem, profile, v.weakestNeighbour(distanceWeight: k.distanceWeight, busyDiscount: busy));
    final probe = v.army.firstOrNull;
    // Only cities the army can reach by land are a campaign's goal;
    // a weak city across the water drew the whole army to the shore for good.
    final walker = probe == null ? null : v.army.where((u) => u.type != UnitType.paratrooper).firstOrNull;
    final byLandCheck = targetOwnerEarly != null && walker != null;
    final unreachable = byLandCheck ? _unreachableCities(v, mem, targetOwnerEarly, walker.position) : const <Position>{};
    // Borders closed to players at peace shut off more than water does.
    final shut = byLandCheck ? IdleArmy.shutCities(v, mem, profile, targetOwnerEarly) : const <Position>{};
    // No city of the rival known by land (under fog often only the one seen
    // across the water, or none): the nearest building of it that is, to
    // find more. With none of those either the land is shut.
    final cityCount = byLandCheck ? v.citiesOf(targetOwnerEarly).length : 0;
    final noCityByLand = byLandCheck && unreachable.length == cityCount;
    // A public research lead does not disclose where the labs stand.
    final labs = leader != null && walker != null && v.opponents.contains(leader)
        ? researchSites(v, leader, walker.position) : const <Building>[];
    final access = labs.isEmpty ? const <int, bool>{} : landReachable(v, walker!.position,
        [for (final b in labs) b.position]);
    final lab = labs.where((b) => access[tileKey(b.position)] == true).firstOrNull;
    final byLand = noCityByLand ? _reachableBuilding(v, mem, targetOwnerEarly, walker.position) : null;
    final landShut = noCityByLand && cityCount > 0 && byLand == null && lab == null;
    // The old capital itself is the goal of the campaign, if it is known and can be walked to.
    final oldCapital = retake == null
        ? null
        : v.citiesOf(retake.holder).where((c) => c.id == retake.cityId && !unreachable.contains(c.position)).firstOrNull;
    final campaign = oldCapital?.position ??
        lab?.position ??
        byLand ??
        (profile.coordination.atLeast(Coordination.gathered) && AiExperiment.on('campaign') && targetOwnerEarly != null
            ? campaignTargetOf(v, targetOwnerEarly,
                keep: AiExperiment.on('stickyCampaign') ? mem.lastCampaign : null, skip: {...unreachable, ...shut})
            : null);
    // Next logic: the city chosen stays the goal while it is still the rival's
    // and no other one is clearly better. The cost of each city is measured
    // from where the army stands, which moves as it marches: two cities of
    // about the same cost took turns as the goal, and the army walked to and fro.
    mem.lastCampaign = campaign;
    final siegeTarget = (targetOwnerEarly == null || probe == null)
        ? null
        : campaign ?? v.attackTargetOf(targetOwnerEarly, probe.position);
    // The breach is looked for every few turns (it is the dearest question the
    // AI asks) and again at once when the wall chosen is gone.
    Building? breach;
    if (siegeTarget != null && probe != null) {
      final key = '${siegeTarget.x},${siegeTarget.y}';
      final cached = mem.breachCache[key];
      final wall = cached?.$2 == null ? null : v.enemyBuildingById(cached!.$2!);
      final stillThere = cached?.$2 == null || wall != null;
      if (cached != null && v.turn - cached.$1 < 3 && stillThere) {
        breach = wall;
      } else {
        breach = v.findBreach(probe, siegeTarget);
        mem.breachCache[key] = (v.turn, breach?.id);
      }
    }
    final siegeNeed = siegeTarget == null ? 0 : v.siegeNeed(breach?.position ?? siegeTarget);

    // Own ambition: once the economy works, the AI builds a barracks and a
    // small army by itself, whatever the others do.
    final ambitious = gate && turn >= profile.barracksTurn;
    final wantsArmy = gate && (posture != Posture.calm || ambitious);

    // Army size: grows with time and cities, scaled by caution and posture.
    final foodSurplus = ((v.amount(ResourceType.food) - 800) ~/ 200).clamp(0, 12);
    final postureFactor = switch (posture) {
      Posture.calm => 0.5,
      Posture.wary => 1.0,
      Posture.defensive => 1.5,
    };
    // Hoarded wealth is worth nothing: a rich AI keeps raising its army.
    final wealth = v.amount(ResourceType.food) +
        v.amount(ResourceType.wood) +
        v.amount(ResourceType.stone);
    // A player that plays strategically (Medium) turns its richer economy into
    // soldiers faster: wealth counts for more and the army may grow larger.
    final strategic = profile.has(AiLevels.strategicArmy);
    final wealthBonus = strategic ? (wealth ~/ 600).clamp(0, 120) : (wealth ~/ 1500).clamp(0, 60);
    final armyBase = 2 + turn ~/ 8 + 2 * cities + foodSurplus + wealthBonus;
    final armyCap = (60 + 15 * cities) * (strategic ? 2 : 1);
    var armyTarget = (armyBase * profile.armyFactor * postureFactor * k.armyFactor)
        .round()
        .clamp(wantsArmy ? 2 : 0, armyCap);
    // Next logic: at peace the army stays small, and a neighbour that armed
    // meanwhile broke the pact and walked over it. The army does not fall far
    // behind the largest one seen of a player that is not an ally.
    if (wantsArmy && profile.has(AiLevels.playsToWin) && AiExperiment.on('matchArmy')) {
      final floor = (matchShare * _largestRivalArmy(v, mem, turn)).round();
      if (armyTarget < floor) armyTarget = floor.clamp(0, armyCap);
    }
    // Facing towers, the army must grow to siege size before it moves.
    if (wantsArmy && gate && siegeNeed > 0) {
      armyTarget = armyTarget < siegeNeed + 5 ? (siegeNeed + 5).clamp(0, armyCap) : armyTarget;
    }

    final barracksTarget = !wantsArmy
        ? 0
        : (posture == Posture.calm ? 1 + cities ~/ 3 : 1 + cities ~/ 2) * (strategic ? 2 : 1);
    final savingForBarracks =
        cities > 0 && wantsArmy && v.buildingCount(BuildingType.barracks) == 0;

    final foodReserve = switch (posture) {
      Posture.calm => 0,
      Posture.wary => profile.wariness,
      Posture.defensive => 2 * profile.wariness,
    };

    final targetOwner = retake?.holder ??
        leader ??
        IdleArmy.preferReachable(v, mem, profile, v.weakestNeighbour(distanceWeight: k.distanceWeight, busyDiscount: busy));
    final threats = v.threatsNear(radius: 7);
    final threatStrength = threats.fold(0.0, (sum, u) => sum + AiView.powerOf(v.state, u));
    // Starting an attack needs the full siege army (more after heavy losses).
    // Once under way it goes on while 60% of it is left: stopping halfway
    // wastes everything already spent on the breach.
    final signature = v.myCities.length * 1000 + v.enemyCities.length;
    if (signature != mem.citySignature) {
      mem.citySignature = signature;
      mem.citiesChangedTurn = turn;
    }
    final bold = mem.impatience(turn);
    // Next logic: an army out of sight is not gone. What was seen of the
    // rival's army is remembered and fades slowly; without this a big enemy
    // army that left the view made an attack look safe, the next sight of it
    // called the attack off, and a far campaign turned back again and again.
    double? knownDefence;
    if (AiExperiment.on('remember') && targetOwner != null) {
      final seen = v.defenceOf(targetOwner, towers: false);
      final last = mem.seenDefence[targetOwner];
      final remembered = last == null ? 0.0 : last.$2 * pow(rememberFade, turn - last.$1);
      if (seen >= remembered) mem.seenDefence[targetOwner] = (turn, seen);
      knownDefence = max(seen, remembered);
    }
    // Taking a capital back does not wait for the safest odds: the countdown runs.
    final urgency = retake != null ? retakeBoldness : 0.0;
    final need = retake != null ? (siegeNeed * 0.6).round() : siegeNeed;
    final attackReady = _attackReady(
            v, targetOwner, profile, mem.attackPenalty - bold + k.attackBoldness - urgency, need, campaign,
            known: knownDefence) ||
        (mem.lastPhase == AiPhase.attack.name &&
            _attackReady(v, targetOwner, profile, -bold + k.attackBoldness - urgency, (siegeNeed * 0.6).round(), campaign,
                known: knownDefence));
    final wantsExpansion = turn >= 6 &&
        cities < citiesTarget &&
        // Two farms or farmers first, unless there are no fields for them.
        (farms + v.unitCount(UnitType.farmer) >= 2 ||
            FarmWork.fields(v, v.unitCount(UnitType.farmer) + 1) <= v.unitCount(UnitType.farmer)) &&
        v.amount(ResourceType.food) >= 100 + foodReserve;

    final atDoorstep =
        threats.any((t) => v.myCities.any((c) => c.position.manhattanDistance(t.position) <= doorstepRadius));
    // Next logic: two even rivals whose armies meet out at the farms and towers
    // between them both stay in defence for good, as neither is ever twice as
    // strong as the other. While no enemy stands at a city and the army can
    // hold the threat with the usual margin and still match what defends the
    // campaign city, it goes on the attack: the force allocation keeps the
    // defenders at the threat and sends the rest on the campaign.
    final fieldWar = profile.coordination == Coordination.full &&
        AiExperiment.on('fieldWar') &&
        cities > 0 &&
        threats.isNotEmpty &&
        !atDoorstep &&
        campaign != null &&
        targetOwner != null &&
        v.armyPower >= fieldWarHold * threatStrength + localDefence(v, campaign);

    // The level's reaction time: a chance is seized, and a threat to the cities
    // answered, only once it has lasted that many rounds (each signal is
    // asked every turn, so a break starts its count again).
    final counter = _counterStrike(v, profile, targetOwner, threatStrength);
    final fieldWarNow = mem.held('fieldWar', fieldWar, turn, profile.reactionChance);
    final defendNow = mem.held(
        'defend',
        (threats.isNotEmpty || posture == Posture.defensive && threat.fightersClose) &&
            !(attackReady && v.armyPower > 2.0 * threatStrength) &&
            !counter,
        turn,
        profile.reactionDefence);
    final attackNow = mem.held('attack', attackReady || counter, turn, profile.reactionChance);

    AiPhase phase;
    if (cities == 0) {
      phase = AiPhase.found;
    } else if (fieldWarNow) {
      phase = AiPhase.attack;
    } else if (defendNow) {
      // A threat only pins the AI down if its army cannot simply crush it.
      phase = AiPhase.defend;
    } else if (attackNow || _keepAttacking(mem, profile, attackReady)) {
      phase = AiPhase.attack;
    } else if (wantsArmy && posture != Posture.calm && v.army.length < armyTarget) {
      phase = AiPhase.armUp;
    } else if (wantsExpansion) {
      phase = AiPhase.expand;
    } else if (wantsArmy && v.army.length < armyTarget) {
      phase = AiPhase.armUp;
    } else {
      phase = AiPhase.grow;
    }

    // Calm phases do not flip every turn: a phase lasts at least a few turns,
    // unless something urgent (no city, enemies close) decides.
    const urgent = {AiPhase.found, AiPhase.defend};
    final previous = AiPhase.values.where((p) => p.name == mem.lastPhase).firstOrNull;
    if (previous != null &&
        previous != phase &&
        !urgent.contains(phase) &&
        !urgent.contains(previous) &&
        turn - mem.phaseSince < 4) {
      phase = previous;
    }
    if (phase.name != mem.lastPhase) {
      mem.lastPhase = phase.name;
      mem.phaseSince = turn;
    }

    // A small army must not walk into tower fire: each tower in sight takes
    // units every round (AiView.towerKills).
    // Towers fall by damage: an army with the siege units (and hitters) to
    // bring every known tower into breach within a few rounds does not hold back.
    final avoidTowers = siegeNeed > 0 &&
        v.army.length < siegeNeed &&
        !(profile.coordination == Coordination.full &&
            AiExperiment.on('breachSiege') &&
            v.knownEnemyTowers.every((t) => v.canBreak(t, radius: 20)));

    return AiPlan(
      phase: phase,
      posture: posture,
      threat: threat,
      economyGate: gate,
      farmsWhenAsked: farmsTarget,
      lumberTarget: lumberTarget,
      minesTarget: minesTarget,
      citiesTarget: citiesTarget,
      armyTarget: armyTarget,
      barracksTarget: barracksTarget,
      foodReserve: foodReserve,
      savingForBarracks: savingForBarracks,
      targetOwner: targetOwner,
      avoidTowers: avoidTowers,
      wantsResearch: profile.researches && gate && turn >= 10,
      profile: profile,
      wantsExpansion: wantsExpansion,
      breachId: breach?.id,
      doorstep: !AiExperiment.on('settleInWar') || atDoorstep,
      attackReady: attackReady,
      campaignTarget: campaign,
      landShut: landShut,
    );
  }

  /// Improved logic: an enemy that keeps its army hovering at my cities must not
  /// pin me down for good. Clearly stronger than everything I know of it
  /// (army and towers) and than the threat at home, I strike back at it; the
  /// force allocation keeps enough fighters at home against the raiders.
  /// Next logic: an attack under way is called off only after it has not
  /// been ready for [stickyRounds] rounds in a row: a single sight of the
  /// enemy's army near the target used to turn a far campaign back for the
  /// minimum length of a phase, again and again, so it never arrived.
  static bool _keepAttacking(AiMemory mem, AiProfile profile, bool attackReady) {
    if (!AiExperiment.on('stickyAttack')) return false;
    if (attackReady || mem.lastPhase != AiPhase.attack.name) {
      mem.attackNotReady = 0;
      return false;
    }
    mem.attackNotReady++;
    return mem.attackNotReady < stickyRounds;
  }

  static const stickyRounds = 3;

  /// The share of the largest rival army the next logic keeps at least.
  static const double matchShare = 0.8;

  /// Fighters of the largest army seen of a player that is not my ally;
  /// what went out of sight is remembered and fades like [rememberFade].
  static double _largestRivalArmy(AiView v, AiMemory mem, int turn) {
    final counts = <String, int>{};
    for (final u in v.enemyArmy) {
      counts[u.ownerID] = (counts[u.ownerID] ?? 0) + 1;
    }
    var largest = 0.0;
    for (final owner in {...counts.keys, ...mem.seenArmies.keys}) {
      if (v.state.diplomacy.status(v.me, owner) == DiplomaticStatus.alliance) continue;
      final seen = (counts[owner] ?? 0).toDouble();
      final last = mem.seenArmies[owner];
      final remembered = last == null ? 0.0 : last.$2 * pow(rememberFade, turn - last.$1);
      if (seen >= remembered) mem.seenArmies[owner] = (turn, seen);
      largest = max(largest, max(seen, remembered));
    }
    return largest;
  }

  /// How close to a city enemy fighters must be to stop the settling in the
  /// defence phase (next logic).
  static const doorstepRadius = 6;

  static bool _counterStrike(AiView v, AiProfile profile, String? owner, double threatStrength) {
    if (profile.coordination != Coordination.full || !AiExperiment.on('counter') || owner == null) return false;
    if (!v.opponents.contains(owner)) return false; // only an enemy I am at war with
    return v.armyPower >= counterRatio * v.defenceOf(owner) && v.armyPower >= 2 * threatStrength;
  }

  static const counterRatio = 1.3;

  /// Whether [cost] can be paid without eating into the barracks reserve.
  bool canSpend(AiView v, Map<ResourceType, int> cost, {String? against}) {
    if (!v.canAfford(cost)) return false;
    if (savingForBarracks) {
      final reserve = baseBuildingCosts[BuildingType.barracks] ?? const {};
      for (final e in reserve.entries) {
        if (v.amount(e.key) - (cost[e.key] ?? 0) < e.value) return false;
      }
    }
    if (phase == AiPhase.defend || _againstResearchLeader(v, against)) return true;
    final agi = agiReserve(v, profile);
    for (final e in agi.entries) {
      // A food-only recruit cannot reduce any chapter resource.
      final debit = cost[e.key] ?? 0;
      if (debit > 0 && v.amount(e.key) - debit < e.value) return false;
    }
    return true;
  }

  /// Use the nearest known research site. Which university started the
  /// chapter is private, even when the countdown is public.
  static List<Building> researchSites(AiView v, String owner, Position from) {
    final sites = v.enemyBuildings.where((b) => b.ownerID == owner &&
        (b.type == BuildingType.library || b.type == BuildingType.university)).toList();
    sites.sort((a, b) {
      final cost = a.position.manhattanDistance(from).compareTo(b.position.manhattanDistance(from));
      return cost == 0 ? a.id.compareTo(b.id) : cost;
    });
    return sites;
  }

  /// Restrict priorities to known targets at war. The race is public but
  /// does not reveal the locations of unseen buildings.
  List<Building> raceTargets(AiView v, List<Building> candidates) {
    if (!profile.arsenal.watchesResearchRace || !v.state.researchVictory || candidates.length < 2) {
      return candidates;
    }
    final race = v.researchRace;
    final urgent = candidates.where((b) =>
        race[b.ownerID]?.running?.techId == ResearchRules.victoryTech &&
        v.opponents.contains(b.ownerID)).toList();
    if (urgent.isEmpty) return candidates;
    final goal = campaignTarget;
    if (goal == null || !urgent.any((b) => b.ownerID == targetOwner)) return urgent;
    final near = urgent.where((b) => b.ownerID == targetOwner && b.position.manhattanDistance(goal) <= 6).toList();
    return near.isEmpty ? urgent : near;
  }

  static bool _againstResearchLeader(AiView v, String? id) {
    if (id == null) return false;
    final race = v.researchRace[id];
    return race != null && (race.stage >= 1 || race.running?.techId == ResearchRules.victoryTech);
  }

  static final _ordinaryFinalEra = {
    for (final t in TechTree.standard.technologies)
      if (t.era == 6 && t.id != 'agi_1' && t.id != ResearchRules.victoryTech) t.id,
  };

  /// The next AGI payment that this player must keep available.  It is
  /// derived from the state, so it disappears automatically when research is
  /// started, the library is lost, or the race is complete.
  static Map<ResourceType, int> agiReserve(AiView v, AiProfile profile) {
    if (!profile.arsenal.watchesResearchRace || !v.state.researchVictory) return const {};
    if (!ResearchRules.hasLibrary(v.state, v.me) ||
        !v.myBuildings.any((b) => b.type == BuildingType.university)) return const {};
    final r = v.state.researchOf(v.me);
    if (r.active.values.any((a) => a.techId == 'agi_1' || a.techId == ResearchRules.victoryTech)) return const {};
    if (!r.completed.contains('computers') && !r.completed.contains('agi_1')) return const {};
    final ordinary = _ordinaryFinalEra;
    String? next;
    if (!r.completed.contains('agi_1') && ordinary.every(r.completed.contains)) {
      next = 'agi_1';
    } else if (r.completed.contains('agi_1') && !r.completed.contains(ResearchRules.victoryTech)) {
      next = ResearchRules.victoryTech;
    }
    if (next == null) return const {};
    final tech = TechTree.standard.technologies.firstWhere((t) => t.id == next);
    return EraRules.costOf(tech);
  }

  /// The army is clearly stronger than what the AI can see of the target's
  /// defence (army and towers), by the factor the profile asks for. Works
  /// against a turtle too: it just takes a bigger army.
  static bool _attackReady(
      AiView v, String? target, AiProfile profile, double penalty, int siegeNeed, Position? campaign,
      {double? known}) {
    if (target == null) return false;
    // No attack in the first rounds, and the nearer the enemy city the longer
    // the wait: neighbours get time to build up before they are overrun.
    final gap = v.cityDistanceTo(target);
    final noRushBefore = gap == null ? 0 : (30 + 2 * gap).clamp(40, 100);
    if (v.turn < profile.earliestAttackTurn || v.turn < noRushBefore) return false;
    final mine = v.army;
    if (mine.length >= 3 && v.armySizeOf(target) == 0 && v.defenceOf(target) == 0 && (known ?? 0) == 0) {
      return true;
    }
    // Cautious AIs assume a bit more is out there than they can see.
    // Towers are judged separately: they do not fight a battle, they bleed an
    // army that is on the move, so what matters is whether it is big enough
    // for the siege (and a bit bigger after recent heavy losses).
    // The improved logic weighs only what can defend the city it goes for.
    final total = max(v.defenceOf(target, towers: false), known ?? 0);
    var defence = campaign != null && AiExperiment.on('localDefence') ? localDefence(v, campaign) : total;
    // Only what is in sight counts locally, and the rest of the rival's army
    // comes to help within a few rounds: never assume less than a good part
    // of everything it is known to have.
    if (campaign != null && AiExperiment.on('localDefence') && AiExperiment.on('defenceFloor')) {
      defence = max(defence, defenceFloor * total);
    }
    defence *= 1 + 0.3 * profile.caution;
    final strongEnough =
        v.armyPower > profile.attackRatio * (1 + penalty) * defence;
    final bigEnough = v.army.length >= siegeNeed * (1 + 0.25 * penalty);
    return mine.length >= AiLevels.waveSize(profile.coordination) && strongEnough && bigEnough;
  }

  /// The share of the rival's whole known defence a campaign reckons with at
  /// least, however thin the defence near its target looks.
  static const double defenceFloor = 0.7;

  /// How much of the threat's strength stays to hold it when the next logic
  /// goes on the attack in a war out in the field (as in the force allocation).
  static const double fieldWarHold = 1.6;

  /// How fast (per round) the remembered strength of a rival's army fades
  /// while it is out of sight (next logic): about half after 35 rounds.
  static const double rememberFade = 0.98;

  /// Strength of the enemy fighters that can come to the defence of [p]
  /// within a few rounds (improved logic).
  static double localDefence(AiView v, Position p, {int radius = 14}) => v.visibleEnemyUnits
      .where((u) => u.isCombatUnit && !u.isAir && u.position.manhattanDistance(p) <= radius)
      .fold(0.0, (sum, u) => sum + AiView.powerOf(v.state, u));

  /// The city of [owner] the campaign should go for: the one where the way
  /// is short and the defence thin. Each fighter nearby counts like a few
  /// tiles more of way, a tower like many (it fells units every round).
  static Position? campaignTargetOf(AiView v, String owner, {Position? keep, Set<Position> skip = const {}}) {
    final cities = v.citiesOf(owner);
    if (cities.isEmpty) return null;
    final army = v.army;
    Position origin;
    if (army.isNotEmpty) {
      var sx = 0, sy = 0;
      for (final u in army) {
        sx += u.position.x;
        sy += u.position.y;
      }
      origin = Position(x: (sx / army.length).round(), y: (sy / army.length).round());
    } else {
      final home = v.myCities.firstOrNull;
      if (home == null) return null;
      origin = home.position;
    }
    Position? best;
    var bestCost = double.infinity;
    // The rival's capital is worth a longer march: who takes it may get the whole realm.
    final capital = v.enemyCapitalOf(owner);
    for (final c in cities) {
      if (skip.contains(c.position)) continue;
      final towers = v.knownEnemyTowers
          .where((t) => t.ownerID == owner && t.position.manhattanDistance(c.position) <= 6)
          .fold(0.0, (sum, t) => sum + 1 + v.towerKills(t));
      final cost = c.position.manhattanDistance(origin) +
          localDefence(v, c.position, radius: 10) / 15 +
          12 * towers -
          (c.id == capital ? capitalBonus : 0) -
          (c.position == keep ? campaignStick : 0);
      if (cost < bestCost) {
        bestCost = cost;
        best = c.position;
      }
    }
    // The library holds all of the owner's research: taking it costs them
    // every technology. Worth a longer march than the nearest city.
    if (AiExperiment.on('library') && AiExperiment.on('libraryTarget')) {
      for (final b in v.enemyLibraries) {
        if (b.ownerID != owner) continue;
        final towers = v.knownEnemyTowers
            .where((t) => t.ownerID == owner && t.position.manhattanDistance(b.position) <= 6)
            .fold(0.0, (sum, t) => sum + 1 + v.towerKills(t));
        final cost = b.position.manhattanDistance(origin) +
            localDefence(v, b.position, radius: 10) / 15 +
            12 * towers -
            libraryBonus -
            (b.position == keep ? campaignStick : 0);
        if (cost < bestCost) {
          bestCost = cost;
          best = b.position;
        }
      }
    }
    return best;
  }

  /// How much cheaper (in tiles) the city the campaign already goes for
  /// counts (next logic), so that the goal does not flip between two cities.
  static const double campaignStick = 12;

  /// How many tiles farther the army marches for the enemy's library.
  static const double libraryBonus = 25;

  /// How many tiles farther it marches for the enemy's capital.
  static const int capitalBonus = 20;

  /// How much bolder an attack is that wins back the own capital.
  static const double retakeBoldness = 0.35;

  /// the cities of [owner] the army at [from]
  /// cannot reach by land. Land is every walkable tile and every dam; the
  /// buildings on it are left out (a wall can be broken, a city taken). Worked
  /// out anew every [landReachEvery] rounds, or when the army moved far.
  static Set<Position> _unreachableCities(AiView v, AiMemory mem, String owner, Position from) {
    final cities = v.citiesOf(owner);
    final stale = v.turn - mem.landReachTurn >= landReachEvery ||
        mem.landReachFrom == null ||
        mem.landReachFrom!.manhattanDistance(from) > 12 ||
        cities.any((c) => !mem.landReach.containsKey(_tileKey(c.position)));
    if (stale) {
      mem.landReachTurn = v.turn;
      mem.landReachFrom = from;
      mem.landReach
        ..clear()
        ..addAll(landReachable(v, from, [for (final c in cities) c.position]));
    }
    return {
      for (final c in cities)
        if (mem.landReach[_tileKey(c.position)] == false) c.position,
    };
  }

  static const landReachEvery = 10;

  /// the building of [owner] nearest [from] that
  /// can be reached by land (of the [landReachOthers] nearest), worked out
  /// as often as the cities.
  static Position? _reachableBuilding(AiView v, AiMemory mem, String owner, Position from) {
    if (v.turn - mem.landOtherTurn < landReachEvery && mem.landOtherFrom != null &&
        mem.landOtherFrom!.manhattanDistance(from) <= 12 &&
        (mem.landOther == null || v.enemyBuildingsOf(owner).any((b) => b.position == mem.landOther))) {
      return mem.landOther;
    }
    final others = [
      for (final b in v.enemyBuildingsOf(owner))
        if (b.type != BuildingType.cityCenter) b.position,
    ]..sort((a, b) => a.manhattanDistance(from).compareTo(b.manhattanDistance(from)));
    final near = others.take(landReachOthers).toList();
    final reach = landReachable(v, from, near);
    mem.landOtherTurn = v.turn;
    mem.landOtherFrom = from;
    mem.landOther = near.where((p) => reach[tileKey(p)] == true).firstOrNull;
    return mem.landOther;
  }

  static const landReachOthers = 30;

  /// The most tiles one search for [landReachable] looks at.
  static const landReachTiles = 60000;

  static int _tileKey(Position p) => tileKey(p);

  /// One integer per tile (for sets and maps of tiles).
  static int tileKey(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);

  /// Per goal (by tile key): whether it can be reached by land from [from]
  /// (walkable tiles and dams, buildings left out), within a box around the
  /// start and the goals. A goal the search did not settle (too many tiles)
  /// counts as reachable.
  static Map<int, bool> landReachable(AiView v, Position from, List<Position> goals) {
    if (goals.isEmpty) return <int, bool>{};
    final map = v.state.map;
    final dams = _damsOf(v.state.buildings);
    // The answer is made by the map, the dams, the start and the goals alone: the
    // same question again (the army stands where it stood, the rival's cities
    // are the same) has the answer of the last time, as long as the map can be
    // walked on where it could be then. (The answer is only read.) Dozens of
    // computer players ask, each again only some rounds later, so many answers are
    // kept, found by a number made of the start and the goals.
    var place = from.x * 31 + from.y;
    for (final g in goals) {
      place = (((place * 37 + g.x) & 0xffffff) * 41 + g.y) & 0xffffff;
    }
    final m = _reachMemo[place];
    if (m != null &&
        m.fromX == from.x &&
        m.fromY == from.y &&
        _samePlaces(m.goals, goals) &&
        m.dams.length == dams.length &&
        m.dams.containsAll(dams) &&
        TileMap.sameLand(m.map, map)) {
      // (the map as it is now is as good, and stays comparable with those to come)
      m.map = map;
      return m.out;
    }
    final out = _landFlood(map, dams, from, goals);
    // The oldest goes; the maps of the answers are not kept beyond that.
    if (m == null && _reachMemo.length >= _reachMemoSize) _reachMemo.remove(_reachMemo.keys.first);
    _reachMemo[place] = _ReachMemo(map, dams, from.x, from.y, List.of(goals), out);
    return out;
  }

  /// The tiles of the dams of [buildings], kept per list: the question above is
  /// asked many times of the same list, and a late game has thousands of buildings.
  static Set<int> _damsOf(List<Building> buildings) => _damsKept[buildings] ??= {
        for (final b in buildings)
          if (b.type == BuildingType.dam) _tileKey(b.position),
      };

  static final Expando<Set<int>> _damsKept = Expando();

  static bool _samePlaces(List<Position> a, List<Position> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].x != b[i].x || a[i].y != b[i].y) return false;
    }
    return true;
  }

  /// The latest answers of [landReachable] (a map keeps them in the order they were first asked).
  static final Map<int, _ReachMemo> _reachMemo = {};
  static const _reachMemoSize = 256;

  /// Forgets the kept answers (for tests that compare a kept answer with a fresh one).
  static void forgetReach() => _reachMemo.clear();

  static Map<int, bool> _landFlood(TileMap map, Set<int> dams, Position from, List<Position> goals) {
    final out = <int, bool>{};
    var minX = from.x, maxX = from.x, minY = from.y, maxY = from.y;
    for (final g in goals) {
      minX = min(minX, g.x);
      maxX = max(maxX, g.x);
      minY = min(minY, g.y);
      maxY = max(maxY, g.y);
    }
    // Room for a way round: as far again as the farthest goal.
    var pad = 30;
    for (final g in goals) {
      pad = max(pad, g.manhattanDistance(from));
    }
    minX -= pad;
    maxX += pad;
    minY -= pad;
    maxY += pad;

    // The tiles joined to [from], found column by column: a seed is extended up
    // and down as far as the tiles are open (walkable or a dam), then the two
    // neighbouring columns are looked along that stretch for the stretches of
    // open tiles there, whose first tile becomes a seed in turn. What the
    // answer needs does not depend on the order the tiles are found in: a
    // goal counts as reachable when it is joined to [from], or when so many
    // tiles are that the search gives up ([landReachTiles]), or when all goals
    // are found.
    // The table holds one number per tile of the box, column after column,
    // with a rim of one tile marked "not walkable", so the search needs no
    // test for the edge of the box. The number of the search in the upper bits
    // of a tile's cell says whether what it holds is current; the lower four
    // bits: 1 not walkable, 2 found, 4 a goal, 8 walkable and not found yet.
    final h = maxY - minY + 3, w = maxX - minX + 3;
    final size = w * h;
    if (_reachCell.length < size) {
      _reachCell = Uint32List(size);
      _reachRuns = 0;
    }
    final cell = _reachCell;
    // The numbers of the searches stay below 2^27 (what the cells hold below
    // 2^31, where bit operations are exact on the web too).
    if (_reachRuns >= 1 << 26) {
      cell.fillRange(0, cell.length, 0);
      _reachRuns = 0;
    }
    final tag = ++_reachRuns << 4;
    for (var y = 0; y < h; y++) {
      cell[y] = tag | 1;
      cell[(w - 1) * h + y] = tag | 1;
    }
    for (var x = 1; x < w - 1; x++) {
      cell[x * h] = tag | 1;
      cell[x * h + h - 1] = tag | 1;
    }
    var wanted = 0;
    for (final g in goals) {
      final i = (g.x - minX + 1) * h + (g.y - minY + 1);
      if ((cell[i] ^ tag) >= 16) {
        cell[i] = tag | 4;
        wanted++;
      }
    }
    _reachSeedsX[0] = from.x;
    _reachSeedsY[0] = from.y;
    _reachSeeds = 1;
    _reachFound = 0;
    // Seeds are taken in the order they were found (the search spreads like a
    // wave, and ends early when all goals are near).
    var head = 0, count = 0;
    final noDams = dams.isEmpty;
    var all = false;
    while (head < _reachSeeds) {
      final x = _reachSeedsX[head], y = _reachSeedsY[head];
      head++;
      // Index of a tile of this column: base + its y.
      final base = (x - minX + 1) * h - minY + 1;
      final at = base + y;
      final d = cell[at] ^ tag;
      final state = d < 16 ? d : 0;
      // Found since it became a seed. The start is a seed whatever it is.
      if (state & 2 != 0) continue;
      cell[at] = tag | (state & 4) | 2;
      _reachFound += (state >> 2) & 1;
      final lo = _extend(cell, tag, base, y, -1, map, dams, noDams, x);
      final hi = _extend(cell, tag, base, y, 1, map, dams, noDams, x);
      count += hi - lo + 1;
      if (_reachFound == wanted || count > landReachTiles) {
        all = true;
        break;
      }
      _seed(cell, tag, base - h, lo, hi, x - 1, map, dams, noDams);
      _seed(cell, tag, base + h, lo, hi, x + 1, map, dams, noDams);
    }
    for (final g in goals) {
      out[_tileKey(g)] = all || cell[(g.x - minX + 1) * h + (g.y - minY + 1)] & 2 != 0;
    }
    return out;
  }

  /// Marks the open tiles of a column from the one next to [y] in the direction
  /// [step] (the column's tiles are [base] plus their y); returns the y of the
  /// last one found, or [y]. Counts the goals found in [_reachFound].
  static int _extend(Uint32List cell, int tag, int base, int y, int step, TileMap map, Set<int> dams, bool noDams, int x) {
    var found = 0;
    var yy = y + step;
    while (_open(cell, base + yy, tag, map, dams, noDams, x, yy)) {
      final c = cell[base + yy];
      found += (c >> 2) & 1;
      cell[base + yy] = (c & ~8) | 2;
      yy += step;
    }
    _reachFound += found;
    return yy - step;
  }

  /// Looks along the tiles from [lo] to [hi] of the column at [nbase] (x: [nx])
  /// for stretches of open tiles, and adds the first tile of each as a seed.
  static void _seed(Uint32List cell, int tag, int nbase, int lo, int hi, int nx, TileMap map, Set<int> dams, bool noDams) {
    var inStretch = false;
    for (var ny = lo; ny <= hi; ny++) {
      if (_open(cell, nbase + ny, tag, map, dams, noDams, nx, ny)) {
        if (!inStretch) {
          inStretch = true;
          var n = _reachSeeds, xs = _reachSeedsX, ys = _reachSeedsY;
          if (n == xs.length) {
            xs = _reachSeedsX = Int32List(n * 2)..setRange(0, n, xs);
            ys = _reachSeedsY = Int32List(n * 2)..setRange(0, n, ys);
          }
          xs[n] = nx;
          ys[n++] = ny;
          _reachSeeds = n;
        }
      } else {
        inStretch = false;
      }
    }
  }

  /// Whether the tile ([x], [y]) at [at] in [cell] is walkable (or a dam) and
  /// not found yet; asks the map once per tile and notes the answer.
  @pragma('vm:prefer-inline')
  static bool _open(Uint32List cell, int at, int tag, TileMap map, Set<int> dams, bool noDams, int x, int y) {
    final d = cell[at] ^ tag;
    final state = d < 16 ? d : 0;
    if (state & 3 != 0) return false;
    if (state & 8 != 0) return true;
    if (map.isWalkableAt(x, y) || !noDams && dams.contains((x + 16384) * 32768 + (y + 16384))) {
      cell[at] = tag | state | 8;
      return true;
    }
    cell[at] = tag | state | 1;
    return false;
  }

  // Work areas of [landReachable]: see there.
  static Uint32List _reachCell = Uint32List(0);
  static Int32List _reachSeedsX = Int32List(1024), _reachSeedsY = Int32List(1024);
  static int _reachRuns = 0, _reachSeeds = 0, _reachFound = 0;

  /// Steps by land (walkable tiles and dams, buildings left out) from every
  /// tile within [radius] of [goal] to it, by tile key; at most
  /// [landReachTiles] tiles.
  ///
  /// The search is a breadth-first flood fill in the order east, west, south,
  /// north, stopping once [landReachTiles] tiles are known (the tile that
  /// crosses the limit is finished, so up to three more can follow). It runs on
  /// arrays over the square around [goal] instead of a hash map, and asks the
  /// map about a tile once; the answer is the same as the map-based search gave,
  /// tile for tile.
  static LandField landDistances(GameState state, Position goal, int radius) {
    Set<int>? dams;
    for (final b in state.buildings) {
      if (b.type == BuildingType.dam) (dams ??= <int>{}).add(tileKey(b.position));
    }
    return landDistancesOn(state.map, dams, goal, radius);
  }

  /// [landDistances] on [map] with [dams] (their tile keys).
  static LandField landDistancesOn(TileMap map, Set<int>? dams, Position goal, int radius) =>
      LandField._search(map, dams, goal, radius);
}

/// An answer of [AiPlan.landReachable] with what it was asked and made from.
final class _ReachMemo {
  _ReachMemo(this.map, this.dams, this.fromX, this.fromY, this.goals, this.out);
  TileMap map;
  final Set<int> dams;
  final int fromX, fromY;
  final List<Position> goals;
  final Map<int, bool> out;
}

/// The land distances of [AiPlan.landDistances]: tile key to steps, read only,
/// kept in an array over the box around the tiles that were found. (A class of
/// its own, not a [Map]: one more kind of map in the program would make every
/// map call in it a little slower to dispatch.)
final class LandField {
  LandField._(this._gx, this._gy, this._minX, this._minY, this._w, this._h, this._dist, this._order, this._n);

  static const int _none = 0xFFFF;

  final int _gx, _gy;

  /// The box around the found tiles, relative to the goal: its corner and size.
  final int _minX, _minY, _w, _h;

  /// Steps per place in the box ([_none]: not in the field). A search finds at
  /// most [AiPlan.landReachTiles] + 3 tiles, so the steps fit in 16 bits.
  final Uint16List _dist;

  /// The tiles (as places in the box) in the order they were found.
  final Int32List _order;
  final int _n;

  // Work areas that every search reuses (a search is never started from inside
  // another one): per tile of the square around the goal, the number of the
  // search in the upper bits and what is known in the lower two (1: not walkable,
  // 2: found), and the steps of the tiles found.
  static Uint32List _cell = Uint32List(0);
  static Uint16List _steps = Uint16List(0);
  static final Int32List _queue = Int32List(AiPlan.landReachTiles + 4);
  // The coordinates (relative to the goal) of the tiles in [_queue], so that
  // they need not be worked out from a tile's place.
  static final Int32List _queueX = Int32List(AiPlan.landReachTiles + 4), _queueY = Int32List(AiPlan.landReachTiles + 4);
  static int _runs = 0;

  static LandField _search(TileMap map, Set<int>? dams, Position goal, int radius) {
    // A negative radius admits no neighbour either: the goal alone.
    final r = radius < 0 ? 0 : radius;
    final w = 2 * r + 1;
    if (_cell.length < w * w) {
      _cell = Uint32List(w * w);
      _steps = Uint16List(w * w);
      _runs = 0;
    }
    final run = ++_runs;
    final tag = run << 2;
    final cell = _cell, steps = _steps, queue = _queue, rx = _queueX, ry = _queueY;
    final gx = goal.x, gy = goal.y;
    const cap = AiPlan.landReachTiles;
    final start = r * w + r;
    cell[start] = tag | 2;
    steps[start] = 0;
    queue[0] = start;
    rx[0] = 0;
    ry[0] = 0;
    var n = 1, head = 0;
    var minX = 0, maxX = 0, minY = 0, maxY = 0;
    final hasDams = dams != null && dams.isNotEmpty;
    while (head < n && n < cap) {
      final pi = queue[head], px = rx[head], py = ry[head]; // relative to the goal
      head++;
      final d = steps[pi] + 1;
      // The four neighbours in the order east, west, south, north, written out
      // (see [AiPlan.landReachable]); one outside the diamond, found, or known
      // not to be walkable is passed by.
      var ax = 0, ay = 0;
      ax = px + 1;
      ay = py;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi + 1;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
      ax = px - 1;
      ay = py;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi - 1;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
      ax = px;
      ay = py + 1;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi + w;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
      ax = px;
      ay = py - 1;
      if (ax.abs() + ay.abs() <= r) {
        final qi = pi - w;
        if ((cell[qi] >> 2) != run) {
          final qx = gx + ax, qy = gy + ay;
          if (map.isWalkableAt(qx, qy) || hasDams && dams.contains((qx + 16384) * 32768 + (qy + 16384))) {
            cell[qi] = tag | 2;
            steps[qi] = d;
            queue[n] = qi;
            rx[n] = ax;
            ry[n++] = ay;
            if (ax < minX) {
              minX = ax;
            } else if (ax > maxX) {
              maxX = ax;
            }
            if (ay < minY) {
              minY = ay;
            } else if (ay > maxY) {
              maxY = ay;
            }
          } else {
            cell[qi] = tag | 1;
          }
        }
      }
    }
    final bw = maxX - minX + 1, bh = maxY - minY + 1;
    final dist = Uint16List(bw * bh)..fillRange(0, bw * bh, _none);
    final order = Int32List(n);
    for (var i = 0; i < n; i++) {
      final place = (ry[i] - minY) * bw + (rx[i] - minX);
      dist[place] = steps[queue[i]];
      order[i] = place;
    }
    return LandField._(gx, gy, minX, minY, bw, bh, dist, order, n);
  }

  int _keyOf(int place) => (_gx + _minX + place % _w + 16384) * 32768 + (_gy + _minY + place ~/ _w + 16384);

  /// The steps from the tile with this key to the goal, null if it is not in the field.
  int? operator [](int key) {
    if (key < 0) return null;
    final kx = key ~/ 32768;
    final bx = kx - 16384 - _gx - _minX, by = key - kx * 32768 - 16384 - _gy - _minY;
    if (bx < 0 || by < 0 || bx >= _w || by >= _h) return null;
    final v = _dist[by * _w + bx];
    return v == _none ? null : v;
  }

  bool containsKey(int key) => this[key] != null;

  /// How many tiles are in the field.
  int get length => _n;

  /// The keys of the tiles, in the order they were found.
  Iterable<int> get keys => [for (var i = 0; i < _n; i++) _keyOf(_order[i])];
}
