// `Campaign.isOutdated`: a saved game of a mission that was rebuilt since no longer loads.
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:game_scenarios/src/campaign/mission_kit.dart';
import 'package:test/test.dart';

const _rows = [
  '....................',
  '....................',
  '....................',
];

const _id = 'test.outdated';

Scenario _mission(Side foe) => mission(
      id: _id,
      title: 'Outdated',
      rows: _rows,
      sides: [player(const [Piece.unit(UnitType.soldierTroop, 1, 1)]), foe],
      objectives: const Objectives(stages: [
        Stage('one', [Goal('never', RoundReached(999))])
      ]),
    );

final _rival = _mission(rival('foe', 'Foe', 'medium', const [Piece.unit(UnitType.soldierTroop, 15, 1)]));
final _directed = _mission(directed('foe', 'Foe', const [Piece.unit(UnitType.soldierTroop, 15, 1)]));

/// What a save of a game of [m] says about its scenario.
Map<String, dynamic> _saved(Scenario m) {
  ObjectiveLibrary.register(m.id, m.objectives!);
  final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
  return jsonDecode(jsonEncode(state.scenario!.toJson())) as Map<String, dynamic>;
}

/// The campaign as if it had [m] under the id of the test.
void _inCampaign(Scenario m, void Function() body) {
  final chapter = Chapter('test', [m]);
  Campaign.chapters.add(chapter);
  try {
    body();
  } finally {
    Campaign.chapters.remove(chapter);
  }
}

void main() {
  setUpAll(() {
    Campaign.install();
    Maps.register(_id, SketchWorld(_rows));
  });
  setUp(() => GameRng.seed(3));

  test('a save of today\'s mission is not outdated', () {
    for (final m in [_rival, _directed]) {
      final saved = _saved(m);
      _inCampaign(m, () => expect(Campaign.isOutdated(saved), isFalse, reason: '$saved'));
    }
  });

  // A real save with the old roles is read in the app's `rebuilt_mission_save_test.dart`.
  test('a save with an old role, whatever the mission says now', () {
    for (final m in [_rival, _directed]) {
      for (final role in [SeatRole.assault, SeatRole.guard]) {
        final old = {..._saved(m), 'seats': {PlayerIds.ai(1): role.name}};
        _inCampaign(m, () => expect(Campaign.isOutdated(old), isTrue, reason: '$old'));
      }
    }
  });

  test('a side that is directed now and was not, and the other way round', () {
    final free = _saved(_rival), converted = _saved(_directed);
    _inCampaign(_directed, () => expect(Campaign.isOutdated(free), isTrue));
    _inCampaign(_rival, () => expect(Campaign.isOutdated(converted), isTrue));
  });

  test('a mission that is gone, and games that are no mission', () {
    expect(Campaign.isOutdated(_saved(_rival)), isTrue);
    expect(Campaign.isOutdated(null), isFalse);
    expect(Campaign.isOutdated(const {'id': 'europe'}), isFalse);
  });

  // The players are named as the start of the game names them.
  test('no mission calls its own new game outdated', () {
    for (final m in Campaign.missions) {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      expect(Campaign.isOutdated(jsonDecode(jsonEncode(state.scenario!.toJson()))), isFalse, reason: m.id);
      expect(Campaign.directedPlayers(m), {
        for (final e in state.scenario!.seats.entries)
          if (e.value == SeatRole.directed) e.key,
      }, reason: m.id);
    }
  });
}
