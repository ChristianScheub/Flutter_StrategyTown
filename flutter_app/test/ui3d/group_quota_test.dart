// The boats of the townspeople and the supply ships go by their names, the goals count them, and the player is told
// before and after what losing them costs.
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/group_quota.dart';
import 'package:flutter_city_frontend/ui3d/hud/mission_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/utils/unit_names.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  setUpAll(Campaign.install);

  GameState start(String id) => ScenarioStart.build(Campaign.byId(id)!.resolve(const GameSetup()), worldSeed: 1).state;
  ObjectiveView viewOf(GameState s) => ObjectiveView(s, s.scenario!.objectives!, s.turn);
  List<Unit> group(GameState s, String tag) =>
      [for (final u in s.units) if (s.scenario!.objectives!.tags[tag]!.contains(u.id)) u];
  // Without [n] units of the group [tag].
  GameState sunk(GameState s, String tag, int n) {
    final gone = {for (final u in group(s, tag).take(n)) u.id};
    return s.copyWith(units: [for (final u in s.units) if (!gone.contains(u.id)) u]);
  }

  GameState inStage(GameState s, String stage) =>
      s.copyWith(scenario: s.scenario!.withObjectives(s.scenario!.objectives!.copyWith(stage: stage)));

  test('the boats a mission counts go by their names', () {
    for (final (id, tag, one, several) in [
      ('varga_10', 'people', 'Townspeople boat', 'Townspeople boats'),
      ('varga_04', 'supply', 'Supply ship', 'Supply ships'),
      ('varga_07', 'supply', 'Supply ship', 'Supply ships'),
    ]) {
      final s = start(id);
      final boats = group(s, tag);
      expect(unitNameIn(null, s, boats.first), one, reason: id);
      expect(nameOfUnits(null, s, UnitType.fishingBoat, boats, count: boats.length), several, reason: id);
    }
  });

  test('the count takes its numbers from the rule', () {
    final s = inStage(start('varga_10'), 'corridor');
    final defeat = ObjectiveLibrary.of('varga_10').defeat.first as Not;
    final q = GroupQuota.of(viewOf(s)).single;
    expect((q.left, q.min, q.need, q.there, q.lastOne), (8, (defeat.of as GroupLeft).min, 6, 0, false));
    final fewer = GroupQuota.of(viewOf(sunk(s, 'people', 2))).single;
    expect((fewer.left, fewer.lastOne), (6, true));
    // No goal of the first part asks for them in an area.
    expect(GroupQuota.of(viewOf(start('varga_10'))).single.need, isNull);
    expect(GroupQuota.of(viewOf(start('varga_04'))).single.min, 2);
    expect(GroupQuota.of(viewOf(start('varga_07'))).single.min, 3);
  });

  test('a card comes once no further one may be lost, but not in a great battle', () {
    final s = start('varga_07');
    final card = missionNotices('varga_07').singleWhere((n) => quotaOfNotice(n) == 'supply');
    expect(card.when.holds(viewOf(s)), isFalse);
    expect(card.when.holds(viewOf(sunk(s, 'supply', 1))), isTrue);
    expect(card.when.holds(viewOf(sunk(s, 'supply', 2))), isFalse);
    expect(missionNotices('varga_10').where((n) => quotaOfNotice(n) != null), isEmpty);
  });

  test('losing the boats is told with their name', () {
    var s = sunk(start('varga_10'), 'people', 3);
    for (var i = 0; i < 3 && !s.isGameOver; i++) {
      s = TurnService.finishRound(s);
    }
    expect(s.isGameOver, isTrue);
    expect(GameEndData.of(s).why, contains('You lost because:\nFewer than 6 townspeople boats are left'));
  });

  test('the round report names a sunk boat', () {
    final s = start('varga_10');
    final report = RoundReport.between(s, sunk(s, 'people', 1), s.currentPlayerId);
    expect(report.entries.map((e) => e.text), contains(contains('1 Townspeople boat ·')));
  });

  testWidgets('the goals show the count, and a tap shows one boat after the other', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = inStage(start('varga_10'), 'corridor');
    final seen = <Position>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Align(alignment: Alignment.topLeft, child: MissionPanel(state: s, onLookAt: seen.add)))));
    // Folded, as a phone starts.
    expect(find.textContaining('Townspeople boats: 8 (min. 6) · At the goal: 0/6'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('quota-people')));
    await tester.tap(find.byKey(const ValueKey('quota-people')));
    final boats = group(s, 'people');
    expect(seen, [boats[0].position, boats[1].position]);
    expect(tester.getSize(find.byKey(const ValueKey('quota-people'))).height, greaterThanOrEqualTo(48));

    await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Townspeople boats: 8 (min. 6)\nAt the goal: 0/6'), findsOneWidget);
    expect(find.text('Move the townspeople boats to the “Safety” sign. They do not sail on their own.'), findsOneWidget);
  });
}
