import 'package:game_core/ai_support.dart';

import '../dials/strategy_knobs.dart';
import '../perception/land/land_reach.dart';
import 'air_intel.dart';
import 'fort_memory.dart';
import 'hunt_memory.dart';
import 'planner_memory.dart';

/// What the AI remembers between turns. Everything here can be rebuilt from
/// the game state, so losing it (new game, load) only costs a little time.
class AiMemory {
  /// The doctrine a Medium player plays now, and since when.
  Doctrine? doctrine;
  int doctrineTurn = -1000;

  /// The dials for this turn (the neutral ones unless a doctrine or a network sets them).
  StrategyKnobs knobs = StrategyKnobs.neutral;

  /// The planner's part.
  final PlannerMemory planner = PlannerMemory();

  /// The part of the hunt over the water.
  final HuntMemory hunt = HuntMemory();

  /// The settlers held back from founding a city this round: the hunt ships them, or (in the settler autopilot)
  /// somebody else moves them.
  final Set<String> settleHeld = {};

  /// Where each settler is heading to found a city.
  final Map<String, Position> settleTargets = {};

  /// Units that were chosen to build a specific building, and where.
  final Map<String, Position> buildSites = {};

  /// What each research architect is building (see ResearchModule).
  final Map<String, BuildingType> homeProject = {};

  /// The walls a turtle is building (see FortifyModule).
  final FortMemory fort = FortMemory();

  /// Iron the air force is saving up for its next aircraft: soldiers wait
  /// for it (except in defence), or they would eat every bit of iron.
  int reserveIron = 0;

  /// Turn from which the AI looks for a coast to build a harbour again.
  int harbourRetryTurn = 0;

  /// The city the AI is growing (it needs room or people for the next
  /// level: housing first, then the upgrade), or null.
  String? growCity;

  /// Turn from which the AI tries to grow a city again after it found no way.
  int growRetryTurn = 0;

  /// Tiles (by key) of remembered buildings an air strike found gone: not aimed at until something is seen there.
  final Set<int> airGhosts = {};

  /// The airlift: the last drop (round, target city, paratroopers),
  /// the round until which a city is left alone after a drop on it failed,
  /// and how many more paratroopers it is given per failed drop (tile key).
  (int, Position, List<String>)? airDrop;
  final Map<int, int> airPause = {};
  final Map<int, int> airExtra = {};

  /// The runaway this AI stands against with others (see `DiplomacyModule`), and since which round.
  (String, int)? standsAgainst;

  /// The last reach of the army over land, and since when it has had no enemy in reach (see [IdleArmy]).
  LandReach? landReachOfArmy;
  int? idleSince;

  /// Per enemy, whether its city can be walked to over the terrain, with what that answer was made of (see [IdleArmy]).
  final Map<String, (TileMap, Position, Position, String, bool)> terrainReach = {};

  /// The war target of the diplomacy's planning pass, and the round it was
  /// worked out in (see `DiplomacyModule._planTarget`).
  String? warPlanTarget;
  int? warPlanTurn;

  /// The last round this AI was at war with anybody (for deciding when peace has lasted too long).
  int lastWarTurn = 0;

  /// When this AI last proposed something to somebody ("kind|player" -> turn),
  /// so it does not ask every round.
  final Map<String, int> proposedAt = {};

  /// Offers still open ('kind|player' -> round sent and
  /// how the two stood then), and how often in a row each was turned down
  /// (with how the two stood at the last no).
  final Map<String, (int, DiplomaticStatus)> offersOpen = {};
  final Map<String, (int, DiplomaticStatus)> refused = {};

  /// The round it ended its deals with a
  /// player it means to attack, by player.
  final Map<String, int> dealsEndedFor = {};

  /// With fog of war: the unit sent out to find the others, where it is
  /// heading, and how many points it has been sent to (see ExploreModule).
  String? scoutId;
  Position? scoutTarget;
  int scoutLeg = 0;

  /// The improved search: per direction along the circle of the starts
  /// (+1 and -1) the unit that goes there, and how many points along it
  /// have been looked at.
  final Map<int, String> scouts = {};
  final Map<int, int> scoutSteps = {};

  /// The lookout of each frontier city (city id -> unit id).
  final Map<String, String> pickets = {};

  /// Random events: the unit looking for a ruin and how many points of the
  /// ring around the capital it has walked to (see RuinModule).
  String? ruinSeeker;
  int ruinLeg = 0;

