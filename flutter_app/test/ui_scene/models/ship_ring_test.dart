// The rings of a ship lie on the water, not on the sea bed under it.
import 'package:flutter_city_frontend/ui_scene/look/look_preset.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/objects_plan.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_height.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const water = TerrainHeight.waterLevel, bed = -0.6;

  /// The height the owner's ring of a unit ends up at, as the layer puts it together.
  double ringAt({required bool afloat, required bool naval, int count = 1, bool air = false}) {
    final y = afloat ? water : bed;
    final ring = teamRing(air: air, modelled: true, slot: (0, count), naval: naval);
    return ring.lift +
        (count > 4
            ? crowdRingBase(afloat: afloat, ground: bed)
            : ringBase(air: air, afloat: afloat, unitY: y, ground: bed));
  }

  test('one ship, several on a tile and a crowd have their ring on the water', () {
    for (final count in [1, 3, 8]) {
      expect(ringAt(afloat: true, naval: true, count: count), water + shipRingLift, reason: '$count ships');
    }
  });

  test('land units and swimmers are as before', () {
    expect(ringAt(afloat: false, naval: false), bed + 0.02);
    expect(ringAt(afloat: false, naval: false, count: 8), bed + 0.02);
    expect(ringAt(afloat: true, naval: false), water + 0.02);
    expect(ringAt(afloat: true, naval: false, count: 8), water + 0.02);
    expect(selectionLift(naval: false), 0.03);
  });

  test('a ship on ground above the water (a dam) keeps its ring on it', () {
    expect(crowdRingBase(afloat: true, ground: 0.2), 0.2);
  });

  test('both rings of a ship are above the highest wave, the selection ring over the owner ring', () {
    // (the dark rim of the owner's ring lies 0.006 under it)
    for (final preset in const [LookPreset.day]) {
      expect(shipRingLift - 0.006, greaterThan(preset.water.waveAmplitude));
    }
    expect(selectionLift(naval: true), greaterThan(shipRingLift));
  });
}
