// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/services/autopilot/research_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/research_settings.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  const landscape = Size(844, 390);
  const portrait = Size(390, 844);
  const desktop = Size(1440, 900);

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {Size size = landscape, double scale = 1.0, String? focus}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: TechTree3D(focus: focus),
      ),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  // The player stands in era III with 4 of its technologies, a rival (Rival 3, an ally) knows all of them.
  GameState third({bool library = true}) {
    final three = eraIds(3).where((t) => t != 'engineering').toList();
    var s = eraWorld(research: {
      'h': {...upToEra(2), ...three.take(4)},
      'c': upToEra(3),
    });
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'c', const Relation(DiplomaticStatus.alliance, since: 50)));
    if (!library) s = s.copyWith(buildings: [for (final b in s.buildings) if (!(b.ownerID == 'h' && b.type == BuildingType.library)) b]);
    return s;
  }

  testWidgets('the autopilot strip: off by default, a NEXT tag on the technology it takes next when on', (tester) async {
    final c = await open(tester, third(), size: desktop);
    expect(find.byKey(const ValueKey('techAutoStrip')), findsOneWidget);
    expect(find.text('Research autopilot is off'), findsOneWidget);
    expect(find.byKey(const ValueKey('nextTag')), findsNothing);
    c.read(researchAutopilotProvider).restore(const ResearchSettings(enabled: true));
    await tester.pumpAndSettle();
    expect(find.textContaining('Autopilot ·'), findsOneWidget);
    expect(find.byKey(const ValueKey('nextTag')), findsOneWidget);
    // the switch turns it off again
    await tester.tap(find.byKey(const ValueKey('techAutoSwitch')));
    await tester.pumpAndSettle();
    expect(c.read(researchAutopilotProvider).settings.enabled, isFalse);
    expect(find.byKey(const ValueKey('nextTag')), findsNothing);
  });

  testWidgets('a tab for every era of the table, and the planned first era as a locked tab', (tester) async {
    await open(tester, third(), size: desktop);
    final romans = [for (final e in EraRules.eras) e.roman];
    for (final roman in romans) {
      expect(find.byKey(ValueKey('eraTab-$roman')), findsWidgets, reason: roman);
    }
    expect(find.byKey(const ValueKey('plannedEra-0')), findsOneWidget);
    expect(find.byKey(ValueKey('plannedEra-${EraRules.romanOf(EraRules.eras.length + 1)}')), findsNothing,
        reason: 'no era is planned after the last one of the table');
    // It opens in the era of the recommended technology; a tap on an era's tab changes it.
    expect(find.text('III Gunpowder Age'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraTab-II')));
    await tester.pumpAndSettle();
    expect(find.text('II Middle Ages'), findsOneWidget);
    // A planned era cannot be opened.
    await tester.ensureVisible(find.byKey(const ValueKey('plannedEra-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plannedEra-0')));
    await tester.pumpAndSettle();
    expect(find.text('II Middle Ages'), findsOneWidget);
    // Every tab is at least a finger high.
    for (final k in ['eraTab-I', 'eraTab-II', 'eraTab-IV', 'eraTab-V', 'plannedEra-0']) {
      expect(tester.getSize(find.byKey(ValueKey(k))).height, greaterThanOrEqualTo(HudStyle.touch), reason: k);
    }
    expect(tester.getSize(find.byKey(const ValueKey('techFilter'))).shortestSide, greaterThanOrEqualTo(HudStyle.touch));
  });

  testWidgets('on a phone every era is in the era chooser, a finger high, and the arrows go to the neighbours', (tester) async {
    await open(tester, third(), size: portrait);
    expect(find.text('III Gunpowder Age'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraPicker')));
    await tester.pumpAndSettle();
    for (final e in EraRules.eras) {
      final row = find.byKey(ValueKey('eraTab-${e.roman}'));
      expect(row, findsOneWidget, reason: e.roman);
      await tester.ensureVisible(row);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(HudStyle.touch), reason: e.roman);
    }
    await tester.ensureVisible(find.byKey(const ValueKey('eraTab-II')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('eraTab-II')));
    await tester.pumpAndSettle();
    expect(find.text('II Middle Ages'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraNext')));
    await tester.pumpAndSettle();
    expect(find.text('III Gunpowder Age'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraPrev')));
    await tester.pumpAndSettle();
    expect(find.text('II Middle Ages'), findsOneWidget);
    for (final k in ['eraPrev', 'eraNext', 'eraPicker', 'techFilter', 'goalRow', 'searchButton', 'techAutoSwitch', 'uniRow']) {
      expect(tester.getSize(find.byKey(ValueKey(k))).shortestSide, greaterThanOrEqualTo(HudStyle.touch), reason: k);
    }
  });

  testWidgets('on a phone the gate line counts against what opens the next era and names its key', (tester) async {
    await open(tester, third(), size: portrait);
    final need = (eraIds(3).length * TechTree.eraProgress).ceil();
    expect(find.text('4 of $need to open IV · key: Engineering'), findsOneWidget);
    expect(find.byKey(const ValueKey('eraGateMeter')), findsOneWidget);
  });

  testWidgets('the gate meter shows the share against 60% and the key technology', (tester) async {
    await open(tester, third(), size: desktop);
    expect(find.text('Gate to IV'), findsOneWidget);
    expect(find.text('${(4 * 100 / eraIds(3).length).round()} % of 60 %'), findsOneWidget);
    expect(find.text('Engineering: locked'), findsOneWidget);
    expect(find.byKey(const ValueKey('eraGateMeter')), findsOneWidget);
    // The last era of the table has no gate: nothing follows it.
    final last = find.byKey(ValueKey('eraTab-${EraRules.eras.last.roman}'));
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(find.textContaining('No gate: the last era'), findsOneWidget);
  });

  testWidgets('the filters dim what they do not show', (tester) async {
    await open(tester, third(), size: desktop);
    double opacityOf(String id) =>
        tester.widget<Opacity>(find.descendant(of: find.byKey(ValueKey('tech-$id')), matching: find.byType(Opacity))).opacity;
    expect(opacityOf('forestry'), 1, reason: 'all');
    await tester.tap(find.byKey(const ValueKey('techFilter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-military')));
    await tester.pumpAndSettle();
    expect(opacityOf('forestry'), lessThan(0.5), reason: 'an economy technology under Military');
    expect(opacityOf('gunpowder'), 1);
    await tester.tap(find.byKey(const ValueKey('techFilter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-economy')));
    await tester.pumpAndSettle();
    expect(opacityOf('forestry'), 1);
    expect(opacityOf('gunpowder'), lessThan(0.5));
    await tester.tap(find.byKey(const ValueKey('techFilter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-available')));
    await tester.pumpAndSettle();
    final s = third();
    for (final t in TechTree.standard.technologies.where((t) => t.era == 3)) {
      final open = TechTree3D.statusOf(s, 'h', t) == TechStatus.available;
      expect(opacityOf(t.id), open ? 1 : lessThan(0.5), reason: t.id);
    }
  });

  testWidgets('cards say what they are: researched, open with the catch-up time, locked with what they need', (tester) async {
    final s = third();
    await open(tester, s, size: desktop);
    String sub(String id) => tester
        .widgetList<Text>(find.descendant(of: find.byKey(ValueKey('tech-$id')), matching: find.byType(Text)))
        .map((t) => t.data)
        .join('|');
    final done = eraIds(3).firstWhere((id) => s.researchOf('h').completed.contains(id));
    expect(sub(done), contains('Researched'));
    final openTech = TechTree.standard.technologies
        .firstWhere((t) => t.era == 3 && TechTree3D.statusOf(s, 'h', t) == TechStatus.available && t.id != EraView.recommended(s, 'h'));
    final time = EraView.timeOf(s, 'h', openTech);
    expect(time.catchUp, CatchUp.ally);
    expect(sub(openTech.id), contains('${time.base} → ${time.now} R'));
    final locked = TechTree.standard.technologies.firstWhere((t) => t.era == 3 && TechTree3D.statusOf(s, 'h', t) == TechStatus.locked);
    expect(sub(locked.id), contains(TechTree.standard.byId(locked.requires.first)!.name));
    expect(find.byKey(const ValueKey('recommendedStar')), findsOneWidget, reason: 'one star');
  });

  testWidgets('only the lines of the selected technology are drawn', (tester) async {
    final s = third();
    await open(tester, s, size: desktop);
    String? focus() {
      final paints = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).where((p) => p.painter.runtimeType.toString() == '_Lines');
      return (paints.single.painter as dynamic).focus as String?;
    }

    // The star is preselected.
    expect(focus(), EraView.recommended(s, 'h'));
    await tester.tap(find.byKey(const ValueKey('tech-gunpowder')));
    await tester.pumpAndSettle();
    expect(focus(), 'gunpowder');
    // A second tap clears the selection and the lines.
    await tester.tap(find.byKey(const ValueKey('tech-gunpowder')));
    await tester.pumpAndSettle();
    expect(focus(), isNull);
  });

  testWidgets('phone held sideways: the tree on the left, the rest on the right, research starts from a card', (tester) async {
    final s = third();
    final c = await open(tester, s);
    final side = find.byKey(const ValueKey('techSide'));
    expect(side, findsOneWidget);
    expect(find.byKey(const ValueKey('techSheet')), findsNothing);
    expect(tester.getSize(side).width, inInclusiveRange(270, 340));
    final star = EraView.recommended(s, 'h')!;
    final card = find.byKey(ValueKey('tech-$star'));
    expect(tester.getRect(card).right, lessThanOrEqualTo(tester.getRect(side).left), reason: 'the tree is left of the column');
    for (final k in ['eraPrev', 'eraNext', 'eraPicker', 'searchButton', 'techAutoSwitch']) {
      expect(find.descendant(of: side, matching: find.byKey(ValueKey(k))), findsOneWidget, reason: k);
      expect(tester.getRect(find.byKey(ValueKey(k))).bottom, lessThanOrEqualTo(landscape.height), reason: k);
    }
    final start = find.byKey(ValueKey('research-$star'));
    expect(tester.getSize(start).height, greaterThanOrEqualTo(HudStyle.touch));
    // The details keep their button in view even if the text above scrolls.
    await tester.tap(find.descendant(of: card, matching: find.text(TechTree.standard.byId(star)!.name)));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('techName'))).data, TechTree.standard.byId(star)!.name);
    final sheetStart = find.byKey(const ValueKey('techStart'));
    expect(tester.getSize(sheetStart).height, greaterThanOrEqualTo(HudStyle.touch));
    expect(tester.getRect(sheetStart).bottom, lessThanOrEqualTo(landscape.height));
    await tester.tap(find.byKey(const ValueKey('techClose')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('techSheet')), findsNothing);
    await tester.tap(start);
    await tester.pumpAndSettle();
    final active = c.read(gameStateProvider).researchOf('h').active.values.map((a) => a.techId);
    expect(active, contains(star));
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('portrait: the details are a sheet at the bottom with Start in it', (tester) async {
    final s = third();
    await open(tester, s, size: portrait);
    expect(find.byKey(const ValueKey('techSheet')), findsNothing, reason: 'it opens on the list');
    final star = TechTree.standard.byId(EraView.recommended(s, 'h')!)!;
    await tester.tap(find.descendant(of: find.byKey(ValueKey('tech-${star.id}')), matching: find.text(star.name)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('techSheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('techSide')), findsNothing);
    final sheet = tester.getRect(find.byKey(const ValueKey('techSheet')));
    expect(sheet.bottom, greaterThan(portrait.height - 16));
    expect(sheet.height, lessThanOrEqualTo(portrait.height * 0.88 + 1));
    expect(find.byKey(const ValueKey('techStart')), findsOneWidget);
    // A tap beside it closes the sheet.
    await tester.tapAt(const Offset(200, 30));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('techSheet')), findsNothing);
  });

  testWidgets('without a library nothing can be started and the reason is said', (tester) async {
    final s = third(library: false);
    await open(tester, s, size: portrait);
    expect(find.byKey(const ValueKey('noLibraryBanner')), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is FilledButton && w.key.toString().contains('research-')), findsNothing);
    final open3 = TechTree.standard.technologies.firstWhere((t) => t.era == 3 && TechTree3D.statusOf(s, 'h', t) == TechStatus.available);
    await tester.tap(find.descendant(of: find.byKey(ValueKey('tech-${open3.id}')), matching: find.text(open3.name)));
    await tester.pumpAndSettle();
    expect(find.text('Build a library first.'), findsOneWidget);
    final start = find.byKey(const ValueKey('techStart'));
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
  });

  testWidgets('the banner and the blocker name what is missing: library and university, or the library alone', (tester) async {
    GameState without(Set<BuildingType> gone) {
      final s = third();
      return s.copyWith(buildings: [for (final b in s.buildings) if (!(b.ownerID == 'h' && gone.contains(b.type))) b]);
    }

    String banner() => tester
        .widget<Text>(find.descendant(of: find.byKey(const ValueKey('noLibraryBanner')), matching: find.textContaining('architect')))
        .textSpan!
        .toPlainText();
    for (final size in [portrait, landscape, desktop]) {
      for (final (gone, names, blocker) in [
        ({BuildingType.library, BuildingType.university}, 'Build a Library and a University', 'Build a library and a university first.'),
        ({BuildingType.library}, 'Build a Library', 'Build a library first.'),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final s = without(gone);
        await open(tester, s, size: size);
        expect(banner(), '$names with an architect to start research', reason: '$size $gone');
        final tech = TechTree.standard.technologies.firstWhere((t) => t.era == 3 && TechTree3D.statusOf(s, 'h', t) == TechStatus.available);
        // Again, with the details of that technology open.
        await tester.pumpWidget(const SizedBox.shrink());
        await open(tester, s, size: size, focus: tech.id);
        expect(find.text(blocker), findsOneWidget, reason: '$size $gone');
      }
    }
  });

  testWidgets('the longer banner is whole on a small phone with large text, and the controls stay in reach', (tester) async {
    final s = third();
    final bare = s.copyWith(
        buildings: [for (final b in s.buildings) if (!(b.ownerID == 'h' && (b.type == BuildingType.library || b.type == BuildingType.university))) b]);
    for (final (size, scale) in [(const Size(360, 640), 1.3), (const Size(844, 390), 1.0)]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, bare, size: size, scale: scale);
      expect(tester.takeException(), isNull);
      final text = find.descendant(
          of: find.descendant(of: find.byKey(const ValueKey('noLibraryBanner')), matching: find.textContaining('architect')),
          matching: find.byType(RichText));
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(paragraph.didExceedMaxLines, isFalse);
      // A low window scrolls what does not fit beside the tree.
      for (final k in ['noLibraryBanner', 'searchButton', 'techAutoSwitch']) {
        await tester.ensureVisible(find.byKey(ValueKey(k)));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(ValueKey(k))).bottom, lessThanOrEqualTo(size.height), reason: '$size $k');
      }
      await tester.ensureVisible(find.text('Set a goal'));
      await tester.pumpAndSettle();
      expect(find.text('Set a goal').hitTestable(), findsOneWidget, reason: '$size');
    }
  });

  testWidgets('a technology a rival knows says what catching up saves, and who knows it', (tester) async {
    final s = third();
    final id = EraView.recommended(s, 'h')!;
    await open(tester, s, focus: id, size: desktop);
    expect(find.byKey(const ValueKey('catchUpChip')), findsOneWidget);
    expect(find.textContaining('ally: −50%'), findsOneWidget);
    expect(find.textContaining('Rival 3 knows it'), findsOneWidget);
  });

  // The last era of the table, the Digital Age: a tab like the others, a gate from the era before it, no gate of its own.
  group('the last era (the Digital Age)', () {
    final last = EraRules.eras.last;
    final lastIds = eraIds(last.number);

    /// 'h' has everything of the eras before the last one: the last era is open and its first technology is the star.
    GameState lastOpen() => eraWorld(research: {'h': upToEra(last.number - 1)});

    testWidgets('AGI cards collapse chapter prerequisites and respect the victory option', (tester) async {
      await open(tester, lastOpen(), focus: 'agi_1', size: desktop);
      await tester.pumpAndSettle();
      expect(find.text('Requires the whole of era VI'), findsOneWidget);
      expect(find.text('1 × chapter'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, lastOpen().copyWith(researchVictory: false), focus: 'agi_2', size: desktop);
      await tester.pumpAndSettle();
      expect(find.textContaining('does not end this game'), findsOneWidget);
    });

    testWidgets('it opens in the last era with its technologies as cards, and the gate meter is gone', (tester) async {
      final s = lastOpen();
      expect(EraRules.eraOf(s, 'h'), last.number);
      await open(tester, s, size: desktop);
      expect(find.text('${last.roman} ${last.name}'), findsOneWidget);
      for (final id in lastIds) {
        expect(find.byKey(ValueKey('tech-$id')), findsOneWidget, reason: id);
      }
      expect(find.textContaining('No gate: the last era'), findsOneWidget);
      expect(find.byKey(const ValueKey('eraGateMeter')), findsNothing);
      expect(find.byKey(const ValueKey('recommendedStar')), findsOneWidget);
    });

    testWidgets('the era before it has a gate to it: the share against 60 % and its key technology', (tester) async {
      final before = EraRules.eras[EraRules.eras.length - 2];
      final key = TechTree.eraKeys[before.number]!;
      final ids = eraIds(before.number);
      // The key technology and one short of the share that opens the last era.
      final need = (ids.length * TechTree.eraProgress).ceil();
      final some = ids.where((id) => id != key).take(need - 2).toSet();
      final s = eraWorld(research: {'h': {...upToEra(before.number - 1), key, ...some}});
      await open(tester, s, size: desktop);
      await tester.tap(find.byKey(ValueKey('eraTab-${before.roman}')));
      await tester.pumpAndSettle();
      expect(find.text('Gate to ${last.roman}'), findsOneWidget);
      expect(find.byKey(const ValueKey('eraGateMeter')), findsOneWidget);
      expect(find.text('${((some.length + 1) * 100 / ids.length).round()} % of 60 %'), findsOneWidget);
      expect(find.text('${TechTree.standard.byId(key)!.name}: done'), findsOneWidget);
    });

    testWidgets('a tab for the last era says how much of it is researched', (tester) async {
      final s = eraWorld(research: {'h': {...upToEra(last.number - 1), lastIds.first}});
      await open(tester, s, size: desktop);
      final tab = find.byKey(ValueKey('eraTab-${last.roman}'));
      expect(tab, findsOneWidget);
      final label = '${last.name}, 1 of ${lastIds.length} researched';
      expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label), findsOneWidget);
    });
  });

  for (final (name, size) in [('landscape', landscape), ('portrait', portrait), ('narrow', const Size(360, 740))]) {
    testWidgets('at text scale 1.3 nothing overflows ($name)', (tester) async {
      final s = third();
      await open(tester, s, size: size, scale: 1.3);
      expect(tester.takeException(), isNull);
      final star = TechTree.standard.byId(EraView.recommended(s, 'h')!)!;
      await tester.tap(find.descendant(of: find.byKey(ValueKey('tech-${star.id}')), matching: find.text(star.name)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The button is still there and in view.
      final start = find.byKey(const ValueKey('techStart'));
      expect(start, findsOneWidget);
      expect(tester.getRect(start).bottom, lessThanOrEqualTo(size.height));
    });
  }
}
