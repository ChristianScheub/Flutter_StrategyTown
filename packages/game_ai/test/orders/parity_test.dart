// Parity (concept `docs/concept/central_ai`, section 17): a side under a mission acts as a free one does, as far as its
// orders allow. It does not prove that the behaviour is right (the expectation tests do); it stops a later special case
// for missions.
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../support/parity_scenes.dart';

List<String> _board(GameState s) => [
      for (final u in s.units) '${u.type.name} ${u.ownerID} ${u.position.x},${u.position.y} ${u.currentHealth}',
      for (final b in s.buildings) '${b.type.name} ${b.ownerID} ${b.position.x},${b.position.y} ${b.currentHealth}',
      '${s.cargo.length} ${s.mines}',
      for (final p in s.playerManager.playerIds) '$p ${s.getPlayerResources(p).getAmount(ResourceType.food)}',
    ];

final _levels = [
  for (final level in AiDifficulty.values)
    if (!level.profile.neural) level,
];

/// What the player of [state] does in its turn when it is told [directive], as the board it leaves.
List<String> _played(GameState state, AiDifficulty level, AiDirective directive) {
  GameRng.seed(3);
  final session = PlayerSession(state, playerIn(state, me));
  DirectedTurn.play(RuleBasedAgent(profile: level.profile), session, directive, dials: level.profile);
  // Without the stocks: the free side has the head start of its level there, the side of a mission what it was given.
  return [for (final line in _board(session.real)) if (!line.startsWith('human_player') && !line.startsWith('ai_player')) line];
}

/// What the unit [id] does with the strike of [Engagement] alone, with or without tiles it may stand on.
(Struck, List<String>) _struck(GameState state, AiDifficulty level, String id, {required bool ordered}) {
  GameRng.seed(3);
  final session = PlayerSession(state, playerIn(state, me));
  final view = AiView(session.state, session.playerId);
  final struck = Engagement(session, level.profile, mayBreak: (_) => true).strike(
    session.state.units.firstWhere((u) => u.id == id),
    view.enemyUnits,
    view.enemyBuildings,
    mayStand: ordered ? (_) => true : null,
  );
  return (struck, _board(session.real));
}

void main() {
  setUpAll(() => CentralPlayers.verbose = false);

  test('the names are unique', () {
    expect({for (final s in parityScenes) s.name}, hasLength(parityScenes.length));
  });

  for (final scene in parityScenes) {
    test('${scene.name}: the same board for the directed and the free side', () {
      GameRng.seed(3);
      final directed = scene.start(directed: true);
      GameRng.seed(3);
      final free = scene.start(directed: false);
      expect(_board(directed), _board(free));
      expect(directed.scenario!.seats[playerIn(directed, me)], SeatRole.directed);
      expect(free.scenario!.seats.values, isNot(contains(SeatRole.directed)));
      expect(directed.fogOfWar, isFalse);
    });

    test('${scene.name}: a side directed without orders gives the commands of a free one', () {
      for (final level in _levels) {
        final directed = scene.start(directed: true, level: level.name);
        final told = DirectiveReader.of(directed, playerIn(directed, me));
        // What differs on purpose is switched to the same value for the free side: no economy, no diplomacy, and it
        // judges from its army too.
        final same = AiDirective(
            economy: told.economy, expansion: told.expansion, diplomacy: told.diplomacy, fieldArmy: told.fieldArmy);
        final free = scene.start(directed: false, level: level.name);
        expect(_played(directed, level, told), _played(free, level, same), reason: level.name);
      }
    });

    // Wherever a free unit strikes, an ordered one that may stand anywhere strikes the same from the same tile. Where the
    // best target cannot be reached the free unit does not strike, the ordered one takes the next (the wall in the way).
    // (A tower spared for a comrade is the one other thing a free unit leaves.)
    test('${scene.name}: an ordered unit that may stand anywhere strikes as a free one', () {
      for (final level in _levels) {
        final state = scene.start(directed: false, level: level.name);
        for (final unit in state.units.where((u) => u.ownerID == playerIn(state, me) && u.canAct)) {
          final (struck, board) = _struck(state, level, unit.id, ordered: false);
          if (struck == Struck.hit) {
            final (same, after) = _struck(state, level, unit.id, ordered: true);
            expect(same, struck, reason: level.name);
            expect(after, board, reason: level.name);
          }
        }
      }
    });
  }
}
