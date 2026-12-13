import 'dart:math';

import '../../commands/game_command.dart';
import '../../models/game/game_state.dart';
import '../../rules/event_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../../models/buildings/building.dart';
import '../../models/resource/resource.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import '../player_agent.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'air_module.dart';
import 'ai_view.dart';
import 'strategy_knobs.dart';
import 'upgrade_module.dart';
import 'fleet_module.dart';
import 'defence_module.dart';
import 'diplomacy_module.dart';
import 'doctrine.dart';
import 'fortify_module.dart';
import 'economy_module.dart';
import 'explore_module.dart';
import 'expansion_module.dart';
import 'military_module.dart';
import 'research_module.dart';
import 'hazard_module.dart';
import 'ruin_module.dart';
import 'siege_module.dart';
import 'trade_module.dart';
import 'training_module.dart';

/// The built-in AI. It plays by the same rules and commands as a human.
///
/// Each turn it picks a phase from the game state (found the first city, grow
/// the economy, expand to new land, arm up, defend, attack), then runs its
/// modules in a fixed order: training first (new units can act right away),
/// then settlers, workers and the military.
class RuleBasedAgent implements PlayerAgent {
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

  /// Time spent in each part of the turn, in microseconds, summed over all
  /// agents (a tool switches [measure] on to see where the time goes).
  static bool measure = false;
  static final Map<String, int> timings = {};

  static T timed<T>(String name, T Function() body) {
    if (!measure) return body();
    final watch = Stopwatch()..start();
    final result = body();
    timings[name] = (timings[name] ?? 0) + watch.elapsedMicroseconds;
    return result;
  }

  /// The plan of the most recent turn (for logging and debugging).
  AiPlan? lastPlan;

  /// The phase chosen in the most recent turn (for logging and debugging).
  AiPhase lastPhase = AiPhase.found;

  @override
  void playTurn(AgentSession session) {
    // Routes are remembered for this turn only.
    PathFinder.clearMemo();
    PathFinder.memoize = true;
    try {
      _playTurn(session);
    } finally {
      PathFinder.memoize = false;
      PathFinder.clearMemo();
    }
  }

  void _playTurn(AgentSession session) {
    _memory.forgetMissing(session.state.units.map((u) => u.id).toSet());
    AiView.visionBonus[session.playerId] = profile.handicap.visionBonus;
    // The dials of the moment, and the profile they bend.
    if (profile.doctrines) {
      // A doctrine for the situation, looked at again every few rounds (or the one
      // a test opponent keeps all game).
      final fixed = profile.fixedDoctrine;
      if (fixed != null) {
        _memory.doctrine = Doctrine.values.firstWhere((d) => d.name == fixed, orElse: () => Doctrine.balanced);
      } else if (session.state.turn - _memory.doctrineTurn >= DoctrineChooser.every) {
        _memory.doctrineTurn = session.state.turn;
        _memory.doctrine = DoctrineChooser.choose(AiView(session.state, session.playerId), _memory, _memory.doctrine, improved: profile.advanced);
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
    final effective = profile.copyWith(
      aggressiveness: (profile.aggressiveness + 0.4 * knobs.aggression).clamp(0.05, 1.0),
      caution: (profile.caution + 0.4 * knobs.caution).clamp(0.05, 1.0),
    );

    // A coming drought (events): trade for food if a market stands, else sit it out.
    if (session.real.eventFrequency.isOn) {
      final due = EventRules.pendingDecision(session.real, session.playerId);
      if (due != null) {
        final market = session.real.buildings.any((b) => b.ownerID == session.playerId && b.type == BuildingType.market);
        // On trial: the market trade costs up to half the largest store of
        // wood, stone or iron; it is only worth it when the food would run out.
        final buy = market &&
            (!AiExperiment.trial(session.playerId, 'drought') || _droughtStarves(session.real, session.playerId));
        session.issue(ChooseEventOption(session.playerId, due.keyFor(session.playerId), buy ? 'buyFood' : 'sitOut'));
      }
    }

    final view = AiView(session.state, session.playerId);
    _memory.trackFighters(view.army.map((u) => u.id).toSet(), view.turn);

    // Who is a friend and who an enemy is settled before the rest is planned.
    timed('diplomacy', () => DiplomacyModule(session, _memory, effective).run());
    final plan = timed('plan', () => AiPlan.decide(AiView(session.state, session.playerId), _memory, effective));
    lastPlan = plan;
    lastPhase = plan.phase;

    _memory.homeBusy.clear();
    _memory.drafted.clear();
    // Research and its buildings come before training: soldiers would eat the
    // iron the library, universities and airfields need.
    final air = AirModule(session, plan, _memory);
    final fleet = FleetModule(session, plan, _memory);
    // The improved logic first turns idle stock into what is short.
    if (profile.advanced && AiExperiment.on('trade')) timed('trade', () => TradeModule(session).run());
    timed('research', () => ResearchModule(session, _memory, plan).run());
    if (profile.doctrines) timed('defence', () => DefenceModule(session, _memory, plan).run());
    if (profile.fixedDoctrine == 'turtle') timed('fortify', () => FortifyModule(session, _memory, plan).run());
    timed('air.train', air.train);
    timed('fleet', fleet.run);
    timed('training', () => TrainingModule(session, plan, _memory).run());
    timed('expansion', () => ExpansionModule(session, _memory).run());
    timed('economy', () => EconomyModule(session, _memory, plan).run());
    final siege = profile.advanced && AiExperiment.on('siegeTower') ? SiegeModule(session, _memory, plan) : null;
    siege?.claim();
    // With fog of war and no enemy city known: someone goes to look (before
    // the army, which then leaves the scout alone).
    timed('explore', () => ExploreModule(session, _memory).run());
    // Random events: units out of the rings of meteorites and the reach of a flood.
    if (session.real.eventFrequency.isOn) timed('hazard', () => HazardModule(session).run());
    // Random events (on trial): one light fighter goes for the ruin.
    if (session.real.eventFrequency.isOn && AiExperiment.trial(session.playerId, 'ruins')) {
      timed('ruin', () => RuinModule(session, _memory).run());
    }
    timed('military', () => MilitaryModule(session, _memory, plan).run());
    if (siege != null) timed('siege', siege.run);
    timed('air.fly', air.fly);
    // Medium upgrades by payback, far beyond level 3; the others stay at level 3.
    timed('upgrade', () => profile.doctrines ? UpgradeModule(session, plan).run() : _upgradeWithSurplus(session, plan));
  }

  /// Whether the food left after a full drought spoiled its share would not
  /// carry the upkeep through the drought (with the yield cut and a margin).
  static bool _droughtStarves(GameState state, String player) {
    final stock = state.getPlayerResources(player).getAmount(ResourceType.food) - EventRules.spoilEstimate(state, player);
    final income = UpkeepRules.foodIncome(state, player) * EventRules.droughtValue ~/ 100;
    final deficit = UpkeepRules.upkeepOf(state, player) - income;
    return stock < 2 * EventRules.droughtRounds * max(deficit, 0) + 200;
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
  void _upgradeWithSurplus(AgentSession session, AiPlan plan) {
    final v = AiView(session.state, session.playerId);
    final mineralScarce = v.amount(ResourceType.stone) < 150 ||
        v.amount(ResourceType.iron) < 100;
    final types = mineralScarce
        ? const [BuildingType.mine]
        : const [BuildingType.mine, BuildingType.farm, BuildingType.lumberCamp];
    final candidates = v.myBuildings
        .where((b) => types.contains(b.type) && b.level < 3)
        .toList()
      ..sort((a, b) => a.level != b.level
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
