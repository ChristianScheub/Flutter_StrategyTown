import 'package:game_core/ai_support.dart';

import '../perception/land/land_set.dart';

/// What the hunt over the water and the settling over water remember (see HuntModule and SettleWater).
class HuntMemory {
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
  Position? goal;
  Set<int>? water;
  LandSet land = LandSet.empty;
  int landTurn = -1000, landStamp = -1;
  Position? portSite;
  bool portTried = false;
  final Set<Position> portBad = {};
  (Position, Position, Position)? landing;
  final Set<String> boats = {};
  final Set<String> crew = {};
  String? builder, settler, walker;
  List<(Position, Position)>? bridge;
  Position? bridgeGoal;
  int bridgeTurn = -1000;
  bool sailing = false;
  int loadStart = 0, quiet = 0;
  Position? search;
  int searchTurn = -1000, searchSince = 0;
  final Set<int> seen = {};

  /// Settling over water (see SettleWater): the rounds a settler in a row
  /// found no site on my land (since, last), the site over the water chosen
  /// for it, when sites were last looked for, and the sites no way led to.
  int noSiteSince = -1, noSiteLast = -1;
  Position? settleSite;
  int settleSiteTurn = -1000;
  final List<Position> settleBad = [];

  /// Whether the land my first city stands on is poor in resources (worked
  /// out for the land of round [homePoorTurn]).
  bool homePoor = false;
  int homePoorTurn = -1;

  /// A settler found no site on my land in round [turn].
  void settlerFoundNoSite(int turn) {
    if (turn - noSiteLast > 1) noSiteSince = turn;
    noSiteLast = turn;
  }

  /// For how many rounds in a row (up to [turn]) a settler found no site.
  int noSiteRounds(int turn) => noSiteLast >= 0 && turn - noSiteLast <= 1 ? turn - noSiteSince : 0;

  /// Where the walker of the search looks next, and when it was last chosen.
  Position? peek;
  int peekTurn = -1000;

  /// Technologies another module needs now (the hunt: dams, the harbour);
  /// the research side learns them before its usual order.
  final Set<String> urgentTechs = {};
  final List<Position> looked = [];
}
