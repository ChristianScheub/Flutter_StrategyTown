import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/garrison_probe.dart';
import 'support/sensible.dart';
import 'support/solutions.dart';
import 'support/step_back.dart';

const _open = 'open: a later pull request of "garrisons react"';
const _undecided = 'open: found by this test, not decided yet';

/// Missions whose guards can still be shot, or watch what they guard being shot. The list only shrinks: a mission
/// that no longer fails has to leave it.
const _known = {
  'genghis_08': 'stays: its defenders did not come out from behind the walls of Zhongdu',
  'caesar_06': 'stays: the small town posts of Italy mostly yielded or slipped away',
  'foundations_08': 'stays: one islander who guards nothing',
  'ike_02': 'one man of the airfield guard who has stepped out can be shot from farther than the others reach',
  'varga_08': 'the tower can be shot once from farther than the guards reach in one turn',
  'alexander_06': _open,
  'caesar_05': _open,
  'foch_04': _open,
  'foch_05': _open,
  'ike_04': _open,
  'ike_10': _open,
  'hannibal_01': _open,
  'hannibal_06': _open,
  'alexander_05': _undecided,
  'caesar_01': _undecided,
  'caesar_02': _undecided,
  'foch_03': _undecided,
  'foundations_06': _undecided,
  'ike_07': _undecided,
  'varga_10': _undecided,
};

/// A garrison comes out to whoever comes near or shoots at it, strikes and goes back.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  group('no guard watches quietly', () {
    for (final id in [for (final c in Campaign.chapters) for (final m in c.missions) m.id]) {
      test(id, () {
        Campaign.install();
        final silent = silentHits(id);
        if (_known.containsKey(id)) {
          expect(silent, isNotEmpty, reason: '$id is fine now: take it off the list (${_known[id]})');
        } else {
          expect(silent, isEmpty, reason: 'give the guards `garrison(...)`, not `Stand()` (mission_kit.dart)');
        }
      });
    }
  });

  for (final id in const ['alexander_02', 'alexander_04']) {
    test('$id: all three stars can still be won', () {
      final verdict = Bot(id).play(solutions[id]!(), rounds: 90);
      expect((verdict?.won, verdict?.stars), (true, 3));
    });

    test('$id: a player with common sense wins on the levels up to Medium', () {
      for (final level in const ['veryEasy', 'easy', 'medium']) {
        GameRng.seed(5);
        final bot = Bot(id);
        bot.state = bot.state.copyWith(aiLevels: {for (final k in bot.state.aiLevels.keys) k: level});
        expect(bot.play(sensible, rounds: 90)?.won, isTrue, reason: level);
      }
    });
  }

  // One shooter alone: no other shooter draws the guards out for them (the probe above counts that as an answer).
  const lone = {
    'caesar_08': [((23, 8), (23, 5)), ((24, 7), (24, 5))],
    'hannibal_04': [((21, 20), (21, 17)), ((23, 19), (22, 17)), ((22, 8), (22, 11)), ((23, 9), (22, 11))],
  };
  for (final MapEntry(key: id, value: shots) in lone.entries) {
    for (final (from, at) in shots) {
      test('$id: a lone archer at $from who shoots at $at is answered', () {
        final bot = Bot(id);
        final archer = bot.mine(UnitType.archer).first.id;
        _put(bot, archer, Position(x: from.$1, y: from.$2));
        expect(bot.run(Attack(bot.me, archer, Position(x: at.$1, y: at.$2))), isTrue);
        final before = bot.unit(archer)!.currentHealth;
        bot.play((_) {}, rounds: 2);
        expect(bot.unit(archer)?.currentHealth ?? 0, lessThan(before));
      });
    }
  }

  group('alexander_02', () {
    test('the camp strikes whoever shoots at its fort', () {
      final bot = Bot('alexander_02');
      final archer = bot.mine(UnitType.archer).first.id;
      _put(bot, archer, const Position(x: 27, y: 11));
      expect(bot.run(Attack(bot.me, archer, const Position(x: 30, y: 11))), isTrue);
      // (the fort fires back by itself: what counts is that men move)
      final camp = bot.state.scenario!.objectives!.tags['camp']!.toSet();
      Set<Position> places() => {for (final u in bot.state.units) if (camp.contains(u.id)) u.position};
      final before = places();
      bot.play((_) {}, rounds: 1);
      expect(places().difference(before), isNotEmpty);
    });

    test('an archer who shoots into the camp from farther than a guard can step is answered', () {
      final bot = Bot('alexander_02');
      final archer = bot.mine(UnitType.archer).first.id;
      _put(bot, archer, const Position(x: 25, y: 10));
      expect(bot.run(Attack(bot.me, archer, const Position(x: 28, y: 10))), isTrue);
      final before = bot.unit(archer)!.currentHealth;
      bot.play((_) {}, rounds: 2);
      expect(bot.unit(archer)?.currentHealth ?? 0, lessThan(before));
    });

    test('archers who step back after each shot pay for it', () {
      for (final level in const ['veryEasy', 'easy', 'medium', 'hardRules', 'mediumEnhanced']) {
        GameRng.seed(5);
        final bot = Bot('alexander_02');
        bot.state = bot.state.copyWith(aiLevels: {for (final k in bot.state.aiLevels.keys) k: level});
        final tags = bot.state.scenario!.objectives!.tags;
        final got = stepBack(bot, tags['camp']!.toSet(), tags['horse']!.toSet(), const Position(x: 30, y: 11));
        // A third of them, or more rounds than without the camp's archers (19): too long for the star for speed.
        expect(got.lost >= 2 || got.rounds >= 21, isTrue, reason: '$level: $got');
      }
    });

    test('a rider that comes and goes does not draw the camp away', () {
      _lure('alexander_02', 'camp', UnitType.rider,
          near: const Position(x: 25, y: 11), far: const Position(x: 19, y: 11), post: const Area(28, 6, 31, 16), leash: 2);
    });
  });

  group('alexander_04', () {
    test('the galleys come out to a ship in their waters and go back', () {
      _lure('alexander_04', 'navy', UnitType.galley,
          near: const Position(x: 20, y: 7), far: const Position(x: 15, y: 3), post: const Area(22, 6, 23, 9), leash: 2);
    });

    test('the town strikes whoever comes to the island, and nobody runs down the mole', () {
      final bot = Bot('alexander_04');
      final man = bot.mine(UnitType.pikeman).first.id;
      _put(bot, man, const Position(x: 25, y: 12));
      final health = bot.unit(man)!.currentHealth;
      bot.play((_) {}, rounds: 3);
      expect(bot.unit(man)?.currentHealth ?? 0, lessThan(health));
      expect([for (final u in bot.state.units) if (u.ownerID != bot.me && !u.isNaval) u.position.x], everyElement(greaterThan(24)));
    });
  });
}

