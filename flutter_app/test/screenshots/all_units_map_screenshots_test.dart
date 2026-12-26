// Every unit on the real game screen, once over land and once over water (docs/pr-screenshots/stealth-visible/).
@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart';

import 'shot_tools.dart';
import 'unit_bar_scene.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _name = String.fromEnvironment('SHOT_NAME', defaultValue: 'after');
const _centre = Position(x: 12, y: 12);
const _columns = 9, _rows = 7;

/// The units of [domains] in rows across the screen (x - y is the column, x + y the row).
VideoScene _scene(Set<UnitDomain> domains, {required bool sea}) {
  UnitDomain domain(UnitType t) => unitAt(t, 0, 0).spec.domain;
  // (the towers' stand-in units cannot be created)
  final all = [for (final t in UnitType.values) if (!t.name.toLowerCase().contains('tower')) t];
  // (the aircraft first)
  final types = [
    for (final t in all)
      if (domain(t) == UnitDomain.air) t,
    for (final t in all)
      if (domain(t) != UnitDomain.air && domains.contains(domain(t))) t,
  ];
  final units = <Unit>[];
  for (var i = 0; i < types.length && i < _columns * _rows; i++) {
    final d = -8 + 2 * (i % _columns), s = 12 + 4 * (i ~/ _columns);
    units.add(unitAt(types[i], (s + d) ~/ 2, (s - d) ~/ 2, id: types[i].name));
  }
  final map = testMap(tiles: [
    if (sea)
      for (var x = 0; x < 24; x++)
        for (var y = 0; y < 24; y++) water(x, y),
  ]);
  return VideoScene(world(map, units).copyWith(cameraPosition: _centre), _centre, _centre, _centre);
}

void main() {
  setUpAll(loadFonts);
  for (final (name, sea, domains) in const [
    ('land', false, {UnitDomain.air, UnitDomain.land}),
    ('water', true, {UnitDomain.air, UnitDomain.water}),
  ]) {
    testWidgets('all units over $name', (tester) async {
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final c = await openGame(tester, _scene(domains, sea: sea), size: const Size(1280, 1100), select: false, zoom: 1.0);
      // (a change of the state after the screen stands: only then it shows the whole world)
      c.read(gameStateProvider.notifier).loadGameState(c.read(gameStateProvider).copyWith(turn: 4));
      await settle(tester, frames: 8);
      // (and a new zoom step, so the kept picture of the ground is drawn again without the fog of the first frame)
      for (final step in const [1.15, 1.0]) {
        c.read(gameMapControllerProvider)!.setZoom?.call(1.0 * step);
        await settle(tester, frames: 12);
      }
      await shoot(tester, 'stealth-visible/$_name-all-$name');
    }, skip: !_enabled);
  }
}
