import '../buildings/building.dart';
import 'stealth.dart';

/// The detection ranges of buildings (arsenal concept 6.3, "Detection sources"): the base range of a building per medium, which
/// `StealthRules` reads the way it reads `UnitSpec.detects` of a unit. The technologies of the owner add their `detectionBonus`
/// to every detector of the medium, and the signature of the target is subtracted (6.2.2 rule 3).
///
/// A harbour finds a submarine from 2 tiles at a signature of 2 (4 - 2), a lighthouse from 3, an airfield and a flak tower a stealth
/// aircraft of signature 3 from 2 tiles, a city centre an infiltrator of signature 2 from 2 tiles.
class Detectors {
  Detectors._();

  /// The base range per building type and medium (proposal, 6.3).
  static const Map<BuildingType, Map<StealthMedium, int>> buildings = {
    BuildingType.harbour: {StealthMedium.submerged: 4},
    BuildingType.lighthouse: {StealthMedium.submerged: 5},
    BuildingType.airfield: {StealthMedium.lowObservable: 5},
    BuildingType.flakTower: {StealthMedium.lowObservable: 5},
    BuildingType.cityCenter: {StealthMedium.infiltrator: 4},
  };

  /// The base range of a building of [type] for [medium] (0: it does not detect that medium).
  static int baseRange(BuildingType type, StealthMedium medium) => buildings[type]?[medium] ?? 0;
}
