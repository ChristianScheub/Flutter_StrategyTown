/// Whom an army can get to by land, with the borders as they are (see [IdleArmy.reachOf]). The army is taken apart into
/// the areas its fighters stand in: a part of it may be shut in (a tile of my own enclosed by a neighbour, where the
/// rules put troops moved out of foreign land) while the rest fights.
class LandReach {
  LandReach(this.turn, this.key, this.wars, this.cities, this.borders, this.shutBorders, this.army, this.shut, this.complete, this.opens);

  /// When it was worked out, and for which wars and closed borders.
  final int turn;
  final String key;

  /// Players at war with me whose land some part of the army can walk to.
  final Set<String> wars;

  /// The city tiles of those players that fighters of mine can walk to (by tile key).
  final Set<int> cities;

  /// Players whose closed land (peace or a pact) borders any area of mine.
  final Set<String> borders;

  /// Those bordering an area with fighters and no enemy in it: a war on one of them gives these fighters work.
  final Set<String> shutBorders;

  /// Fighters looked at, and how many of them stand in an area without an enemy.
  final int army, shut;

  /// Whether the whole way was looked at; false on a map too large for it (then nothing is concluded).
  final bool complete;

  /// Per player at peace with me: the fighters shut in now who could walk to an enemy if its land were open.
  final Map<String, int> opens;

  /// Whether at least half of the army has no enemy to walk to.
  bool get mostlyShut => army > 0 && shut * 2 >= army;
}
