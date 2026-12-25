import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/allies.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/rank_widgets.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// Land with everyone at war, for an attack by hand.
GameState _field(List<Unit> units) {
  var map = TileMap(seed: 1);
  for (var x = -6; x <= 6; x++) {
    for (var y = -6; y <= 6; y++) {
      map = map.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass, hasBuilding: false));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
      map: map, units: units, playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');
}

Unit _unit(UnitType type, int x, {String owner = 'ai_player', int y = 0}) =>
    UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner);

void main() {
  /// Attacks [targets] tile (2, 0) with [attacker] and says whether the combat card tells the whole of it.
  bool toldBy(Unit attacker, List<Unit> targets) {
    final state = _field([attacker, ...targets]);
    final plan = TroopAttack.plan(state, [attacker], const Position(x: 2, y: 0));
    expect(plan.possible, isTrue);
    return plan.toldBy(Clash.between(state, plan.result, attacker.id)!);
  }

  test('the note after an attack is left out only when the card shows that very attack', () {
    final archer = _unit(UnitType.archer, 0, owner: 'player');
    expect(toldBy(archer, [_unit(UnitType.knight, 2)]), isTrue);
    expect(toldBy(archer, [_unit(UnitType.knight, 2), _unit(UnitType.archer, 2)]), isFalse);
    // Splash: the card may show the neighbour it also hit instead of the target.
    final launcher = _unit(UnitType.rocketLauncher, 0, owner: 'player');
    expect(toldBy(launcher, [_unit(UnitType.archer, 2, y: 1), _unit(UnitType.knight, 2)]), isFalse);
  });

  for (final size in const [Size(390, 844), Size(844, 390), Size(800, 330), Size(360, 640)]) {
    testWidgets('the notice keeps its title and stays small at ${size.width.toInt()}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppTexts.delegates,
          supportedLocales: AppTexts.locales,
          home: Scaffold(
              body: Center(
                  child: NoticeBanner(
                      leading: const RankMark(UnitRank.elite, size: 34),
                      title: 'Beförderungen',
                      text: 'Wissenschaftliche Methode, Eisenverarbeitung, Fortgeschrittene Landwirtschaft',
                      onClose: () {},
                      onShow: () {},
                      onReport: () {})))));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const ValueKey('noticeBanner'))).height, lessThanOrEqualTo(size.height * 0.45));
      expect(tester.renderObject<RenderParagraph>(find.text('Beförderungen')).didExceedMaxLines, isFalse);
      for (final key in ['noticeBannerShow', 'noticeBannerReport']) {
        expect(tester.getSize(find.byKey(ValueKey(key))).height, greaterThanOrEqualTo(48));
        // In sight and tappable, not scrolled away.
        expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 8));
    });
  }

  test('an ally of a campaign mission has a colour no enemy gets', () {
    Campaign.install();
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    final me = state.currentPlayerId;
    final allies = Allies.of(state, me);
    expect(allies, isNotEmpty);
    final colours = Allies.colours(state, me, const {});
    expect(colours[allies.first], Allies.shades.first);
    // The same map while nothing changed.
    expect(identical(colours, Allies.colours(state, me, const {})), isTrue);
    OwnerColors.assigned = colours;
    addTearDown(() => OwnerColors.assigned = const {});
    final others = [for (final p in state.playerManager.allPlayers) if (p.id != me) p.id];
    final owners = OwnerColors.of(others);
    for (final id in others.where((id) => !allies.contains(id))) {
      expect(Allies.shades, isNot(contains(owners.of(id, own: false))), reason: id);
    }
  });
}
