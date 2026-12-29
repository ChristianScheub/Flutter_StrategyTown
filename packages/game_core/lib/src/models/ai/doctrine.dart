/// A way of playing, by name: what a player or a leader prefers and a save records. What it changes are dials of
/// the computer players (`StrategyKnobs`). A player that uses doctrines (Medium) picks one from what it sees and
/// changes it when the game turns.
enum Doctrine {
  /// Balanced: the dials as the rules always did.
  balanced('Balanced'),

  /// Early, hard, with close combat: for a near neighbour.
  rusher('Rusher'),

  /// Holds, builds towers and siege weapons, takes pacts: when weak.
  turtle('Turtle'),

  /// Many cities, a smaller army, pacts: room to grow.
  boomer('Boomer'),

  /// Research toward ships and aircraft and use them: a tech lead.
  skyAndSea('Sky and sea'),

  /// Fast strikes at the weakest neighbour, wherever it is.
  raider('Raider');

  final String label;
  const Doctrine(this.label);
}
