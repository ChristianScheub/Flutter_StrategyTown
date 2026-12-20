import 'package:equatable/equatable.dart';

/// What a running game knows about the scenario it was started from: only ids and the few facts the rules
/// and the display need during play. The scenario's definition is never saved (the catalog supplies it by id),
/// and a free game has none (`GameState.scenario` is null).
final class ScenarioState extends Equatable {
  const ScenarioState({required this.id, required this.regions, this.factionOf = const {}, this.allianceLimit});

  /// The id of the scenario in the catalog.
  final String id;

  /// The id of the region layer of the game: the countries, provinces or tribes of its map, and the real names
  /// of its cities (see `RegionLayer`).
  final String regions;

  /// Which faction each player plays (player id to faction id); empty when the scenario has no factions.
  final Map<String, String> factionOf;

  /// How many players an alliance may hold in this scenario (null: the default of the game).
  final int? allianceLimit;

  /// Written with sorted keys, so the same game gives the same JSON.
  Map<String, dynamic> toJson() => {
        'id': id,
        'regions': regions,
        if (factionOf.isNotEmpty) 'factions': {for (final k in (factionOf.keys.toList()..sort())) k: factionOf[k]},
        if (allianceLimit != null) 'allianceLimit': allianceLimit,
      };

  /// The id of the region layer a saved scenario state names, or null (what must be loaded before the game is read).
  static String? regionsOfJson(Map<String, dynamic>? json) => json?['regions'] as String?;

  factory ScenarioState.fromJson(Map<String, dynamic> json) => ScenarioState(
        id: json['id'] as String,
        regions: json['regions'] as String,
        factionOf: {for (final e in (json['factions'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as String},
        allianceLimit: json['allianceLimit'] as int?,
      );

  @override
  List<Object?> get props => [id, regions, factionOf, allianceLimit];
}