void _put(Bot bot, String id, Position at) {
  bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) u.id == id ? u.copyWith(position: at) : u]);
}

/// A unit of [type] stands at [near] every other round for ten rounds, unhurt each time, and then stays away: no guard
/// of [group] was ever further out than [leash] from its [post], and all are back on it afterwards.
void _lure(String id, String group, UnitType type,
    {required Position near, required Position far, required Area post, required int leash}) {
  final bot = Bot(id);
  final bait = bot.mine(type).first;
  final guards = bot.state.scenario!.objectives!.tags[group]!.toSet();
  Iterable<Position> places() => [for (final u in bot.state.units) if (guards.contains(u.id)) u.position];
  final out = Area(post.left - leash, post.top - leash, post.right + leash, post.bottom + leash);
  var came = false;
  for (var round = 0; round < 14; round++) {
    bot.state = bot.state.copyWith(units: [
      for (final u in bot.state.units)
        if (u.id != bait.id) u,
      bait.copyWith(position: round < 10 && round.isEven ? near : far),
    ]);
    bot.play((_) {}, rounds: 1);
    expect(places(), everyElement(predicate<Position>(out.contains, 'within the leash')));
    came |= places().any((p) => !post.contains(p));
  }
  expect(came, isTrue, reason: 'nobody came out');
  expect(places(), everyElement(predicate<Position>(post.contains, 'back on the post')));
}
