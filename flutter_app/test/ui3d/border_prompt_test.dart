// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/border_prompt.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';
const rival = 'ai_player';

/// Grass; a city of the rival at (10, 0) (its land reaches x 5 to 15), at peace with the player.
GameState world(List<Unit> units, {DiplomaticStatus status = DiplomaticStatus.peace, int turn = 20}) {
  var map = TileMap(seed: 1).withTiles([
    for (var x = -20; x <= 20; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: TileType.grass),
  ]);
  var s = GameState.empty().copyWith(
    map: map,
    units: units,
    buildings: [Building.create(BuildingType.cityCenter, pos(10, 0), ownerID: rival)],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: turn,
  );
  return s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(status, since: 1)));
}

Unit soldier(int x, int y) => UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: me);

Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  setUp(() => GameRng.seed(1));

  group('who the way needs a war with', () {
    test('the owner of the land in the way, when the unit gets there this round at war', () {
      final u = soldier(4, 0);
      final s = world([u]);
      expect(BorderPrompt.owners(s, u, pos(6, 0)), {rival});
    });

    test('nobody for a free way, a target out of reach, a pact, or a unit of another player', () {
      final u = soldier(4, 0);
      expect(BorderPrompt.owners(world([u]), u, pos(2, 0)), isEmpty, reason: 'free land');
      expect(BorderPrompt.owners(world([u]), u, pos(13, 0)), isEmpty, reason: 'too far for this round even at war');
      expect(BorderPrompt.owners(world([u], status: DiplomaticStatus.pact), u, pos(6, 0)), isEmpty);
      final theirs = UnitFactory.createUnit(UnitType.soldierTroop, pos(4, 0), ownerID: rival);
      expect(BorderPrompt.owners(world([theirs]), theirs, pos(6, 0)), isEmpty, reason: 'the current player is the player');
    });
  });

  group('the question', () {
    test('names the owners, in the plural for two, and a treaty that would be broken', () {
      final s = world([soldier(4, 0)]);
      final text = BorderPrompt.question(s, {rival}, 1);
      expect(text, contains('AI Opponent'));
      expect(text, contains('war'));
      expect(text, isNot(contains('treaty')));
      expect(BorderPrompt.question(s, {rival}, 5), contains('these 5 units'));
      final fresh = s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(DiplomaticStatus.peace, since: 15, lockUntil: 17)));
      expect(BorderPrompt.question(fresh, {rival}, 1), contains('breaks your recent peace treaty'));
    });

    testWidgets('yes declares war, no leaves the peace', (tester) async {
      final s = world([soldier(4, 0)]);
      bool? answer;
      await tester.pumpWidget(host(Builder(
        builder: (context) => TextButton(
            onPressed: () async => answer = await BorderPrompt.ask(context, s, {rival}),
            child: const Text('ask')),
      )));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('borderPrompt')), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('borderPromptWar')));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });
  });

  test('declare sends one DeclareWar for each owner; the move that follows is then accepted', () {
    var s = world([soldier(4, 0)]);
    final unit = s.units.single;
    expect(executeCommand(s, MoveUnit(me, unit.id, pos(6, 0))).error, ActionError.borderClosed);
    final sent = <GameCommand>[];
    final declared = BorderPrompt.declare(me, {rival}, (c) {
      sent.add(c);
      final r = executeCommand(s, c);
      if (r.ok) s = r.state;
      return r;
    });
    expect(declared, isTrue);
    expect(sent.map((c) => c.type), ['declareWar']);
    expect(executeCommand(s, MoveUnit(me, unit.id, pos(6, 0))).ok, isTrue);
  });

  group('the round report', () {
    test('tells of my units moved out of the land of another player, and of theirs moved out of mine', () {
      final before = world([soldier(4, 0)], status: DiplomaticStatus.war);
      final mine = Expulsion(round: 21, unitId: 'a', unitType: UnitType.soldierTroop, owner: me, landOwner: rival, from: pos(8, 0), to: pos(4, 0));
      final theirs = Expulsion(round: 21, unitId: 'b', unitType: UnitType.soldierTroop, owner: rival, landOwner: me, from: pos(-8, 0), to: pos(-4, 0));
      final stuck = Expulsion(round: 21, unitId: 'c', unitType: UnitType.soldierTroop, owner: me, landOwner: rival, from: pos(9, 0), to: null);
      final after = before.copyWith(events: before.events.withExpulsions([mine, theirs, stuck]), turn: 21);
      final lines = [for (final e in RoundReport.borderNews(before, after, me)) e.text];
      expect(lines, ['1 unit of yours moved out of the land of AI Opponent', '1 unit of AI Opponent moved out of your land']);
      expect(RoundReport.borderNews(after, after, me), isEmpty, reason: 'told once');
    });
  });
}
