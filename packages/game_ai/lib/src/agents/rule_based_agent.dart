import '../modules/economy/capital_module.dart';
import '../session/combat_session.dart';
import '../session/turn_context.dart';
import '../session/ai_directive.dart';
import '../session/turn_step.dart';
import 'package:game_core/ai_support.dart';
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
    final directive = session is CombatSession
        ? AiDirective.combat(reserved: session.reserved, defendOnly: session.defendOnly)
        : AiDirective.free;
    _memory.forgetMissing(session.state.units);
    AiView.visionBonus[session.playerId] = directive.headStart ? profile.handicap.visionBonus : 0;
    // Everything the modules of this turn work with.
    final t = TurnContext(session, _memory, _bend(session), directive: directive);
    for (final step in _steps(t)) {
      step.take(directive);
    }
  }

  /// The dials of the moment, and the profile they bend.
  AiProfile _bend(PlayerSession session) {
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
    return profile.copyWith(
      aggressiveness: (profile.aggressiveness + 0.4 * knobs.aggression + eventBoost).clamp(0.05, 1.0),
      caution: (profile.caution + 0.4 * knobs.caution).clamp(0.05, 1.0),
    );
  }

  /// One turn from its first step to its last. There is no second list for the combat autopilot: each step says what it
  /// needs of the directive.
  List<Step> _steps(TurnContext t) {
    final session = t.session, directive = t.directive, effective = t.profile;
    // Modules that act at two places of the turn are made once, when the plan stands.
    late final air = AirModule(t);
    late final fleet = FleetModule(t);
    SiegeModule? siege;
    bool events() => session.real.eventFrequency.isOn;
    return [
      // A coming drought (events): trade for food if a market stands, else sit it out.
      Step('eventChoice', needs: Needs.economy, when: events, timed: false, () {
        final due = EventRules.pendingDecision(session.real, session.playerId);
        if (due == null) return;
        final market = session.real.buildings.any((b) => b.ownerID == session.playerId && b.type == BuildingType.market);
        session.issue(ChooseEventOption(session.playerId, due.keyFor(session.playerId), market ? 'buyFood' : 'sitOut'));
      }),
      Step('look', timed: false, () {
        final view = t.view;
        _memory.trackFighters(view.army.map((u) => u.id).toSet(), view.turn);
        _memory.air.note(view);
      }),
      // Who is a friend and who an enemy is settled before the rest is planned.
      Step('diplomacy', needs: Needs.diplomacy, () => DiplomacyModule(t).run()),
      // A right of passage that ends soon: the units leave the land of the partner (again at the end of the turn).
      Step('passage', timed: false, () => PassageExit.leave(session)),
      // A captured capital: name another one as soon as it can be paid for.
      Step('capital', needs: Needs.economy, timed: false, () => CapitalModule(t).run()),
      Step('plan', () {
        final decided = AiPlan.decide(t.view, _memory, effective);
        // "AI defends" of the Combat AI: the same reading of the game, but no campaign.
        t.plan = directive.defendOnly
            ? decided.defendingOnly(threatened: t.view.homeThreats(7).isNotEmpty)
            : decided;
      }),
      Step('guard', needs: Needs.economy, timed: false, () => _guardPurchases(t)),
      Step('start', timed: false, () {
        lastPlan = t.plan;
        lastPhase = t.plan!.phase;
        _memory.homeBusy.clear();
        _memory.drafted.clear();
        _memory.drafted.addAll(directive.reserved);
      }),
      // Research and its buildings come before training: soldiers would eat the iron the library, universities and
      // airfields need. Idle stock is turned into what is short (at the market research brings).
      Step('trade', needs: Needs.economy, when: () => effective.researches && AiExperiment.on('trade'), () {
        TradeModule(t, reserve: {
          if (t.plan!.phase != AiPhase.defend) ...AiPlan.agiReserve(t.view, effective),
          // What is saved for a new capital is not sold either.
          ...CapitalRules.reserve(session.state, session.playerId),
        }).run();
      }),
      // Every level: the hunt for a rival that only the water leads to (before the research side, which would take its
      // architect). What needs research (harbours, dams) only a level that researches gets. An overseas hunt can reserve
      // a fleet while waiting for a port or bridge. Selective combat cannot build either, so use normal sea lift.
      Step('hunt', needs: Needs.expansion, when: () => AiExperiment.on(HuntModule.name), () => HuntModule(t).run()),
      Step('research', needs: Needs.economy, () => ResearchModule(t).run()),
      // The hack of the levels that have it (stage 4): after the research, which comes first for the stores.
      Step('cyber', needs: Needs.economy, () => CyberModule(t).run()),
      Step('strike', () => StrikeModule(t).run(combatOnly: directive.fightingOnly)),
      // The covert moves of the level that has them (stage 2), and what it remembers of stealth units seen (every level
      // from `basic` reads it).
      Step('covert', () => CovertModule(t).run(combatOnly: directive.fightingOnly)),
      Step('defence', needs: Needs.economy, when: () => t.plan!.strategicArmy, () => DefenceModule(t).run()),
      // A player whose doctrine is turtle (fixed or adaptive) walls itself in.
      Step('fortify', needs: Needs.economy, when: () => effective.doctrines && _memory.doctrine == Doctrine.turtle,
          () => FortifyModule(t).run()),
      Step('air.train', needs: Needs.economy, () => air.train()),
      Step('fleet', () => fleet.run(combatOnly: directive.fightingOnly)),
      Step('training', needs: Needs.economy, () => TrainingModule(t).run()),
      Step('expansion', needs: Needs.expansion, () => ExpansionModule(t).run()),
      Step('economy', needs: Needs.economy, () => EconomyModule(t).run()),
      Step('siege.claim', timed: false, () {
        final plan = t.plan!;
        siege = plan.gathers && !plan.defendOnly && AiExperiment.on('siegeTower') ? SiegeModule(t) : null;
        siege?.claim();
      }),
      // With fog of war and no enemy city known: someone goes to look (before the army, which then leaves the scout
      // alone).
      Step('explore', needs: Needs.expansion, () => ExploreModule(t).run()),
      // Random events: units out of the rings of meteorites and the reach of a flood.
      Step('hazard', when: events, () => HazardModule(t).run()),
      // Random events: the wounded go home in a plague, a fighter to a ruin seen, dams.
      Step('events', when: events, () => EventResponseModule(t).run()),
      // Random events (on trial): one light fighter goes for the ruin.
      Step('ruin', needs: Needs.expansion, when: () => events() && AiExperiment.trial(session.playerId, 'ruins'),
          () => RuinModule(t).run()),
      Step('military', () => MilitaryModule(t).run()),
      Step('siege', when: () => siege != null, () => siege!.run()),
      Step('air.fly', () => air.fly()),
      Step('passage.end', timed: false, () => PassageExit.leave(session)),
      // A strategic player upgrades by payback, far beyond level 3; the others upgrade with their surplus up to level 3.
      Step('upgrade', needs: Needs.economy,
          () => t.plan!.strategicArmy ? UpgradeModule(t).run() : _upgradeWithSurplus(session, t.plan!)),
      Step('unitUpgrade', needs: Needs.economy, when: () => t.plan!.profile.arsenal.upgradesUnits, timed: false,
          () => UnitUpgradeModule(t, reserveIron: _memory.reserveIron).run()),
    ];
  }

  /// All training, construction and building upgrades pass through the session, including the modules which normally
  /// decide using only a food floor.
  void _guardPurchases(TurnContext t) {
    final session = t.session, plan = t.plan!, effective = t.profile;
    final capitalReserve = CapitalRules.reserve(session.state, session.playerId);
    if (capitalReserve.isEmpty && AiPlan.agiReserve(t.view, effective).isEmpty) return;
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
      final view = t.view;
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
