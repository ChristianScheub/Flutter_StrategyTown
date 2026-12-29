/// The fixed values of the arsenals that more than one topic asks for.
abstract final class ArsenalDials {
  /// The research that opens the missiles.
  static const missileResearch = {
    'liquid_rockets',
    'rocketry',
    'missile_defence',
    'hypersonics',
    'intercontinental_missiles',
  };

  /// The research that opens the strategic strikes.
  static const strategicResearch = {'nuclear_weapons', 'submarine_launched_missiles'};
}
