import 'package:flutter/foundation.dart' show mapEquals;
import 'package:game_core/game_core.dart';

import 'city_template.dart';

/// One building of a city's build plan.
class BuildJob {
  /// Unique within the plans (so the screens can name a line).
  final int id;
  final BuildingType type;

  /// Where it goes: chosen by the player, or picked by the autopilot
  /// (null until picked). Shown as a ghost on the map once known.
  final Position? site;

  /// Whether the player chose [site] (it is then never changed by itself).
  final bool chosen;

  /// "player", or the name of the goal that added the line.
  final String source;

  /// The architect that is on its way to build it.
  final String? unitId;

  const BuildJob(this.id, this.type, {this.site, this.chosen = false, this.source = 'player', this.unitId});

  BuildJob copyWith({Position? site, bool? chosen, String? unitId, bool clearUnit = false, bool clearSite = false}) =>
      BuildJob(id, type,
          site: clearSite ? null : (site ?? this.site),
          chosen: chosen ?? this.chosen,
          source: source,
          unitId: clearUnit ? null : (unitId ?? this.unitId));

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        if (site != null) 'x': site!.x,
        if (site != null) 'y': site!.y,
        'chosen': chosen,
        'source': source,
        if (unitId != null) 'unit': unitId,
      };

  static BuildJob? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    BuildingType? type;
    for (final t in BuildingType.values) {
      if (t.name == json['type']) type = t;
    }
    if (id is! int || type == null) return null;
    final x = json['x'], y = json['y'];
    return BuildJob(id, type,
        site: x is int && y is int ? Position(x: x, y: y) : null,
        chosen: json['chosen'] == true,
        source: json['source'] is String ? json['source'] as String : 'player',
        unitId: json['unit'] is String ? json['unit'] as String : null);
  }
}

/// The settings of the architect autopilot and the build plans of the cities
/// (app only, saved next to the game).
class ArchitectSettings {
  final bool enabled;

  /// Share of the store (as it was at the start of the round) that the
  /// architects leave alone: 0, 10, 25 or 40 percent.
  final int reserve;

  /// At war towers and walls go first.
  final bool defenceFirst;

  /// Train an architect when none is free for the next job.
  final bool trainArchitect;

  /// Cities the player switched off (their plan is kept, not worked on).
  final Set<String> offCities;

  /// The template chosen for a city (by city id); a city without one has none.
  final Map<String, CityTemplate> templates;

  /// What a newly founded city gets (null: none).
  final CityTemplate? newCityTemplate;

  /// Frontier: in a war, one soldier a round.
  final bool soldierInWar;

  const ArchitectSettings({
    this.enabled = false,
    this.reserve = 25,
    this.defenceFirst = true,
    this.trainArchitect = true,
    this.offCities = const {},
    this.templates = const {},
    this.newCityTemplate,
    this.soldierInWar = false,
  });

  static const List<int> reserveChoices = [0, 10, 25, 40];

  static const ArchitectSettings off = ArchitectSettings();

  ArchitectSettings copyWith(
          {bool? enabled,
          int? reserve,
          bool? defenceFirst,
          bool? trainArchitect,
          Set<String>? offCities,
          Map<String, CityTemplate>? templates,
          CityTemplate? newCityTemplate,
          bool clearNewCityTemplate = false,
          bool? soldierInWar}) =>
      ArchitectSettings(
        enabled: enabled ?? this.enabled,
        reserve: reserve ?? this.reserve,
        defenceFirst: defenceFirst ?? this.defenceFirst,
        trainArchitect: trainArchitect ?? this.trainArchitect,
        offCities: offCities ?? this.offCities,
        templates: templates ?? this.templates,
        newCityTemplate: clearNewCityTemplate ? null : (newCityTemplate ?? this.newCityTemplate),
        soldierInWar: soldierInWar ?? this.soldierInWar,
      );

  /// The settings with [template] chosen for [cityId] (null: none).
  ArchitectSettings withTemplate(String cityId, CityTemplate? template) {
    final next = {...templates};
    template == null ? next.remove(cityId) : next[cityId] = template;
    return copyWith(templates: next);
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'reserve': reserve,
        'defenceFirst': defenceFirst,
        'trainArchitect': trainArchitect,
        if (offCities.isNotEmpty) 'offCities': offCities.toList()..sort(),
        if (templates.isNotEmpty)
          'templates': {for (final id in templates.keys.toList()..sort()) id: templates[id]!.name},
        if (newCityTemplate != null) 'newCityTemplate': newCityTemplate!.name,
        if (soldierInWar) 'soldierInWar': true,
      };

  factory ArchitectSettings.fromJson(Object? json) {
    if (json is! Map) return off;
    final reserve = json['reserve'];
    final cities = json['offCities'];
    final chosen = json['templates'];
    return ArchitectSettings(
      enabled: json['enabled'] == true,
      reserve: reserve is int && reserveChoices.contains(reserve) ? reserve : 25,
      defenceFirst: json['defenceFirst'] != false,
      trainArchitect: json['trainArchitect'] != false,
      offCities: cities is List ? cities.whereType<String>().toSet() : const {},
      templates: {
        if (chosen is Map)
          for (final e in chosen.entries)
            if (e.key is String && CityTemplate.byName(e.value) != null) e.key as String: CityTemplate.byName(e.value)!,
      },
      newCityTemplate: CityTemplate.byName(json['newCityTemplate']),
      soldierInWar: json['soldierInWar'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArchitectSettings &&
      other.enabled == enabled &&
      other.reserve == reserve &&
      other.defenceFirst == defenceFirst &&
      other.trainArchitect == trainArchitect &&
      other.offCities.length == offCities.length &&
      other.offCities.containsAll(offCities) &&
      other.newCityTemplate == newCityTemplate &&
      other.soldierInWar == soldierInWar &&
      mapEquals(other.templates, templates);

  @override
  int get hashCode => Object.hash(enabled, reserve, defenceFirst, trainArchitect, offCities.length, templates.length,
      newCityTemplate, soldierInWar);
}
