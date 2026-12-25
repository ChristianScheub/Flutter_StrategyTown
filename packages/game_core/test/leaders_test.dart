import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/games.dart';

void main() {
  List<({String? level, String? style})> seats(int n, String level, [String? style]) => [for (var i = 0; i < n; i++) (level: level, style: style)];

  group('the roster', () {
    test('ids and names are each their own, and short enough for a phone', () {
      expect(Leaders.all.map((l) => l.id).toSet(), hasLength(Leaders.all.length));
      expect(Leaders.all.map((l) => l.name).toSet(), hasLength(Leaders.all.length));
      expect(Leaders.all.where((l) => l.name.length > 16), isEmpty);
    });

    test('has two names for every play style and tier', () {
      for (final style in Doctrine.values) {
        for (final tier in LeaderTier.values) {
          expect(Leaders.all.where((l) => l.style == style && l.tier == tier), hasLength(2), reason: '${style.name} ${tier.name}');
        }
      }
    });
  });

  group('the pick', () {
    test('the same seed picks the same names, another seed other ones', () {
      final a = Leaders.pick(seats(8, 'easy'), seed: 7).map((l) => l.id).toList();
      expect(Leaders.pick(seats(8, 'easy'), seed: 7).map((l) => l.id), a);
      expect(Leaders.pick(seats(8, 'easy'), seed: 8).map((l) => l.id), isNot(a));
    });

    test('the most opponents of one level get different names of its tier', () {
      for (var seed = 0; seed < 50; seed++) {
        for (final (level, tier) in [('easy', LeaderTier.mild), ('medium', LeaderTier.middle), ('hardRules', LeaderTier.strong)]) {
          final picked = Leaders.pick(seats(GameSetup.maxOpponents, level), seed: seed);
          expect(picked.toSet(), hasLength(GameSetup.maxOpponents));
          expect(picked.map((l) => l.tier).toSet(), {tier});
        }
      }
    });

    test('a fixed play style gets a leader of that style, of the own tier first', () {
      for (var seed = 0; seed < 50; seed++) {
        final picked = Leaders.pick([...seats(5, 'easy'), ...seats(3, 'hardRules', 'turtle')], seed: seed);
        final turtles = picked.sublist(5);
        expect(turtles.map((l) => l.style).toSet(), {Doctrine.turtle});
        expect(turtles.where((l) => l.tier == LeaderTier.strong), hasLength(2));
        expect(picked.toSet(), hasLength(8));
      }
    });

    test('nobody is called as a taken name', () {
      for (var seed = 0; seed < 50; seed++) {
        final picked = Leaders.pick(seats(8, 'easy'), seed: seed, taken: {'hannibal', 'Pyrrhus'});
        expect(picked.map((l) => l.id), isNot(contains('pyrrhus')));
      }
    });
  });

  group('a free game', () {
    List<String> names(Game game) => [for (final p in game.live.playerManager.allPlayers) p.name];
    const setup = GameSetup(levels: ['easy', 'medium', 'hardRules']);

    test('calls the opponents after leaders, the same ones for the same world', () {
      final first = names(startFree(setup: setup, seed: 4));
      expect(names(startFree(setup: setup, seed: 4)), first);
      expect(first.first, 'Player');
      expect(Leaders.all.map((l) => l.name), containsAll(first.skip(1)));
    });

    test('keeps the names in a saved game, old numbered ones too', () {
      final state = startFree(setup: setup, seed: 4).live;
      final loaded = GameState.fromJson(state.toJson());
      expect([for (final p in loaded.playerManager.allPlayers) p.name], [for (final p in state.playerManager.allPlayers) p.name]);
      final old = state.toJson();
      final text = jsonEncode(old).replaceAll(state.playerManager.allPlayers.last.name, 'Computer 3');
      expect(GameState.fromJson(jsonDecode(text) as Map<String, dynamic>).playerManager.allPlayers.last.name, 'Computer 3');
    });
  });
}
