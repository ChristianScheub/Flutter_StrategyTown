// What a computer player is told in a mission follows from the state of the game: a mission saved in the middle and
// loaded again says the same to every directed side.
import 'dart:convert';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';

/// What [playerId] is told, written out so that two of them can be compared.
String _told(GameState state, String playerId) {
  String say(Behaviour b) => switch (b) {
        Stand(:final holdFire) => 'stand $holdFire',
        Hold(:final area, :final leash) => 'hold ${_box(area)} $leash',
        Advance(:final area) => 'advance ${_box(area)}',
        Flee(:final area) => 'flee ${_box(area)}',
        Protect(:final group, :final reach) => 'protect $group $reach',
        Assault() => 'assault',
        Free() => 'free',
      };
  final d = DirectiveReader.of(state, playerId);
  final orders = [for (final MapEntry(:key, :value) in d.orders.entries) '$key ${say(value)}']..sort();
  return '${d.economy} ${d.expansion} ${d.diplomacy} ${d.fieldArmy} ${say(d.otherwise)} $orders';
}

String _box(Area a) => '${a.left},${a.top},${a.right},${a.bottom}';

void main() {
  setUpAll(() {
    CentralAi.install();
    Campaign.install();
  });

  final directed = [
    for (final m in Campaign.missions)
      if (m.objectives!.briefs.isNotEmpty) m,
  ];

  test('some missions are directed', () => expect(directed, isNotEmpty));

  for (final m in directed) {
    test('${m.id}: saved and loaded in any round, every directed side is told the same', () {
      GameRng.seed(5);
      final policy = solutions[m.id]!();
      var compared = 0;
      Bot(m.id).play((bot) {
        final state = bot.state;
        final loaded = GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);
        for (final MapEntry(key: player, value: role) in state.scenario!.seats.entries) {
          if (role != SeatRole.directed) continue;
          expect(_told(loaded, player), _told(state, player), reason: 'round ${state.turn}, $player');
          compared++;
        }
        policy(bot);
      }, rounds: m.objectives!.roundLimit ?? 80);
      expect(compared, isPositive);
    });
  }
}
