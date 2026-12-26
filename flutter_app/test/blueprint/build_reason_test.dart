import 'package:flutter_city_frontend/services/auto_harvest/send_build.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'blueprint_test.dart' show city, cityWorld, me;

/// The reasons a full or far city gives, per case.
void main() {
  const inCity = Position(x: 11, y: 11);
  const other = Position(x: 20, y: 20);

  /// The world with the city at [level]; [capitalElsewhere]: another city is the capital already.
  GameState at(int level, {bool capitalElsewhere = false}) {
    final s = cityWorld();
    return s.copyWith(buildings: [
      for (final b in s.buildings)
        if (b.position == city) (b as CityCenter).copyWith(level: level) else b,
      if (capitalElsewhere) Building.create(BuildingType.cityCenter, other, ownerID: me).copyWith(level: CityArea.capitalLevel),
    ]);
  }

  String why(GameState s, BuildingType type) => SendBuild.failureText(s, inCity, ActionError.cityLimit, type: type);

  const upgrade = 'the city is full (upgrade it)';
  const full = 'the city already has as many of these as it can';
  const noRoom = 'the city has no room for another landmark';
  const monument = BuildingType.lighthouse;

  test('a university: upgrading helps only while a level brings another place', () {
    expect(why(at(1), BuildingType.university), upgrade);
    expect(why(at(3), BuildingType.university), full);
  });

  test('a missile silo: no level brings more', () {
    expect(why(at(1), BuildingType.missileSilo), full);
  });

  test('a landmark: upgrading helps up to the capital, and only where the city may become it', () {
    expect(why(at(5), monument), upgrade);
    expect(why(at(CityArea.capitalLevel), monument), noRoom);
    expect(why(at(5, capitalElsewhere: true), monument), noRoom);
  });

  test('a harbour may stand right next to a city tile too', () {
    expect(SendBuild.failureText(at(1), other, ActionError.notInCityArea, type: BuildingType.harbour),
        'it only stands on or right next to your city tiles');
    expect(SendBuild.failureText(at(1), other, ActionError.notInCityArea, type: BuildingType.library),
        'it only stands on your city tiles');
  });
}
