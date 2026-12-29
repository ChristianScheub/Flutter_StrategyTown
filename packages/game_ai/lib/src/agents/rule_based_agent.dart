import '../modules/economy/capital_module.dart';
import '../session/combat_session.dart';
import 'package:game_core/ai_support.dart';
import '../session/ai_timing.dart';
import '../session/player_agent.dart';
import '../memory/ai_memory.dart';
import '../planning/ai_plan.dart';
import '../dials/ai_profile.dart';
import '../modules/sea_air/air_module.dart';
import '../perception/ai_view.dart';
import '../dials/strategy_knobs.dart';
import '../modules/economy/upgrade_module.dart';
import '../modules/economy/unit_upgrade_module.dart';
import '../modules/sea_air/fleet_module.dart';
import '../modules/defence/defence_module.dart';
import '../modules/diplomacy/diplomacy_module.dart';
import '../modules/safety/passage_exit.dart';
import '../planning/doctrine_chooser.dart';
import '../modules/arsenal/covert_module.dart';
import '../modules/arsenal/cyber_module.dart';
import '../modules/arsenal/strike_module.dart';
import '../modules/safety/event_response.dart';
import '../modules/defence/fortify_module.dart';
import '../modules/economy/economy_module.dart';
import '../modules/expansion/explore_module.dart';
import '../modules/expansion/expansion_module.dart';
import '../modules/army/military_module.dart';
import '../modules/economy/research_module.dart';
import '../modules/safety/hazard_module.dart';
import '../modules/expansion/hunt_module.dart';
import '../modules/expansion/ruin_module.dart';
import '../modules/army/siege_module.dart';
import '../modules/economy/trade_module.dart';
import '../modules/economy/training_module.dart';

/// The built-in AI. It plays by the same rules and commands as a human.
///
/// Each turn it picks a phase from the game state (found the first city, grow
/// the economy, expand to new land, arm up, defend, attack), then runs its
/// modules in a fixed order: training first (new units can act right away),
/// then settlers, workers and the military.
class RuleBasedAgent implements PlayerAgent {
  /// Optional benchmark observer. Called once per player turn when the
  /// reserve alone blocks an otherwise affordable training request.
  static void Function(int turn, String player)? onTrainingReserved;

  final AiMemory _memory = AiMemory();

  /// What the AI remembers (read by a network that looks at the game).
  AiMemory get memory => _memory;
  final AiProfile profile;

  /// The dials of the moment; a doctrine or a neural network sets them.
  StrategyKnobs knobs = StrategyKnobs.neutral;

  /// Dials a neural network adds on top of the doctrine's (only for a player
  /// that plays doctrines): all zero means plain doctrine play.
  StrategyKnobs? dialOffset;

  RuleBasedAgent({this.profile = AiProfile.balanced});

  /// A fixed style keeps the doctrine it chose by this round (the start rule
  /// of [DoctrineChooser] picks by the surroundings until then).
  static const fixedStyleFrom = 30;

  /// The plan of the most recent turn (for logging and debugging).
  AiPlan? lastPlan;

  /// The phase chosen in the most recent turn (for logging and debugging).
  AiPhase lastPhase = AiPhase.found;

  @override
  void playTurn(PlayerSession session) {
    // Old lists of the turns before are not held on to.
    AiView.forgetLists();
    // Routes are remembered for this turn only.
    PathFinder.clearMemo();
    PathFinder.memoize = true;
    try {
      _playTurn(session);
    } finally {
      session.allowsPurchase = null;
      PathFinder.memoize = false;
      PathFinder.clearMemo();
    }
  }

