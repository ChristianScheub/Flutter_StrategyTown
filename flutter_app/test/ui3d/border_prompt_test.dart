import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/border_prompt.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';
const rival = 'ai_player';
const third = 'ai_player_2';

/// Grass; a city of the rival at (10, 0) (its land reaches x 5 to 15), at peace with the player. [thirdCity]: a city of a third
/// player at (-2, 0) (its land reaches x -7 to 3).
GameState world(List<Unit> units, {DiplomaticStatus status = DiplomaticStatus.peace, int turn = 20, bool thirdCity = false}) {
  var map = TileMap(seed: 1).withTiles([
    for (var x = -20; x <= 20; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: TileType.grass),
  ]);
  var s = GameState.empty().copyWith(
    map: map,
    units: units,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(10, 0), ownerID: rival),
      if (thirdCity) Building.create(BuildingType.cityCenter, pos(-2, 0), ownerID: third),
    ],
    playerManager: PlayerManager(players: {
      ...PlayerManager.withDefaultPlayersAndAI().players,
      third: Player.ai(id: third, name: 'Third', resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: me,
    turn: turn,
  );
  return s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(status, since: 1)));
}

Unit soldier(int x, int y, {String owner = me}) => UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: owner);

Widget host(Widget child) => ProviderScope(child: MaterialApp(home: Scaffold(body: child)));

