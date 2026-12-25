import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/allies.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/rank_widgets.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  for (final size in const [Size(390, 844), Size(844, 390)]) {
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
                      text: 'Bogenschütze ist jetzt Veteran, Soldatentrupp ist jetzt Elite',
                      onClose: () {},
                      onShow: () {},
                      onReport: () {})))));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const ValueKey('noticeBanner'))).height, lessThanOrEqualTo(size.height * 0.45));
      expect(tester.renderObject<RenderParagraph>(find.text('Beförderungen')).didExceedMaxLines, isFalse);
      for (final key in ['noticeBannerShow', 'noticeBannerReport']) {
        expect(tester.getSize(find.byKey(ValueKey(key))).height, greaterThanOrEqualTo(48));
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