  void _playTurn(PlayerSession session) {
    final combat = session is CombatSession ? session : null;
    _memory.forgetMissing(session.state.units);
    AiView.visionBonus[session.playerId] = combat == null ? profile.handicap.visionBonus : 0;
    // The dials of the moment, and the profile they bend.
    if (profile.doctrines) {
      // A doctrine: the one picked for this player, or one for the situation,
      // looked at again every few rounds. A fixed style keeps the one it has
      // once the start is over; an adaptive one changes it when the game turns.
      final picked = profile.fixedDoctrine;
      final turn = session.state.turn;
      final settled = profile.style == StyleMode.fixed && _memory.doctrine != null && turn >= fixedStyleFrom;
      if (picked != null) {
        _memory.doctrine = Doctrine.values.firstWhere((d) => d.name == picked, orElse: () => Doctrine.balanced);
      } else if (!settled && turn - _memory.doctrineTurn >= DoctrineChooser.every) {
        _memory.doctrineTurn = turn;
        _memory.doctrine = DoctrineChooser.choose(AiView(session.state, session.playerId), _memory, _memory.doctrine, improved: true);
      }
      final base = (_memory.doctrine ?? Doctrine.balanced).knobs;
      final offset = dialOffset;
      if (offset == null) {
        knobs = base;
      } else {
        final a = base.toList(), b = offset.toList();
        knobs = StrategyKnobs.fromList([for (var i = 0; i < a.length; i++) a[i] + b[i]]);
      }
    }
    _memory.knobs = knobs;
    // Events: an enemy whose army an event has just hurt is attacked sooner.
    final eventBoost = EventResponse.on(session.state, session.playerId, 'evWar')
        ? EventResponse.aggression(session.state, session.playerId, AiView(session.state, session.playerId).opponents)
        : 0.0;
    final effective = profile.copyWith(
      aggressiveness: (profile.aggressiveness + 0.4 * knobs.aggression + eventBoost).clamp(0.05, 1.0),
      caution: (profile.caution + 0.4 * knobs.caution).clamp(0.05, 1.0),
    );

    // A coming drought (events): trade for food if a market stands, else sit it out.
    if (combat == null && session.real.eventFrequency.isOn) {
      final due = EventRules.pendingDecision(session.real, session.playerId);
      if (due != null) {
        final market = session.real.buildings.any((b) => b.ownerID == session.playerId && b.type == BuildingType.market);
        session.issue(ChooseEventOption(session.playerId, due.keyFor(session.playerId), market ? 'buyFood' : 'sitOut'));
      }
    }

    final view = AiView(session.state, session.playerId);
    _memory.trackFighters(view.army.map((u) => u.id).toSet(), view.turn);
    _memory.air.note(view);

    // Who is a friend and who an enemy is settled before the rest is planned.
    if (combat == null) AiTiming.timed('diplomacy', () => DiplomacyModule(session, _memory, effective).run());
    // A right of passage that ends soon: the units leave the land of the partner (again at the end of the turn).
    PassageExit.leave(session);
    // A captured capital: name another one as soon as it can be paid for.
    if (combat == null) CapitalModule(session).run();
    final decided = AiTiming.timed('plan', () => AiPlan.decide(AiView(session.state, session.playerId), _memory, effective));
    // "AI defends" of the Combat AI: the same reading of the game, but no campaign.
    final plan = combat != null && combat.defendOnly
        ? decided.defendingOnly(threatened: AiView(session.state, session.playerId).homeThreats(7).isNotEmpty)
        : decided;
    // All training, construction and building upgrades pass through the session,
    // including the modules which normally decide using only a food floor.
    final capitalReserve =
        combat == null ? CapitalRules.reserve(session.state, session.playerId) : const <ResourceType, int>{};
    if (combat == null &&
        (capitalReserve.isNotEmpty || AiPlan.agiReserve(AiView(session.state, session.playerId), effective).isNotEmpty)) {
      var reported = false;
      session.allowsPurchase = (command, against) {
        final state = session.state;
        final me = session.playerId;
        Map<ResourceType, int> cost;
        if (command is TrainUnit) {
          final at = RuleLookup.placeOfBuilding(state.buildings, command.buildingId);
          final b = at < 0 ? null : state.buildings[at];
          if (b is! UnitTrainer) return true;
          cost = ResearchRules.trainingCost(state, me, b as UnitTrainer, command.unitType);
        } else if (command is UpgradeBuilding) {
          final at = RuleLookup.placeOfBuilding(state.buildings, command.buildingId);
          final b = at < 0 ? null : state.buildings[at];
          if (b == null) return true;
          cost = ResearchRules.upgradeCost(state, me, b);
        } else if (command is BuildWithUnit) {
          cost = ResearchRules.buildCost(state, me, command.buildingType);
        } else if (command is BuildAt) {
          cost = ResearchRules.buildCost(state, me, command.buildingType);
        } else if (command is BuildOnWater) {
          cost = ResearchRules.buildCost(state, me, command.buildingType);
        } else {
          return true;
        }
        final view = AiView(state, me);
        // The price of a new capital is held back while it can be saved up in time.
        final keepsCapital = capitalReserve.entries
            .every((e) => (cost[e.key] ?? 0) == 0 || view.amount(e.key) - (cost[e.key] ?? 0) >= e.value);
        final allowed = keepsCapital && plan.canSpend(view, cost, against: against);
        if (!allowed && command is TrainUnit && !reported && onTrainingReserved != null &&
            !plan.savingForBarracks && view.canAfford(cost)) {
          reported = true;
          onTrainingReserved!(state.turn, me);
        }
        return allowed;
      };
    }
    lastPlan = plan;
    lastPhase = plan.phase;

    _memory.homeBusy.clear();
    _memory.drafted.clear();
    if (combat != null) _memory.drafted.addAll(combat.reserved);
    // Research and its buildings come before training: soldiers would eat the
    // iron the library, universities and airfields need.
    final air = AirModule(session, plan, _memory);
    final fleet = FleetModule(session, plan, _memory);
    // Idle stock is turned into what is short (at the market research brings).
    if (combat == null && profile.researches && AiExperiment.on('trade')) {
      AiTiming.timed('trade', () => TradeModule(session,
        reserve: {
          if (plan.phase != AiPhase.defend) ...AiPlan.agiReserve(AiView(session.state, session.playerId), effective),
          // What is saved for a new capital is not sold either.
          ...capitalReserve,
        }).run());
    }
    // Every level: the hunt for a rival that only the water leads to (before
    // the research side, which would take its architect). What needs research
    // (harbours, dams) only a level that researches gets.
    // An overseas hunt can reserve a fleet while waiting for a port or
    // bridge. Selective combat cannot build either, so use normal sea lift.
    if (combat == null && AiExperiment.on(HuntModule.name)) {
      AiTiming.timed('hunt', () => HuntModule(session, plan, _memory).run());
    }
    if (combat == null) AiTiming.timed('research', () => ResearchModule(session, _memory, plan).run());
    // The hack of the levels that have it (stage 4): after the research, which comes first for the stores.
    if (combat == null) AiTiming.timed('cyber', () => CyberModule(session, plan, _memory).run());
    AiTiming.timed('strike', () => StrikeModule(session, plan).run(combatOnly: combat != null));
    // The covert moves of the level that has them (stage 2), and what it remembers of stealth units seen (every level from `basic` reads it).
    AiTiming.timed('covert', () => CovertModule(session, plan, _memory).run(combatOnly: combat != null));
    if (combat == null && plan.strategicArmy) AiTiming.timed('defence', () => DefenceModule(session, _memory, plan).run());
    // A player whose doctrine is turtle (fixed or adaptive) walls itself in.
    if (combat == null && profile.doctrines && _memory.doctrine == Doctrine.turtle) {
      AiTiming.timed('fortify', () => FortifyModule(session, _memory, plan).run());
    }
    if (combat == null) AiTiming.timed('air.train', air.train);
    AiTiming.timed('fleet', () => fleet.run(combatOnly: combat != null));
    if (combat == null) AiTiming.timed('training', () => TrainingModule(session, plan, _memory).run());
    if (combat == null) AiTiming.timed('expansion', () => ExpansionModule(session, _memory).run());
    if (combat == null) AiTiming.timed('economy', () => EconomyModule(session, _memory, plan).run());
    final siege = plan.gathers && !plan.defendOnly && AiExperiment.on('siegeTower') ? SiegeModule(session, _memory, plan) : null;
    siege?.claim();
    // With fog of war and no enemy city known: someone goes to look (before
    // the army, which then leaves the scout alone).
    if (combat == null) AiTiming.timed('explore', () => ExploreModule(session, _memory).run());
    // Random events: units out of the rings of meteorites and the reach of a flood.
    if (session.real.eventFrequency.isOn) AiTiming.timed('hazard', () => HazardModule(session).run());
    // Random events: the wounded go home in a plague, a fighter to a ruin seen, dams.
    if (session.real.eventFrequency.isOn) AiTiming.timed('events', () => EventResponseModule(session, _memory).run());
    // Random events (on trial): one light fighter goes for the ruin.
    if (combat == null && session.real.eventFrequency.isOn && AiExperiment.trial(session.playerId, 'ruins')) {
      AiTiming.timed('ruin', () => RuinModule(session, _memory).run());
    }
    AiTiming.timed('military', () => MilitaryModule(session, _memory, plan).run());
    if (siege != null) AiTiming.timed('siege', siege.run);
    AiTiming.timed('air.fly', air.fly);
    PassageExit.leave(session);
    if (combat != null) return;
    // A strategic player upgrades by payback, far beyond level 3; the others
    // upgrade with their surplus up to level 3.
    AiTiming.timed('upgrade', () => plan.strategicArmy ? UpgradeModule(session, plan).run() : _upgradeWithSurplus(session, plan));
    if (plan.profile.arsenal.upgradesUnits) {
      UnitUpgradeModule(session, plan, reserveIron: _memory.reserveIron).run();
    }
  }