void main() {
  setUp(() => GameRng.seed(1));

  group('what a tap means', () {
    test('a unit that gets there this round at war: its lead and the owner of the land in the way', () {
      final u = soldier(4, 0);
      final s = world([u]);
      final order = BorderPrompt.orderFor(s, [u], pos(6, 0))!;
      expect(order.lead, u);
      expect(order.owners, {rival});
    });

    test('a troop: the first unit that needs the war leads; the units that can walk there make it a plain order', () {
      final a = soldier(4, 0), b = soldier(4, 1);
      final s = world([a, b]);
      expect(BorderPrompt.orderFor(s, [a, b], pos(6, 0))!.owners, {rival});
      // One of the troop already stands where the tap goes: it can walk (it is there), the rest are no order for the border.
      expect(BorderPrompt.orderFor(s, [a, b], pos(4, 1)), isNull);
      expect(BorderPrompt.orderFor(s, [a, b], pos(2, 0)), isNull, reason: 'free land');
    });

    test('nothing for a target out of reach this round, a pact, an embarked unit, a unit that cannot act, or the turn of another player',
        () {
      final u = soldier(4, 0);
      expect(BorderPrompt.orderFor(world([u]), [u], pos(13, 0)), isNull, reason: 'too far for this round even at war');
      expect(BorderPrompt.orderFor(world([u], status: DiplomaticStatus.pact), [u], pos(6, 0)), isNull);
      final boat = UnitFactory.createUnit(UnitType.galleon, pos(4, 0), ownerID: me);
      final aboard = world([u, boat]).copyWith(cargo: {boat.id: [u.id]});
      expect(BorderPrompt.orderFor(aboard, [u], pos(6, 0)), isNull);
      expect(BorderPrompt.orderFor(world([u.copyWith(actionsLeft: 0)]), [u.copyWith(actionsLeft: 0)], pos(6, 0)), isNull);
      final theirs = soldier(4, 0, owner: rival);
      expect(BorderPrompt.orderFor(world([theirs]), [theirs], pos(6, 0)), isNull, reason: 'the current player is the player');
      expect(BorderPrompt.orderFor(world([u]).copyWith(currentPlayerId: rival), [u], pos(6, 0)), isNull);
    });

    test('the short way over the land of a pact partner is no reason to start a war', () {
      // From (-9,0) to (6,0): straight over the land of the third (a pact) and the rival (peace); around the third it is 27 steps.
      var s = world([soldier(-9, 0)], thirdCity: true);
      s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, third, const Relation(DiplomaticStatus.pact, since: 15)));
      final u = s.units.single.copyWith(actionsLeft: 20);
      s = s.copyWith(units: [u]);
      expect(BorderPrompt.orderFor(s, [u], pos(6, 0)), isNull);
    });
  });

  group('the question', () {
    test('names the owner, the other owners in the way, the number of units, and a treaty that would be broken', () {
      final s = world([soldier(4, 0)], thirdCity: true);
      final text = BorderPrompt.question(s, rival, {rival}, 1);
      expect(text, contains('AI Opponent'));
      expect(text, contains('war'));
      expect(text, isNot(contains('treaty')));
      expect(BorderPrompt.question(s, rival, {rival}, 5), contains('these 5 units'));
      expect(BorderPrompt.question(s, rival, {rival, third}, 1), contains('(and over the land of Third)'));
      final fresh = s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(DiplomaticStatus.peace, since: 15, lockUntil: 17)));
      expect(BorderPrompt.question(fresh, rival, {rival}, 1), contains('breaks your recent peace treaty with AI Opponent'));
    });

    testWidgets('yes declares war, no leaves the peace; it is the war dialog of the diplomacy window', (tester) async {
      final s = world([soldier(4, 0)]);
      bool? answer;
      await tester.pumpWidget(host(Consumer(
        builder: (context, ref, _) => TextButton(
            onPressed: () async => answer = await BorderPrompt.ask(context, ref, s, {rival}),
            child: const Text('ask')),
      )));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget);
      expect(find.textContaining('closed to you'), findsOneWidget);
      expect(find.text('Their allies'), findsOneWidget, reason: 'the facts of the war question');
      await tester.tap(find.byKey(const ValueKey('war-cancel')));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('war-confirm')));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });

    testWidgets('in a deep game the question also offers a right of passage, which is no war', (tester) async {
      final deep = world([soldier(4, 0)]).copyWith(diplomacyDeep: true);
      String? offered;
      bool? answer;
      Widget asker(GameState s) => host(Consumer(
            builder: (context, ref, _) => TextButton(
                onPressed: () async => answer = await BorderPrompt.ask(context, ref, s, {rival}, onOffer: (id) => offered = id),
                child: const Text('ask')),
          ));
      await tester.pumpWidget(asker(deep));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('war-alternative')), findsOneWidget);
      expect(find.text('Propose right of passage'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('war-alternative')));
      await tester.pumpAndSettle();
      expect((offered, answer), (rival, false));
      // Not in a classic game (there are no deals), nor between allies.
      offered = null;
      await tester.pumpWidget(asker(world([soldier(4, 0)])));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('war-alternative')), findsNothing);
      expect(BorderPrompt.canOfferPassage(deep, me, rival), isTrue);
      expect(BorderPrompt.canOfferPassage(world([soldier(0, 0)], status: DiplomaticStatus.alliance).copyWith(diplomacyDeep: true), me, rival), isFalse,
          reason: 'between allies there is nothing to open');
      // An offer of a deal to them that still waits for an answer: the command would refuse, so there is no button.
      final waiting = executeCommand(deep, const Propose(me, rival, ProposalKind.deal, BorderPrompt.passageTerms)).state;
      expect(BorderPrompt.canOfferPassage(waiting, me, rival), isFalse);
      expect(BorderPrompt.canOfferPassage(world([soldier(0, 0)], status: DiplomaticStatus.pact).copyWith(diplomacyDeep: true), me, rival), isTrue);
    });

    testWidgets('two owners: one question each, in the order of their ids; one no ends it', (tester) async {
      final s = world([soldier(4, 0)], thirdCity: true);
      bool? answer;
      await tester.pumpWidget(host(Consumer(
        builder: (context, ref, _) => TextButton(
            onPressed: () async => answer = await BorderPrompt.ask(context, ref, s, {third, rival}),
            child: const Text('ask')),
      )));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Declare war on AI Opponent?'), findsOneWidget, reason: 'ai_player comes before ai_player_2');
      await tester.tap(find.byKey(const ValueKey('war-confirm')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Declare war on Third?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('war-cancel')));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
    });
  });

  group('declare', () {
    ActionResult Function(GameCommand) through(List<GameState> holder, List<GameCommand> sent) => (c) {
          sent.add(c);
          final r = executeCommand(holder.single, c);
          if (r.ok) holder[0] = r.state;
          return r;
        };

    test('sends one DeclareWar for each owner; the move that follows is then accepted', () {
      final holder = [world([soldier(4, 0)])];
      final unit = holder.single.units.single;
      expect(executeCommand(holder.single, MoveUnit(me, unit.id, pos(6, 0))).error, ActionError.borderClosed);
      final sent = <GameCommand>[];
      final result = BorderPrompt.declare(holder.single, me, {rival}, through(holder, sent));
      expect(result.declared, [rival]);
      expect(result.failed, isNull);
      expect(sent.map((c) => c.type), ['declareWar']);
      expect(executeCommand(holder.single, MoveUnit(me, unit.id, pos(6, 0))).ok, isTrue);
    });

    test('all or none: when one declaration would be refused (the peace lock), nothing is sent', () {
      var s = world([soldier(4, 0)], thirdCity: true);
      s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, third, Relation(DiplomaticStatus.peace, since: 18, lockUntil: 30)));
      final holder = [s];
      final sent = <GameCommand>[];
      final result = BorderPrompt.declare(s, me, {rival, third}, through(holder, sent));
      expect(result.declared, isEmpty);
      expect(result.failed, third);
      expect(sent, isEmpty);
      expect(holder.single.diplomacy.status(me, rival), DiplomaticStatus.peace);
    });
  });

  group('the way travel orders treat the border', () {
    test('an order to walk to closed land is refused, not left waiting for ever', () {
      // The services of the app are checked in their own tests; the rule they ask is this one.
      final s = world([soldier(4, 0)]);
      expect(TerritoryRules.isClosedAt(s, me, pos(6, 0)), isTrue);
      expect(TerritoryRules.isClosedAt(s, me, pos(2, 0)), isFalse);
    });
  });

  group('the round report', () {
    Expulsion out(String id, String owner, String land, {Position? to, Position? from}) => Expulsion(
        round: 21, unitId: id, unitType: UnitType.soldierTroop, owner: owner, landOwner: land, from: from ?? pos(8, 0), to: to ?? pos(4, 0));

    test('tells of my units that had to leave, of those that cannot, and of theirs that left my land', () {
      final before = world([soldier(4, 0)], status: DiplomaticStatus.war);
      final stuck = Expulsion(round: 21, unitId: 'c', unitType: UnitType.soldierTroop, owner: me, landOwner: rival, from: pos(9, 0), to: null);
      final all = [
        out('a', me, rival),
        out('a2', me, rival),
        out('b', rival, me, from: pos(-8, 0), to: pos(-4, 0)),
        stuck,
      ];
      final after = before.copyWith(events: before.events.withExpulsions(all), turn: 21);
      final lines = [for (final e in RoundReport.borderNews(before, after, me)) e.text];
      expect(lines, [
        '2 units of yours had to leave the land of AI Opponent',
        '1 unit of yours cannot leave the land of AI Opponent',
        '1 unit of AI Opponent had to leave your land',
      ]);
      expect(RoundReport.borderNews(after, after, me), isEmpty, reason: 'told once');
    });

    test('warns two rounds before a right of passage ends, for both sides, and not before', () {
      final s = world([], status: DiplomaticStatus.peace, turn: 30);
      GameState deal(int until) => s.copyWith(
          diplomacy: s.diplomacy.copyWith(deals: [Deal(me, rival, const DealTerms(passage: true, rounds: 10), 20, until)]));
      List<String> warned(GameState g) =>
          [for (final e in RoundReport.between(g, g.copyWith(turn: g.turn), me).entries) if (e.text.contains('right of passage')) e.text];
      expect(warned(deal(40)), isEmpty);
      expect(warned(deal(32)), ['The right of passage with AI Opponent ends in 2 rounds: troops that stay are moved out']);
      expect(warned(deal(31)), ['The right of passage with AI Opponent ends in 1 round: troops that stay are moved out']);
    });

    test('units of others that I cannot see are not told of', () {
      final before = world([], status: DiplomaticStatus.war);
      final after = before.copyWith(events: before.events.withExpulsions([out('b', rival, me, from: pos(-8, 0), to: pos(-4, 0))]));
      expect(RoundReport.borderNews(before, after, me, visible: (p) => false), isEmpty);
      expect(RoundReport.borderNews(before, after, me, visible: (p) => true), hasLength(1));
    });
  });
}
