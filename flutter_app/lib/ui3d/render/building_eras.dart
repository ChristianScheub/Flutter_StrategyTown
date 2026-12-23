import 'package:game_core/game_core.dart';

/// The eras the buildings of the classic map are drawn in: the era of every
/// player of one state of the game, read once from [EraRules.eraOf] (never in
/// the drawing loop). Only for the picture: no rule looks at it.
class BuildingEras {
  final Map<String, int> _byOwner;

  /// The era of the player who looks: what is planned or previewed (no owner
  /// yet) is drawn in it.
  final int own;

  const BuildingEras(this._byOwner, {this.own = 1});

  static const BuildingEras none = BuildingEras({});

  /// The eras of the game on the screen, set by the game screen as it builds:
  /// the small pictures of buildings in the panels ([ModelIcon]) show them as
  /// the map does.
  static BuildingEras current = none;

  static final Expando<BuildingEras> _kept = Expando();

  /// The eras of [state], worked out once for it.
  static BuildingEras of(GameState state) => _kept[state] ??= BuildingEras(
        {for (final id in state.playerManager.playerIds) id: EraRules.eraOf(state, id)},
        own: state.playerManager.playerIds.contains(state.currentPlayerId) ? EraRules.eraOf(state, state.currentPlayerId) : 1,
      );

  /// The first era in which [type] can be built (read from the research tree).
  static int unlockEra(BuildingType type) => _unlock[type.index];

  static final List<int> _unlock = [
    for (final type in BuildingType.values)
      switch (buildingRequiresTech[type]) {
        null => 1,
        final tech => TechTree.standard.technologies.firstWhere((t) => t.id == tech).era,
      },
  ];

  /// The style [b] is drawn in: the era of its owner, but not before the era
  /// in which it can be built (a captured airfield stays one of its time).
  int styleOf(Building b) => styleFor(b.type, b.ownerID);

  /// [styleOf] for a building of [type] of [ownerID] (empty: the player who
  /// looks).
  int styleFor(BuildingType type, String ownerID) {
    final era = ownerID.isEmpty ? own : _byOwner[ownerID] ?? 1;
    final first = unlockEra(type);
    return era < first ? first : era;
  }
}
