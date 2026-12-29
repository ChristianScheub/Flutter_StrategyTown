// A side a mission gives a role never answers an offer, so none can be made to it; a free computer side of the same
// mission (a rival) has none and negotiates as in the free game.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  GameState world({SeatRole? role, DiplomaticStatus status = DiplomaticStatus.peace}) {
    var state = GameState(
      map: TileMap(),
      units: [
        for (final (i, id) in ['player', 'other', 'third'].indexed)
          UnitFactory.createUnit(UnitType.soldierTroop, Position(x: 5 * i, y: 2), ownerID: id),
      ],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 20,
      playerManager: PlayerManager(players: {
        'player': Player.human(id: 'player', name: 'Player', resources: ResourcesCollection.initial()),
        'other': Player.ai(id: 'other', name: 'Other', resources: ResourcesCollection.initial()),
        // So that the other is not the last rival (nobody makes deals with the last one).
        'third': Player.ai(id: 'third', name: 'Third', resources: ResourcesCollection.initial()),
      }),
      currentPlayerId: 'player',
    );
    state = state.copyWith(diplomacy: state.diplomacy.withRelation('player', 'other', Relation(status, since: 1)));
    if (role == null) return state;
    return state.copyWith(scenario: ScenarioState(id: 'test.sides', factionOf: const {}, seats: {'other': role}));
  }

  const payment = DealTerms(give: {ResourceType.food: 10});
  final offers = <(ProposalKind, DiplomaticStatus, DealTerms?)>[
    (ProposalKind.peace, DiplomaticStatus.war, null),
    (ProposalKind.peace, DiplomaticStatus.war, payment),
    (ProposalKind.pact, DiplomaticStatus.peace, null),
    (ProposalKind.alliance, DiplomaticStatus.peace, null),
    (ProposalKind.deal, DiplomaticStatus.peace, payment),
  ];

  for (final role in SeatRole.values) {
    test('a side with the role ${role.name} is offered nothing', () {
      for (final (kind, status, terms) in offers) {
        final state = world(role: role, status: status);
        expect(DiplomacyRules.negotiates(state, 'other'), isFalse);
        final result = DiplomacyRules.propose(state, 'player', 'other', kind, terms: terms);
        expect(result.ok, isFalse, reason: kind.name);
        expect(result.state.diplomacy.proposals, isEmpty);
      }
    });
  }

  test('a side without a role takes every offer, in a mission too', () {
    for (final (kind, status, terms) in offers) {
      final state = world(status: status);
      expect(DiplomacyRules.negotiates(state, 'other'), isTrue);
      expect(DiplomacyRules.propose(state, 'player', 'other', kind, terms: terms).ok, isTrue, reason: kind.name);
    }
  });

  test('an alliance that needs the yes of a side that never answers is not offered', () {
    final state = world();
    final allied = state.copyWith(
        diplomacy: state.diplomacy.withRelation('player', 'third', const Relation(DiplomaticStatus.alliance, since: 1)),
        scenario: const ScenarioState(id: 'test.sides', factionOf: {}, seats: {'third': SeatRole.directed}));
    expect(DiplomacyRules.propose(allied, 'player', 'other', ProposalKind.alliance).ok, isFalse);
  });
}
