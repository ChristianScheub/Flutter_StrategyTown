import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/resource/resource.dart';
import '../../rules/cyber_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';

/// The AI's use of the hack (arsenal concept 6.5, stage 4). From the level `advanced` (`ArsenalSkill.hacks`) it researches
/// `cyber_warfare` early, builds the data centre once the technology is done and pays for one hack per round at the rival that leads in
/// research and is an enemy (at war, or a player that hacked it and was seen doing so), honouring the cooldown of each target. From `basic`
/// (`ArsenalSkill.guardsResearch`) it researches `cryptography` and then `firewalls` first once a rival has `cyber_warfare`.
///
/// Two small hooks are read by [ResearchModule]: [wantsDataCentre] (the data centre is one more project of the architect that builds the
/// research buildings) and [researchBonus] (a priority bonus in the choice of the next technology). Nothing here draws a random number.
class CyberModule {
  final AgentSession s;
  final AiPlan plan;
  final AiMemory mem;

  CyberModule(this.s, this.plan, this.mem);

  /// How long a hack that the AI was told about keeps its author an enemy: the length of the incident (`IncidentKind.cyberAttack`).
  static final int grudgeRounds = IncidentKind.cyberAttack.rounds;

  /// What a hack leaves in the stores (the research and the buildings of the research side keep the same reserve).
  static const _reserve = {
    ResourceType.wood: 120,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
  };

  // ---- the hooks of the research module ---------------------------------------------------------

  /// Whether a player at [skill] wants a data centre now: it can hack in every respect but the building, and has none.
  static bool wantsDataCentre(GameState state, String me, ArsenalSkill skill) {
    if (!skill.hacks) return false;
    final done = state.researchOf(me).completed;
    if (!done.any(CyberRules.enablesHack)) return false;
    if (state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.dataCentre)) return false;
    return ResearchRules.canBuild(state, me, BuildingType.dataCentre);
  }

  /// How far the research choice moves [techId] up the priority list of [ResearchModule] for a player at [skill] (a score bonus: a larger
  /// number is picked sooner). `cryptography` and `firewalls` jump the list once a rival that can be seen has `cyber_warfare`;
  /// `cyber_warfare` moves up from the third place after the economy for the levels that hack.
  static int researchBonus(GameState state, String me, ArsenalSkill skill, String techId) {
    switch (techId) {
      case 'cryptography':
        return skill.guardsResearch && _rivalCanHack(state, me) ? 200 : 0;
      case 'firewalls':
        return skill.guardsResearch && _rivalCanHack(state, me) ? 100 : 0;
      case 'cyber_warfare':
        return skill.hacks ? 3 : 0;
    }
    return 0;
  }

  /// Whether a rival that [me] can see has completed a technology that enables the hack.
  static bool _rivalCanHack(GameState state, String me) {
    for (final id in EraRules.visibleRivals(state, me)) {
      for (final tech in state.researchOf(id).completed) {
        if (CyberRules.enablesHack(tech)) return true;
      }
    }
    return false;
  }

  // ---- the turn ------------------------------------------------------------------------------------

  /// One hack at most per round (the module runs once a turn).
  void run() {
    if (!plan.profile.arsenal.hacks) return;
    final me = s.playerId;
    _noteAttribution(s.state);
    if (!CyberRules.canHack(s.state, me)) return;
    final price = CyberRules.priceOf();
    final v = AiView(s.state, me);
    if (!price.entries.every((e) => v.amount(e.key) - e.value >= (_reserve[e.key] ?? 0)) || !plan.canSpend(v, price)) return;
    final target = _target(v);
    if (target != null) s.hack(target);
  }

  /// Writes down who hacked this player and was seen doing so: the victim has `cryptography` and the game has deep diplomacy, so the
  /// hack left an incident. The author stays an enemy for [grudgeRounds].
  void _noteAttribution(GameState state) {
    final me = s.playerId;
    for (final i in state.diplomacy.incidents) {
      if (i.kind != IncidentKind.cyberAttack || i.victim != me) continue;
      if ((mem.hackedBy[i.actor] ?? -1) < i.turn) mem.hackedBy[i.actor] = i.turn;
    }
  }

  bool _isEnemy(AiView v, String id) {
    if (v.opponents.contains(id)) return true;
    final since = mem.hackedBy[id];
    return since != null && v.turn - since < grudgeRounds;
  }

  /// The enemy that leads in research (most technologies, then the lowest id) among those that can be hacked now and have a research
  /// running (a hack on idle universities slows nothing), or null.
  String? _target(AiView v) {
    final me = s.playerId;
    String? best;
    var most = -1;
    for (final id in v.state.playerManager.playerIds) {
      if (id == me || !_isEnemy(v, id)) continue;
      if (CyberRules.check(v.state, me, id) != null) continue;
      final research = v.state.researchOf(id);
      if (research.active.isEmpty) continue;
      final n = research.completed.length;
      if (n > most || (n == most && id.compareTo(best!) < 0)) {
        best = id;
        most = n;
      }
    }
    return best;
  }
}
