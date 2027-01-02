import 'package:game_core/ai_support.dart';

import '../analysis/event_outlook.dart';
import '../dials/ai_profile.dart';
import '../dials/strategy_knobs.dart';
import '../memory/ai_memory.dart';
import '../modules/army/military_module.dart';
import '../modules/army/siege_module.dart';
import '../modules/arsenal/covert_module.dart';
import '../modules/arsenal/cyber_module.dart';
import '../modules/arsenal/strike_module.dart';
import '../modules/defence/defence_module.dart';
import '../modules/defence/fortify_module.dart';
import '../modules/diplomacy/diplomacy_module.dart';
import '../modules/economy/capital_module.dart';
import '../modules/economy/economy_module.dart';
import '../modules/economy/research_module.dart';
import '../modules/economy/surplus_upgrade_module.dart';
import '../modules/economy/trade_module.dart';
import '../modules/economy/training_module.dart';
import '../modules/economy/unit_upgrade_module.dart';
import '../modules/economy/upgrade_module.dart';
import '../modules/expansion/expansion_module.dart';
import '../modules/expansion/explore_module.dart';
import '../modules/expansion/hunt_module.dart';
import '../modules/expansion/ruin_module.dart';
import '../modules/safety/event_response.dart';
import '../modules/safety/hazard_module.dart';
import '../modules/safety/passage_exit.dart';
import '../modules/sea_air/air_module.dart';
import '../modules/sea_air/fleet_module.dart';
import '../perception/ai_view.dart';
import '../planning/ai_plan.dart';
import '../planning/purchase_guard.dart';
import '../planning/turn_dials.dart';
import '../session/ai_directive.dart';
import '../session/player_agent.dart';
import '../session/turn_context.dart';
import '../session/turn_step.dart';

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

  /// The plan of the most recent turn (for logging and debugging).
  AiPlan? lastPlan;

  /// The phase chosen in the most recent turn (for logging and debugging).
  AiPhase lastPhase = AiPhase.found;

  @override
  void playTurn(PlayerSession session, AiDirective directive) {
    // Old lists of the turns before are not held on to.
    AiView.forgetLists();
    // Routes are remembered for this turn only.
    PathFinder.clearMemo();
    PathFinder.memoize = true;
    try {
      _playTurn(session, directive);
    } finally {
      session.allowsPurchase = null;
      PathFinder.memoize = false;
      PathFinder.clearMemo();
    }
  }

  void _playTurn(PlayerSession session, AiDirective directive) {
    _memory.forgetMissing(session.state.units);
    AiView.visionBonus[session.playerId] = session.levelSight ? profile.handicap.visionBonus : 0;
    // Everything the modules of this turn work with.
    final t = TurnContext(session, _memory, _bend(session), directive: directive);
    for (final step in _steps(t)) {
      step.take(directive);
    }
  }

  /// The dials of the moment, and the profile they bend.
  AiProfile _bend(PlayerSession session) {
    // Events: an enemy whose army an event has just hurt is attacked sooner.
    final eventBoost = EventOutlook.on(session.state, session.playerId, 'evWar')
        ? EventOutlook.aggression(session.state, session.playerId, AiView(session.state, session.playerId).opponents)
        : 0.0;
    final dials = chooseDials(session.state, session.playerId, profile, _memory,
        current: knobs, offset: dialOffset, eventBoost: eventBoost);
    knobs = dials.knobs;
    return dials.effective;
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
        final decided = AiPlan.decide(t.view, _memory, effective,
            fieldArmy: directive.fieldArmy,
            // A side that builds but founds no city. (Without an economy nothing is trained, and the plan stays as it was.)
            mayExpand: directive.expansion || !directive.economy);
        // "AI defends" of the Combat AI: the same reading of the game, but no campaign.
        t.plan = directive.defendOnly
            ? decided.defendingOnly(threatened: t.view.homeThreats(7).isNotEmpty)
            : decided;
      }),
      Step('guard', needs: Needs.economy, timed: false, () => PurchaseGuard.protect(session, t.plan, effective, () => t.view)),
      Step('start', timed: false, () {
        lastPlan = t.plan;
        lastPhase = t.plan.phase;
      }),
      // Research and its buildings come before training: soldiers would eat the iron the library, universities and
      // airfields need. Idle stock is turned into what is short (at the market research brings).
      Step('trade', needs: Needs.economy, when: () => effective.researches && AiExperiment.on('trade'), () {
        TradeModule(t, reserve: {
          if (t.plan.phase != AiPhase.defend) ...AiPlan.agiReserve(t.view, effective),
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
      Step('strike', () => StrikeModule(t).run(combatOnly: !directive.economy)),
      // The covert moves of the level that has them (stage 2), and what it remembers of stealth units seen (every level
      // from `basic` reads it).
      Step('covert', () => CovertModule(t).run(combatOnly: !directive.economy)),
      Step('defence', needs: Needs.economy, when: () => t.plan.strategicArmy, () => DefenceModule(t).run()),
      // A player whose doctrine is turtle (fixed or adaptive) walls itself in.
      Step('fortify', needs: Needs.economy, when: () => effective.doctrines && _memory.doctrine == Doctrine.turtle,
          () => FortifyModule(t).run()),
      Step('air.train', needs: Needs.economy, () => air.train()),
      Step('fleet', () => fleet.run(combatOnly: !directive.economy)),
      Step('training', needs: Needs.economy, () => TrainingModule(t).run()),
      Step('expansion', needs: Needs.expansion, () => ExpansionModule(t).run()),
      Step('economy', needs: Needs.economy, () => EconomyModule(t).run()),
      Step('siege.claim', timed: false, () {
        final plan = t.plan;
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
      // Old units become new ones while they are rested, before the army moves them.
      Step('unitUpgrade', needs: Needs.economy, when: () => t.plan.profile.arsenal.upgradesUnits, timed: false,
          () => UnitUpgradeModule(t, reserveIron: _memory.reserveIron).run()),
      Step('military', () => MilitaryModule(t).run()),
      Step('siege', when: () => siege != null, () => siege!.run()),
      Step('air.fly', () => air.fly()),
      Step('passage.end', timed: false, () => PassageExit.leave(session)),
      // A strategic player upgrades by payback, far beyond level 3; the others upgrade with their surplus up to level 3.
      Step('upgrade', needs: Needs.economy,
          () => t.plan.strategicArmy ? UpgradeModule(t).run() : SurplusUpgradeModule(t).run()),
    ];
  }
}
