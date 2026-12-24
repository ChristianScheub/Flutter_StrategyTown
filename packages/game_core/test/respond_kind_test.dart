import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

/// Two offers of one player can be open at once: an answer names the one it means.
void main() {
  GameState world() => GameState.empty().copyWith(
        playerManager: PlayerManager(players: {
          for (final id in ['a', 'b', 'c']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
        }),
        currentPlayerId: 'a',
        turn: 5,
        buildings: [
          for (final (i, id) in ['a', 'b', 'c'].indexed)
            Building.create(BuildingType.cityCenter, Position(x: i * 100, y: 100), ownerID: id),
        ],
      );

  GameState offered() {
    var s = world();
    s = executeCommand(s, const Propose('b', 'a', ProposalKind.pact)).state;
    return executeCommand(s, const Propose('b', 'a', ProposalKind.alliance)).state;
  }

  List<ProposalKind> open(GameState s) => [for (final p in s.diplomacy.proposals) if (p.to == 'a') p.kind];

  test('declining with a kind declines that offer and leaves the other one', () {
    final s = offered();
    expect(open(s), [ProposalKind.pact, ProposalKind.alliance]);
    final r = executeCommand(s, const Respond('a', 'b', false, kind: ProposalKind.alliance));
    expect(r.ok, isTrue);
    expect(open(r.state), [ProposalKind.pact]);
  });

  test('accepting with a kind takes that offer, not the first one', () {
    final r = executeCommand(offered(), const Respond('a', 'b', true, kind: ProposalKind.alliance));
    expect(r.ok, isTrue);
    expect(r.state.diplomacy.status('a', 'b'), DiplomaticStatus.alliance);
  });

  test('without a kind the oldest offer is answered, as before', () {
    final r = executeCommand(offered(), const Respond('a', 'b', false));
    expect(open(r.state), [ProposalKind.alliance]);
  });

  test('a kind nobody offered is no proposal', () {
    expect(executeCommand(offered(), const Respond('a', 'b', true, kind: ProposalKind.peace)).error, ActionError.noProposal);
  });

  test('the kind survives the command codec, and its absence too', () {
    final with_ = CommandCodec.fromJson(CommandCodec.toJson(const Respond('a', 'b', true, kind: ProposalKind.deal))) as Respond;
    expect(with_.kind, ProposalKind.deal);
    final without = CommandCodec.toJson(const Respond('a', 'b', true));
    expect(without.containsKey('kind'), isFalse);
    expect((CommandCodec.fromJson(without) as Respond).kind, isNull);
  });
}
