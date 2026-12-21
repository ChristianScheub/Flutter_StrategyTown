// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/foreign_card_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

/// What the HUD reads of the units of other players is what the player's side has found (arsenal concept 6.2.2 rule 7, PR 2.2): the standing
/// list (`Stats3D._standing`), the card of a tile (`ForeignCard3D.objectsAt`) and the question of a war (`Diplomacy3D.fightersOf` on the
/// perception) leave a concealed submarine out, and elimination stays the real one (a player whose only unit is hidden is still in).
void main() {
  Future<void> open(WidgetTester tester, GameState state) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(child: TextButton(onPressed: () => Stats3D.show(context), child: const Text('open'))),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// [eraWorld] with water under the whole field and a submarine of 'a' two tiles from its soldiers, far from everybody else.
  GameState worldWithSubmarine({bool exposed = false, bool detector = false}) {
    var map = TileMap();
    for (var x = 195; x <= 215; x++) {
      for (var y = 85; y <= 95; y++) {
        map = map.withTile(Tile(position: pos(x, y), type: TileType.water));
      }
    }
    final sub = UnitFactory.createUnit(UnitType.submarine, pos(205, 90), ownerID: 'a');
    var s = eraWorld().copyWith(
      map: map,
      units: [...eraWorld().units, sub, if (detector) UnitFactory.createUnit(UnitType.destroyer, pos(205, 87), ownerID: 'h')],
    );
    if (exposed) s = StealthRules.expose(s, [sub.id]);
    return s;
  }

  testWidgets('the standing of a rival counts a concealed submarine only when the player\'s side has found it', (tester) async {
    await open(tester, worldWithSubmarine());
    final hidden = tester.widget<Text>(find.byKey(const ValueKey('standing-a'))).data!;
    expect(hidden, contains('3 units (3 fighters)'), reason: 'the three soldiers, not the submarine');
    await open(tester, worldWithSubmarine(detector: true));
    expect(tester.widget<Text>(find.byKey(const ValueKey('standing-a'))).data!, contains('4 units (4 fighters)'));
    await open(tester, worldWithSubmarine(exposed: true));
    expect(tester.widget<Text>(find.byKey(const ValueKey('standing-a'))).data!, contains('4 units (4 fighters)'));
  });

  test('the card of a tile lists a concealed unit of another player only when it is found or exposed', () {
    final at = pos(205, 90);
    final s = worldWithSubmarine();
    expect(ForeignCard3D.objectsAt(s, at), isEmpty, reason: 'a player cannot see what its side has not found');
    final exposed = worldWithSubmarine(exposed: true);
    expect(ForeignCard3D.objectsAt(exposed, at)['a'], hasLength(1));
    expect(ForeignCard3D.objectsAt(worldWithSubmarine(detector: true), at)['a'], hasLength(1));
  });

  test('the war question reads the perception: the fighters of a rival do not include a concealed submarine', () {
    final s = worldWithSubmarine().copyWith(fogOfWar: false);
    final seen = Perception.of(s, 'h');
    expect(seen.units.where((u) => u.ownerID == 'a'), hasLength(3));
    expect(s.units.where((u) => u.ownerID == 'a'), hasLength(4));
  });
}
