import 'package:game_core/game_core.dart';

/// What the auto-upgrade of the human player does (see
/// `AutoUpgradeRunner`). It lives only in the app, per game; the default is
/// off.
class AutoUpgradeSettings {
  /// The buildings it can raise, in the order the settings list them.
  static const List<BuildingType> kinds = [BuildingType.farm, BuildingType.mine, BuildingType.lumberCamp];

  /// The payback limits to choose from (rounds) and the default.
  static const List<int> paybackChoices = [10, 20, 30, 45, 60];
  static const int defaultPayback = EconomyRules.defaultMaxPayback;

  /// The caps of upgrades per round to choose from and the default.
  static const List<int> perRoundChoices = [1, 3, 5, 8, 10, 25, 50, 100];
  static const int defaultPerRound = 3;

  /// The share of each resource that stays in the store (it is for building
  /// and training); counted on what the store held at the start of the round.
  static const double reserveShare = 0.25;

  /// The types that are raised automatically (empty: off).
  final Set<BuildingType> types;

  /// An upgrade must pay back within this many rounds.
  final int maxPayback;

  /// At most this many upgrades per round.
  final int perRound;

  const AutoUpgradeSettings({this.types = const {}, this.maxPayback = defaultPayback, this.perRound = defaultPerRound});

  static const AutoUpgradeSettings off = AutoUpgradeSettings();

  bool get isOn => types.isNotEmpty;

  AutoUpgradeSettings withType(BuildingType type, bool on) => AutoUpgradeSettings(
        types: on ? {...types, type} : ({...types}..remove(type)),
        maxPayback: maxPayback,
        perRound: perRound,
      );

  AutoUpgradeSettings withLimits({int? maxPayback, int? perRound}) => AutoUpgradeSettings(
        types: types,
        maxPayback: maxPayback ?? this.maxPayback,
        perRound: perRound ?? this.perRound,
      );

  Map<String, dynamic> toJson() => {
        'types': [for (final k in kinds) if (types.contains(k)) k.name],
        'maxPayback': maxPayback,
        'perRound': perRound,
      };

  /// The settings in [json]; anything unreadable falls back to the default.
  static AutoUpgradeSettings fromJson(Object? json) {
    if (json is! Map) return off;
    final names = json['types'];
    final types = <BuildingType>{
      if (names is List)
        for (final k in kinds)
          if (names.contains(k.name)) k,
    };
    final pay = json['maxPayback'], per = json['perRound'];
    return AutoUpgradeSettings(
      types: types,
      maxPayback: pay is int && pay >= 1 && pay <= 1000 ? pay : defaultPayback,
      perRound: per is int && per >= 1 && per <= 100 ? per : defaultPerRound,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AutoUpgradeSettings &&
      other.maxPayback == maxPayback &&
      other.perRound == perRound &&
      other.types.length == types.length &&
      other.types.containsAll(types);

  @override
  int get hashCode => Object.hash(maxPayback, perRound, Object.hashAllUnordered(types));

  @override
  String toString() => 'AutoUpgradeSettings(${types.map((t) => t.name).join('+')}, $maxPayback rounds, $perRound a round)';
}