  /// Cyber warfare (stage 4): the players that hacked this one and were seen doing it (the victim has `cryptography`,
  /// so the hack left the incident `cyberAttack`), with the round of the last hack. For `CyberModule.grudgeRounds` the
  /// author counts as an enemy, whether the two are at war or not.
  final Map<String, int> hackedBy = {};

  /// The round in which this player last saw a stealth unit of another player (an exposed submarine in its perception) or was the victim of a
  /// covert intrusion (stage 2, `CovertModule.note`); 0: never. The detectors and the research of `sonar` are wished for a while after it.
  int stealthSeen = 0;

  /// The enemy aircraft seen or met lately and where they struck (see [AirIntel]).
  final AirIntel air = AirIntel();

  /// Where and in which round an enemy submarine was last seen: the sub hunters patrol there.
  (Position, int)? submarineSeen;

  /// How long a stealth unit that was seen keeps the wish for detectors, in rounds.
  static const int stealthRounds = 60;

  /// Whether a stealth unit was seen recently, at [turn].
  bool sawStealthRecently(int turn) => stealthSeen > 0 && turn - stealthSeen < stealthRounds;

  /// Remembers that a stealth unit of another player was seen: one that the perception holds (it is exposed or found), or a covert intrusion
  /// that this player suffered (it has a detector at work, and the intruder was found).
  void noteStealth(GameState state, String me) {
    for (final u in StealthRules.stealthUnits(state.units)) {
      if (u.spec.stealth?.medium == StealthMedium.submerged && DiplomacyRules.atWar(state, me, u.ownerID)) {
        submarineSeen = (u.position, state.turn);
        break;
      }
    }
    for (final u in StealthRules.stealthUnits(state.units)) {
      if (u.ownerID != me &&
          !Vision.sideOf(state, me).contains(u.ownerID)) {
        stealthSeen = state.turn;
        return;
      }
    }
    for (final i in state.diplomacy.incidents) {
      if ((i.kind == IncidentKind.covertIntrusion || i.kind == IncidentKind.espionage) &&
          i.victim == me &&
          state.turn - i.turn < stealthRounds) {
        stealthSeen = i.turn > stealthSeen ? i.turn : stealthSeen;
      }
    }
  }

  /// The architects that follow the army to build siege towers.
  final List<String> siegeArchitects = [];

  /// Units chosen as builders (so two workers do not build the same thing).
  final Set<String> builders = {};

  /// Smoothed threat level (see [ThreatModel]): rises at once, falls slowly.
  double threatLevel = 0;

  /// Whether another player can reach my cities by land, with the turn it was
  /// last checked.
  final Map<String, (int, bool)> reachCache = {};

  /// With fog of war: the greatest strength seen of each other player's army
  /// at once, (turn, strength), for diplomacy.
  final Map<String, (int, double)> seenStrength = {};

  /// Fighters seen last turn, to notice how many were lost.
  Set<String> knownFighters = {};

  /// (turn, fighters lost) of the latest turns.
  final List<(int, int)> losses = [];

  /// Raised after heavy losses: the army must be this much stronger before the
  /// AI attacks again. Fades back to zero over time.
  double attackPenalty = 0;
  int penaltyTurn = -100;

  /// Compares the fighters alive now with last turn's and, after heavy losses,
  /// makes the AI more careful about attacking.
  void trackFighters(Set<String> fighterIds, int turn) {
    final dead = knownFighters.difference(fighterIds).length;
    if (dead > 0) losses.add((turn, dead));
    knownFighters = fighterIds;
    losses.removeWhere((l) => turn - l.$1 > 6);
    final recent = losses.fold(0, (sum, l) => sum + l.$2);
    if (recent >= 5 && turn - penaltyTurn >= 6) {
      attackPenalty = (attackPenalty + 0.6).clamp(0.0, 3.0);
      penaltyTurn = turn;
    }
    attackPenalty = (attackPenalty - 0.03).clamp(0.0, 3.0);
  }

  /// Drops entries of units that no longer exist in [units] (a few entries
  /// are asked of the list's id table; no set of every unit's id is made).
  void forgetMissing(List<Unit> units) {
    if (settleTargets.isEmpty && buildSites.isEmpty && builders.isEmpty) return;
    bool gone(String id) => GameState.unitById(units, id) == null;
    settleTargets.removeWhere((id, _) => gone(id));
    buildSites.removeWhere((id, _) => gone(id));
    builders.removeWhere(gone);
  }
}
