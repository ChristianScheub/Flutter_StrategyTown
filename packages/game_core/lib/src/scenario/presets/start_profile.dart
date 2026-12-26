import 'city_preset.dart';
import 'land_preset.dart';

/// How a faction starts besides where it stands: its era, how its cities are built up, how its land is built up (a wall along its
/// border and outposts inside) and how its start resources grow with its cities. One type for the scenario's default and for a faction's own: a faction's [over] the scenario's, field by
/// field (an unset field takes the base's value). Everything unset is the standard (see [standard]).
final class StartProfile {
  const StartProfile({this.era, this.cities, this.citiesByStrength, this.land, this.resourcesPerExtraCity, this.extraLevels});

  /// The era the faction starts in (1 to 5; 1: the free game's start, no research seed).
  final int? era;

  /// How its start cities are built up (see [CityPreset]).
  final CityPreset? cities;

  /// How its start cities are built up by the strength of the faction (see [CityPresets]), where [cities] says nothing: a
  /// large country is built up more than a small one.
  final CityPresets? citiesByStrength;

  /// How its land is built up beyond the cities (see [LandPreset]); null: not at all (what every other profile is).
  final LandPreset? land;

  /// The start resources of a faction are the ordinary start times `1 + resourcesPerExtraCity x (cities - 1)`. A first value,
  /// not tuned.
  final double? resourcesPerExtraCity;

  /// How many levels every start building but the city centres (their level is the [CityPreset]'s) stands higher than it
  /// was placed, as far as its type goes (see `maxBuildingLevels`); null: none.
  final int? extraLevels;

  /// What every unset field of every profile is.
  static const StartProfile standard = StartProfile(era: 1, cities: CityPreset.modern, resourcesPerExtraCity: 0.5);

  /// This profile where it says something, [base] where it does not.
  StartProfile over(StartProfile base) => StartProfile(
        era: era ?? base.era,
        // A profile that names a table by strength does not take the single preset of the base: the nearest profile that says how
        // the cities are built decides.
        cities: cities ?? (citiesByStrength != null ? null : base.cities),
        citiesByStrength: citiesByStrength ?? base.citiesByStrength,
        land: land ?? base.land,
        resourcesPerExtraCity: resourcesPerExtraCity ?? base.resourcesPerExtraCity,
        extraLevels: extraLevels ?? base.extraLevels,
      );

  int get eraOrFirst => era ?? standard.era!;

  /// How the start cities of a faction of [strength] are built up: [cities] if it is set, else the table by strength, else
  /// the standard.
  CityPreset cityPresetFor(int strength) => cities ?? citiesByStrength?.of(strength) ?? standard.cities!;
  double get perExtraCity => resourcesPerExtraCity ?? standard.resourcesPerExtraCity!;
}
