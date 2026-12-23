import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';


/// Which buildings the repair autopilot sets to repair themselves.
enum RepairScope {
  defence('Defence', 'City centres, walls, towers and fortresses.'),
  economy('Economy', 'Everything that is not defence: farms, mines, camps, mills, libraries and so on.'),
  all('All buildings', 'Every building you own, now and every one you build later.');

  final String _label, _help;
  const RepairScope(this._label, this._help);

  String get label => tr('repairScope:$name.title', fallback: _label);
  String get help => tr('repairScope:$name.help', fallback: _help);

  /// Whether [type] is in this scope.
  bool covers(BuildingType type) {
    final defence = defenceTypes.contains(type);
    return switch (this) {
      RepairScope.defence => defence,
      RepairScope.economy => !defence,
      RepairScope.all => true,
    };
  }

  static const Set<BuildingType> defenceTypes = {
    BuildingType.cityCenter,
    BuildingType.wall,
    BuildingType.defensiveTower,
    BuildingType.flakTower,
    BuildingType.fortress,
  };
}

/// The settings of the repair autopilot (app only, saved next to the game).
class RepairSettings {
  final bool enabled;
  final RepairScope scope;

  const RepairSettings({this.enabled = false, this.scope = RepairScope.all});

  static const RepairSettings off = RepairSettings();

  RepairSettings copyWith({bool? enabled, RepairScope? scope}) =>
      RepairSettings(enabled: enabled ?? this.enabled, scope: scope ?? this.scope);

  Map<String, dynamic> toJson() => {'enabled': enabled, 'scope': scope.name};

  factory RepairSettings.fromJson(Object? json) {
    if (json is! Map) return off;
    return RepairSettings(
      enabled: json['enabled'] == true,
      scope: RepairScope.values.where((s) => s.name == json['scope']).firstOrNull ?? RepairScope.all,
    );
  }

  @override
  bool operator ==(Object other) => other is RepairSettings && other.enabled == enabled && other.scope == scope;

  @override
  int get hashCode => Object.hash(enabled, scope);
}
