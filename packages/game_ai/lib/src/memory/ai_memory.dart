import 'package:game_core/ai_support.dart';
import 'air_intel.dart';
import 'fort_memory.dart';
import '../perception/land/land_set.dart';
import '../dials/strategy_knobs.dart';
import '../perception/land/land_reach.dart';

/// What the AI remembers between turns. Everything here can be rebuilt from
/// the game state, so losing it (new game, load) only costs a little time.
class AiMemory {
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

  /// The doctrine a Medium player plays now, and since when.
  Doctrine? doctrine;
  int doctrineTurn = -1000;

  /// The dials for this turn (the neutral ones unless a doctrine or a network sets them).
  StrategyKnobs knobs = StrategyKnobs.neutral;

  /// Since when each signal of the plan has held without a break (see [held]).
  final Map<String, int> _signalSince = {};

  /// Whether [cond] has held for at least [rounds] rounds in a row by [turn]
  /// (at once for 0): how a level's reaction time delays its answers. Asked
  /// every turn for each signal, so a break starts the count again.
  bool held(String signal, bool cond, int turn, int rounds) {
    if (!cond) {
      _signalSince.remove(signal);
      return false;
    }
    final since = _signalSince.putIfAbsent(signal, () => turn);
    return turn - since >= rounds;
  }

  /// Where each settler is heading to found a city.
  final Map<String, Position> settleTargets = {};

  /// Units that were chosen to build a specific building, and where.
  final Map<String, Position> buildSites = {};

  /// What each research architect is building (see ResearchModule).
  final Map<String, BuildingType> homeProject = {};

  /// Architects busy with the research side this turn; the front builder
  /// leaves them alone.
  final Set<String> homeBusy = {};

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

  /// The number of cities on the map when it last changed, and since when it
  /// has been that: a long stand-off makes the AI bolder (see [impatience]).
  int citySignature = -1;
  int citiesChangedTurn = 0;

  /// 0 to 0.4: how much lower the bar for an attack is after a long time
  /// without a city changing hands (a war that goes nowhere is not won by waiting).
  double impatience(int turn) => ((turn - citiesChangedTurn - 40) / 300).clamp(0.0, 0.5);

  /// The wall chosen to break through for a target ("x,y"): (turn, building id).
  final Map<String, (int, String?)> breachCache = {};

  /// The enemy cities (by tile key) the army can
  /// reach by land (water only crossed on dams; buildings left out, a wall
  /// can be broken), and the round that was worked out.
  int landReachTurn = -1000;
  Position? landReachFrom;
  final Map<int, bool> landReach = {};

  /// With no city in reach by land, the nearest
  /// building of the rival that is (or null), the round and the place it was
  /// worked out from.
  Position? landOther;
  int landOtherTurn = -1000;
  Position? landOtherFrom;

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

  /// Soldiers drafted onto a transport boat this turn; the army leaves them be.
  final Set<String> drafted = {};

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

  /// The hunt over the water (on trial, see HuntModule): what it goes for
  /// (a rival's city, or land to look at) and the water by it; the land my
  /// cities stand on, with when and for which cities it was worked out; the
  /// port city's site, whether one was looked for and the sites no settler
  /// could reach; the landing; the boats, the soldiers chosen to board them,
  /// the architect, the settler and the walker of the hunt; the bridge of
  /// dams being built (for which goal, since when); whether the boats are
  /// under way and since when they load; the round a rival city was last
  /// known; the land to look at next, when it was last looked for, the cells
  /// of the map my units stood in, and the land looked at.
  Position? huntGoal;
  Set<int>? huntWater;
  LandSet huntLand = LandSet.empty;
  int huntLandTurn = -1000, huntLandStamp = -1;
  Position? huntPortSite;
  bool huntPortTried = false;
  final Set<Position> huntPortBad = {};
  (Position, Position, Position)? huntLanding;
  final Set<String> huntBoats = {};
  final Set<String> huntCrew = {};
  String? huntBuilder, huntSettler, huntWalker;
  List<(Position, Position)>? huntBridge;
  Position? huntBridgeGoal;
  int huntBridgeTurn = -1000;
  bool huntSailing = false;
  int huntLoadStart = 0, huntQuiet = 0;
  Position? huntSearch;
  int huntSearchTurn = -1000, huntSearchSince = 0;
  final Set<int> huntSeen = {};

  /// Settling over water (see SettleWater): the rounds a settler in a row
  /// found no site on my land (since, last), the site over the water chosen
  /// for it, when sites were last looked for, and the sites no way led to.
  int noSiteSince = -1, noSiteLast = -1;
  Position? settleSite;
  int settleSiteTurn = -1000;
  final List<Position> settleBad = [];

  /// Whether the land my first city stands on is poor in resources (worked
  /// out for the land of round [homePoorTurn]), and the settlers held back
  /// from founding a city on it this round (they are shipped).
  bool homePoor = false;
  int homePoorTurn = -1;
  final Set<String> settleHeld = {};

  /// A settler found no site on my land in round [turn].
  void settlerFoundNoSite(int turn) {
    if (turn - noSiteLast > 1) noSiteSince = turn;
    noSiteLast = turn;
  }

  /// For how many rounds in a row (up to [turn]) a settler found no site.
  int noSiteRounds(int turn) => noSiteLast >= 0 && turn - noSiteLast <= 1 ? turn - noSiteSince : 0;

  /// Where the walker of the search looks next, and when it was last chosen.
  Position? huntPeek;
  int huntPeekTurn = -1000;

  /// Technologies another module needs now (the hunt: dams, the harbour);
  /// the research side learns them before its usual order.
  final Set<String> urgentTechs = {};
  final List<Position> huntLooked = [];

  /// The architects that follow the army to build siege towers.
  final List<String> siegeArchitects = [];

  /// Units chosen as builders (so two workers do not build the same thing).
  final Set<String> builders = {};

  /// Smoothed threat level (see [ThreatModel]): rises at once, falls slowly.
  double threatLevel = 0;

  /// Whether another player can reach my cities by land, with the turn it was
  /// last checked.
  final Map<String, (int, bool)> reachCache = {};

  /// Phase of the last turn and since when it has been that phase, so the AI
  /// does not flip between phases every turn.
  String lastPhase = '';
  int phaseSince = 0;

  /// Next logic: the largest defence (army, without towers) seen of each rival,
  /// with the turn it was seen; it fades while out of sight (see AiPlan).
  final Map<String, (int, double)> seenDefence = {};

  /// Next logic: rounds in a row an attack under way was not ready any more.
  int attackNotReady = 0;

  /// The city the campaign went for last round (next logic: it is kept
  /// unless another one is clearly better).
  Position? lastCampaign;

  /// The largest army (fighters) seen of each other player: (turn, count).
  final Map<String, (int, double)> seenArmies = {};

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
