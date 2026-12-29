import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

/// Chapter 1, mission 9: after the drought one more raid comes, and there is no round to wait for.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  const id = 'foundations_09';

  String stage(Bot bot) => bot.state.scenario!.objectives!.stage;
  List<String> last(Bot bot) => bot.state.scenario!.objectives!.tags['last'] ?? const [];

  /// Plays as the solution does until the second stage begins.
  Bot atBorder(void Function(Bot) policy) {
    final bot = Bot(id);
    while (stage(bot) != 'border' && !bot.state.isGameOver) {
      bot.play(policy, rounds: 1);
    }
    expect(stage(bot), 'border');
    return bot;
  }

  test('the last raid is given two rounds of notice and the mission ends once it is beaten', () {
    final policy = solutions[id]!();
    final bot = atBorder(policy);
    final since = bot.state.turn;
    expect(bot.state.scenario!.objectives!.due['last'], since + 2);
    expect(last(bot), isEmpty);
    while (last(bot).isEmpty) {
      bot.play(policy, rounds: 1);
    }
    expect(bot.state.turn, since + 2);
    expect(bot.verdict, isNull);
    final raid = bot.state.units.where((u) => last(bot).contains(u.id)).toList();
    expect(raid, hasLength(4));
    expect(raid.every((u) => u.position.x >= 26), isTrue, reason: 'from the eastern edge of the land');
    var alive = 1;
    int? beaten;
    while (!bot.state.isGameOver) {
      bot.play(policy, rounds: 1);
      alive = bot.state.units.where((u) => last(bot).contains(u.id)).length;
      if (alive == 0) beaten ??= bot.state.turn;
      if (bot.verdict != null) expect(alive, 0);
    }
    expect(bot.verdict!.won, isTrue);
    expect(bot.verdict!.round, lessThanOrEqualTo(35));
    expect(bot.verdict!.stars, 3, reason: 'fed, by round 35 and the win');
  });

  // The raiders come on by themselves: who only clicks "next round" loses a city to them.
  test('only clicking through the second stage is lost', () {
    final bot = atBorder(solutions[id]!());
    bot.play((_) {}, rounds: 20);
    expect(bot.verdict!.won, isFalse);
    expect(bot.built(BuildingType.cityCenter).length, lessThan(3));
  });

  test('doing nothing at all does not win', () {
    final bot = Bot(id)..play((_) {});
    expect(bot.verdict?.won, isNot(isTrue));
  });

  // A game saved in the second stage, before there was a last raid.
  test('a saved game already waiting in the second stage gets the raid once', () {
    final policy = solutions[id]!();
    final bot = atBorder(policy);
    final progress = bot.state.scenario!.objectives!;
    bot.state = bot.state.copyWith(
        turn: bot.state.turn + 2,
        scenario: bot.state.scenario!.withObjectives(progress.copyWith(due: {...progress.due}..remove('last'))));
    bot.play(policy);
    expect(bot.verdict!.won, isTrue);
    expect(last(bot), hasLength(4));
  });
}
