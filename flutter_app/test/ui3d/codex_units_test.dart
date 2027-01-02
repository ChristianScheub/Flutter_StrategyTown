// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

const _phone = Size(390, 844), _desk = Size(1440, 900);

void main() {
  Future<void> pumpPage(WidgetTester tester, Size size, UnitType type) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: CodexWindow(key: ValueKey('$size $type'), state: eraWorld(), initial: CodexRef.unit(type))));
    await tester.pumpAndSettle();
  }

  Finder page(CodexRef ref) => find.byKey(ValueKey('codex-page-$ref'));
  Finder inPage(UnitType type, Finder what) => find.descendant(of: page(CodexRef.unit(type)), matching: what);

  Future<void> follow(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  for (final size in [_phone, _desk]) {
    testWidgets('a siege gun shows its values, price and matchups at ${size.width}', (tester) async {
      await pumpPage(tester, size, UnitType.cannon);
      final combat = UnitProfile.of(UnitType.cannon);
      expect(inPage(UnitType.cannon, find.text('${combat.attack}')), findsOneWidget);
      expect(inPage(UnitType.cannon, find.text('×${UnitSpecs.of(UnitType.cannon).buildingDamage} against buildings')),
          findsOneWidget);
      expect(inPage(UnitType.cannon, find.text('Strong against')), findsOneWidget);
      expect(inPage(UnitType.cannon, find.text('Upgrade to Howitzer')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the links lead to the upgrade, the research and the building', (tester) async {
    await pumpPage(tester, _phone, UnitType.cannon);
    await follow(tester, 'codex-upgrade-howitzer');
    expect(page(CodexRef.unit(UnitType.howitzer)), findsOneWidget);

    await follow(tester, 'codex-link-${UnitCatalog.unlockerOf(UnitType.howitzer)!.id}');
    expect(page(CodexRef.tech(UnitCatalog.unlockerOf(UnitType.howitzer)!.id)), findsOneWidget);

    await pumpPage(tester, _desk, UnitType.cannon);
    await follow(tester, 'codex-link-barracks');
    expect(page(CodexRef.building(BuildingType.barracks)), findsOneWidget);
  });

  for (final size in [const Size(360, 640), _desk]) {
    testWidgets('the musketeer names what becomes it, and each of them shows its own way at ${size.width}', (tester) async {
      await pumpPage(tester, size, UnitType.musketeer);
      expect(inPage(UnitType.musketeer, find.text('Upgraded from')), findsOneWidget);
      for (final t in UnitProfile.of(UnitType.musketeer).predecessors) {
        expect(tester.getSize(find.byKey(ValueKey('codex-from-${t.name}'))).height, greaterThanOrEqualTo(HudStyle.touch));
      }
      await follow(tester, 'codex-from-archer');
      expect(page(CodexRef.unit(UnitType.archer)), findsOneWidget);
      expect(inPage(UnitType.archer, find.byKey(const ValueKey('codex-upgrade-musketeer'))), findsOneWidget);
      expect(inPage(UnitType.archer, find.text('Upgraded from')), findsNothing);
      // The longest line goes on in a second row.
      await pumpPage(tester, size, UnitType.antiTankGun);
      expect(tester.takeException(), isNull);
      await pumpPage(tester, size, UnitType.airship);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a knight names the barracks level it needs', (tester) async {
    await pumpPage(tester, _phone, UnitType.knight);
    expect(inPage(UnitType.knight, find.textContaining('Barracks level 3')), findsOneWidget);
  });

  testWidgets('the architect lists what it builds, a settler has no weapon', (tester) async {
    await pumpPage(tester, _phone, UnitType.architect);
    expect(inPage(UnitType.architect, find.byKey(const ValueKey('codex-link-wall'))), findsOneWidget);
    await pumpPage(tester, _phone, UnitType.settler);
    expect(inPage(UnitType.settler, find.text('Attack')), findsNothing);
    expect(inPage(UnitType.settler, find.text('Matchups')), findsNothing);
    expect(inPage(UnitType.settler, find.text('Founds cities')), findsOneWidget);
  });

  testWidgets('beside the base values stands what its upkeep comes down to for the player, where it differs', (tester) async {
    Future<void> show(GameState? state, UnitType type) async {
      await tester.pumpWidget(MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: CodexWindow(key: UniqueKey(), state: state, initial: CodexRef.unit(type))));
      await tester.pumpAndSettle();
    }

    final line = find.textContaining('For you: ');
    await show(null, UnitType.cannon);
    expect(line, findsNothing);
    await show(eraWorld(research: const {'h': {}}), UnitType.cannon);
    expect(line, findsNothing);
    expect(UnitSpecs.of(UnitType.cannon).upkeep, 4);
    await show(eraWorld(research: const {'h': {'granaries'}}), UnitType.cannon);
    expect(find.text('For you: 3.6 food per round'), findsOneWidget);
    // What a rival knows is not the player's.
    await show(eraWorld(research: const {'h': {}, 'a': {'granaries'}}), UnitType.cannon);
    expect(line, findsNothing);
  });
}
