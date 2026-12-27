import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

/// Aircraft live on a base (concept "Air force with home bases"): every mission starts with all of them on one of their
/// side's airfields or carriers, and no base over its seats.
void main() {
  test('every mission starts with its aircraft on a base that has the seats', () {
    Campaign.install();
    final off = <String>[];
    for (final scenario in [for (final chapter in Campaign.chapters) ...chapter.missions]) {
      if (scenario.start is! PlacedStart) continue;
      final state = ScenarioStart.build(scenario.resolve(const GameSetup()), worldSeed: 1).state;
      final based = <(String, Position)>{};
      for (final u in state.units.where(AirBases.isBased)) {
        if (!AirBases.hasBaseAt(state, u.ownerID, u.position)) {
          off.add('${scenario.id}: ${u.type.name} of ${u.ownerID} has no base');
        } else {
          based.add((u.ownerID, u.position));
        }
      }
      for (final (owner, at) in based) {
        final held = AirBases.aircraftAt(state, owner, at).length;
        final seats = AirBases.seatsAt(state, owner, at);
        if (held > seats) off.add('${scenario.id}: $held aircraft for $seats seats at ${at.x},${at.y}');
      }
    }
    expect(off, isEmpty);
  });
}