  /// What an upgrade must leave behind, so upgrading never starves other plans.
  static const _keep = {
    ResourceType.wood: 150,
    ResourceType.stone: 100,
    ResourceType.iron: 50,
    ResourceType.food: 50,
  };

  /// Upgrades production buildings, judged by what each upgrade really costs.
  /// A mine upgrade costs only wood, so when stone or iron is scarce the mines
  /// come first and are the only thing upgraded: it turns spare wood into more
  /// of the missing mineral and does not touch the scarce resource itself.
  void _upgradeWithSurplus(PlayerSession session, AiPlan plan) {
    final v = AiView(session.state, session.playerId);
    final mineralScarce = v.amount(ResourceType.stone) < 150 ||
        v.amount(ResourceType.iron) < 100;
    final types = mineralScarce
        ? const [BuildingType.mine]
        : const [BuildingType.mine, BuildingType.farm, BuildingType.lumberCamp];
    final candidates = v.myBuildings
        .where((b) => types.contains(b.type) && b.level < 3)
        .toList()
      ..sortSame((a, b) => a.level != b.level
          ? a.level.compareTo(b.level)
          : types.indexOf(a.type).compareTo(types.indexOf(b.type)));
    var upgraded = 0;
    for (final b in candidates) {
      if (upgraded >= 2) break;
      final cost = b.getUpgradeCost();
      final leavesEnough = cost.entries.every(
          (e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0));
      if (leavesEnough && plan.canSpend(v, cost) && session.upgrade(b.id)) upgraded++;
    }
  }
}
