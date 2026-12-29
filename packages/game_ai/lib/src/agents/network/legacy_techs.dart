/// The technologies and the era rule that the neural networks were trained on (arsenal concept, N-05, stage 0).
///
/// The inputs of the networks have a fixed size and a fixed meaning, and saved weights stay valid (C-05), so what
/// they read about research is **frozen**: the 59 technologies of the game before the arsenal concept, grouped by
/// era, and the rule that turns a set of completed technologies into an era with the thresholds of that time.
/// Technologies added later (the 22 of eras I to V, the 41 of era VI) are invisible to the network: they change no
/// era, no share of completed technologies and no count of technologies that a rival has and I have not. The
/// network plays on and does not understand the new content (a documented limitation, Q-05).
///
/// Nothing here reads `TechTree.standard` or `EraRules`; a test (`features_golden_test`) pins the 59 ids against the
/// first 59 technologies of the tree and the golden vectors pin every input that reads them.
class LegacyTechs {
  LegacyTechs._();

  /// The technologies of each era (index 0 is era I), in the order of the tree of that time: 12, 14, 11, 11 and 11.
  static const List<List<String>> byEra = [
    [
      'tools', 'sawmilling', 'milling', 'quarrying', 'granaries', 'writing', 'mathematics', 'medicine',
      'bronze_weapons', 'archery', 'horseback_riding', 'masonry',
    ],
    [
      'mercenaries', 'siege_engineering', 'watchtowers', 'ironworking', 'crop_rotation', 'deep_mining',
      'standing_army', 'fortification', 'hydraulics', 'drill', 'steel_armour', 'composite_bows', 'cavalry_charge',
      'siege_crews',
    ],
    [
      'forestry', 'trade', 'supply_lines', 'gunpowder', 'cavalry_tactics', 'artillery', 'engineering', 'shipbuilding',
      'fishing', 'navigation', 'harbour_defences',
    ],
    [
      'naval_mines', 'minesweeping', 'naval_supremacy', 'electricity', 'modern_logistics', 'combustion',
      'rifled_weapons', 'sharpshooters', 'cavalry_doctrine', 'heavy_ordnance', 'steel_hulls',
    ],
    [
      'modern_medicine', 'radar', 'air_defence_at_sea', 'flight', 'fighters', 'bombers', 'anti_air', 'air_transport',
      'paratroopers', 'maritime_patrol', 'armoured_warfare',
    ],
  ];

  /// How many legacy technologies there are (the divisor of the network's research input).
  static const int count = 59;

  /// The 59 ids as a set.
  static final Set<String> ids = {for (final era in byEra) ...era};

  /// How many technologies of era 1, 2, 3 and 4 open era 2, 3, 4 and 5 (60 % of the eras of 12, 14, 11 and 11
  /// technologies, rounded up).
  static const List<int> thresholds = [8, 9, 7, 7];

  /// The key technology that must also be researched to leave era 1, 2, 3 and 4.
  static const List<String> keys = ['bronze_weapons', 'ironworking', 'engineering', 'electricity'];

  /// The highest era the network knows.
  static const int maxEra = 5;

  /// The era of a player with these completed technologies under the legacy rule: the highest era whose
  /// predecessor has [thresholds] technologies done and its key technology. At most [maxEra], whatever else is done.
  static int eraOf(Set<String> completed) {
    final kept = _eraKept[completed];
    if (kept != null) return kept;
    var era = 1;
    while (era < maxEra && doneInEra(completed, era) >= thresholds[era - 1] && completed.contains(keys[era - 1])) {
      era++;
    }
    return _eraKept[completed] = era;
  }

  // The answer depends on the set only (a state's sets are never changed): worked out once per set.
  static final Expando<int> _eraKept = Expando();

  /// How many of the legacy technologies of [era] (1 to 5) are in [completed].
  static int doneInEra(Set<String> completed, int era) {
    var n = 0;
    for (final id in byEra[era - 1]) {
      if (completed.contains(id)) n++;
    }
    return n;
  }

  /// How many legacy technologies are in [completed] (the others are not counted).
  static int doneCount(Set<String> completed) {
    var n = 0;
    for (final id in completed) {
      if (ids.contains(id)) n++;
    }
    return n;
  }

  /// How many legacy technologies [theirs] has that [mine] has not.
  static int missingIn(Set<String> theirs, Set<String> mine) {
    var n = 0;
    for (final id in theirs) {
      if (ids.contains(id) && !mine.contains(id)) n++;
    }
    return n;
  }
}
