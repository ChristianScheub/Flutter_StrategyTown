// The 64 x 64 fixture world (concept D-39, `support/fixture_world.dart`): the committed
// files in `test/fixtures` hold the bytes the formula makes, and the world has what the
// later tests need (water of every kind, a mountain ridge, two region layers over the
// same land). From PR 2 on the real codec and loader run over these cells.
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'support/fixture_world.dart';

Uint8List _file(String name) => File('test/fixtures/$name').readAsBytesSync();

void main() {
  const cells = FixtureWorld.width * FixtureWorld.height;

  test('the committed files are the cells the formula makes', () {
    expect(_file('fixture64.regions_a.raw'), FixtureWorld.regionsA());
    expect(_file('fixture64.regions_b.raw'), FixtureWorld.regionsB());
    expect(_file('fixture64.relief.raw'), FixtureWorld.relief());
  });

  test('is 64 x 64 cells in every layer', () {
    expect((FixtureWorld.width, FixtureWorld.height), (64, 64));
    for (final layer in [FixtureWorld.regionsA(), FixtureWorld.regionsB(), FixtureWorld.relief()]) {
      expect(layer.length, cells);
    }
  });

  test('has sea round the land, free land between the regions and the regions of each layer', () {
    final a = FixtureWorld.regionsA(), b = FixtureWorld.regionsB();
    expect(a.first, FixtureWorld.sea);
    expect(a.last, FixtureWorld.sea);
    expect(a.toSet(), {FixtureWorld.sea, FixtureWorld.freeLand, for (var i = 0; i < FixtureWorld.layerA.length; i++) FixtureWorld.firstRegion + i});
    expect(b.toSet(), {FixtureWorld.sea, FixtureWorld.freeLand, for (var i = 0; i < FixtureWorld.layerB.length; i++) FixtureWorld.firstRegion + i});
  });

  test('has two layers over the same land: they differ only in how the land is divided', () {
    final a = FixtureWorld.regionsA(), b = FixtureWorld.regionsB();
    bool land(int id) => id != FixtureWorld.sea;
    for (var i = 0; i < cells; i++) {
      expect(land(a[i]), land(b[i]), reason: 'cell $i: sea is sea in both layers');
    }
    expect(a, isNot(equals(b)));
  });

  test('has a ridge, a river with a ford, and a lake, all on land', () {
    final relief = FixtureWorld.relief(), ids = FixtureWorld.regionsA();
    int count(bool Function(int) test) => relief.where(test).length;
    expect(count((b) => b & 1 != 0), greaterThan(30), reason: 'a mountain ridge');
    expect(count((b) => (b >> 1) & 3 == 1), greaterThan(30), reason: 'river tiles');
    expect(count((b) => (b >> 1) & 3 == 3), 2, reason: 'a ford of two tiles');
    expect(count((b) => (b >> 1) & 3 == 2), 25, reason: 'a lake of 5 x 5');
    for (var i = 0; i < cells; i++) {
      if (relief[i] != 0) expect(ids[i], isNot(FixtureWorld.sea), reason: 'cell $i has relief on the sea');
    }
  });
}
