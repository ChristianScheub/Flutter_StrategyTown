// The lock of a session: which units each command moves, and that no way of giving a command gets past it.
import 'package:game_core/game_core.dart';
import 'package:game_core/src/ports/unit_lock.dart';
import 'package:test/test.dart';

const me = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit _unit(UnitType type, String id, int x, int y) =>
    UnitFactory.createUnit(type, pos(x, y), ownerID: me).copyWith(id: id);

/// Land for x < 5, water from there on; a soldier and two riders on land, a galley with a passenger, a carrier with a
/// fighter on it.
GameState _world() {
  var map = TileMap(seed: 1);
  for (var x = -2; x <= 12; x++) {
    for (var y = -2; y <= 6; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x >= 5 ? TileType.water : TileType.grass));
    }
  }
  return GameState.empty().copyWith(
    map: map,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 5,
    units: [
      _unit(UnitType.soldierTroop, 'soldier', 1, 1),
      _unit(UnitType.rider, 'rider1', 2, 2),
      _unit(UnitType.rider, 'rider2', 2, 2),
      _unit(UnitType.galley, 'galley', 6, 1),
      _unit(UnitType.soldierTroop, 'passenger', 6, 1),
      _unit(UnitType.carrier, 'carrier', 8, 3),
      _unit(UnitType.fighter, 'fighter', 8, 3),
      // (somebody else, so that the game is not won already)
      UnitFactory.createUnit(UnitType.soldierTroop, pos(-2, -2), ownerID: 'player'),
    ],
    cargo: const {
      'galley': ['passenger']
    },
  );
}

void main() {
  test('each command names the units it moves or uses, with their groups', () {
    final state = _world();
    final at = pos(0, 0);
    final table = <GameCommand, Set<String>>{
      MoveUnit(me, 'soldier', at): {'soldier'},
      MoveUnit(me, 'galley', at): {'galley', 'passenger'},
      MoveUnit(me, 'carrier', at): {'carrier', 'fighter'},
      Attack(me, 'soldier', at): {'soldier'},
      Attack(me, 'passenger', at): {'passenger', 'galley'},
      const Harvest(me, 'soldier'): {'soldier'},
      const FoundCity(me, 'soldier'): {'soldier'},
      const BuildWithUnit(me, 'soldier', BuildingType.farm): {'soldier'},
      BuildOnWater(me, 'galley', BuildingType.dam, at): {'galley', 'passenger'},
      const UpgradeUnit(me, 'soldier'): {'soldier'},
      const LayMine(me, 'galley'): {'galley', 'passenger'},
      const Demolish(me, 'soldier'): {'soldier'},
      const StealTechnology(me, 'soldier', 'tools'): {'soldier'},
      const Embark(me, 'soldier', 'galley'): {'soldier', 'galley', 'passenger'},
      Disembark(me, 'passenger', at): {'passenger', 'galley'},
      AirAttack(me, const ['fighter'], at, escortIds: const ['rider1']): {'fighter', 'rider1'},
      AirScout(me, const ['fighter'], at): {'fighter'},
      AirPatrol(me, const ['fighter'], at): {'fighter'},
      AirRelocate(me, const ['fighter'], at): {'fighter'},
      AirJump(me, 'fighter', at): {'fighter'},
      AirLift(me, 'fighter', const ['soldier'], at): {'fighter', 'soldier'},
      BuildAt(me, BuildingType.wall, at): {},
      const TrainUnit(me, 'b', UnitType.rider): {},
      const UpgradeBuilding(me, 'b'): {},
      const RepairWall(me, 'b'): {},
      const SetAutoRepair(me, 'b', true): {},
      const StartResearch(me, 'b', 'tools'): {},
      const BuyMastery(me, 'navy'): {},
      const ChooseEraGift(me, 'navy'): {},
      const Exchange(me, 'b', ResourceType.wood, ResourceType.iron, 10): {},
      const MoveCapital(me, 'b'): {},
      const DeclareWar(me, 'player'): {},
      const Propose(me, 'player', ProposalKind.peace): {},
      const Respond(me, 'player', true): {},
      const LeaveAlliance(me): {},
      const ChooseEventOption(me, 'e', 'sitOut'): {},
      const EndDeal(me, 'player'): {},
      const Hack(me, 'player'): {},
      const GiveUp(me): {},
      const BeginTurn(me): {},
    };
    table.forEach((command, units) {
      expect(unitsMovedBy(state, command).toSet(), units, reason: command.type);
      final lock = UnitLock();
      expect(lock.refuses(state, command), isFalse);
      for (final id in units) {
        expect((UnitLock()..lock([id])).refuses(state, command), isTrue, reason: '${command.type} with $id locked');
      }
      lock.lock(['rider2']);
      expect(lock.refuses(state, command), isFalse, reason: command.type);
    });
  });

  test('a locked unit is refused by issue, and nothing changes', () {
    final state = _world();
    final session = PlayerSession(state, me)..lock.lock(['soldier']);
    final result = session.issue(MoveUnit(me, 'soldier', pos(1, 2)));
    expect(result.error, ActionError.cannotAct);
    expect(session.real, same(state));
    expect(session.move('rider1', pos(2, 3)), isTrue);
  });

  test('a stack ends at the first locked unit', () {
    final session = PlayerSession(_world(), me)..lock.lock(['rider2']);
    final moved = session.moveAlike(['rider1', 'rider2'], pos(2, 3));
    expect(moved, 1);
    expect(session.real.units.firstWhere((u) => u.id == 'rider2').position, pos(2, 2));
  });

  test('a session that sends its own way gets one command for each unit of a stack', () {
    final sent = <GameCommand>[];
    final session = PlayerSession(_world(), me, send: (s, command) {
      sent.add(command);
      return PlayerSession.usualSend(s, command);
    });
    expect(session.batches, isFalse);
    expect(session.moveAlike(['rider1', 'rider2'], pos(2, 3)), 2);
    expect(sent, hasLength(2));
  });

  test('what a session does not permit is not sent', () {
    var sent = 0;
    final session = PlayerSession(_world(), me,
        permits: (s, command) => command is MoveUnit ? ActionError.borderClosed : null,
        send: (s, command) {
          sent++;
          return PlayerSession.usualSend(s, command);
        });
    expect(session.issue(MoveUnit(me, 'soldier', pos(1, 2))).error, ActionError.borderClosed);
    expect(sent, 0);
  });

  test('a stack of a session with permits of its own asks about each unit and ends at the refused one', () {
    final session = PlayerSession(_world(), me,
        permits: (s, command) => command is MoveUnit && command.unitId == 'rider2' ? ActionError.cannotAct : null);
    expect(session.batches, isFalse);
    expect(session.moveAlike(['rider1', 'rider2'], pos(2, 3)), 1);
    expect(session.real.units.firstWhere((u) => u.id == 'rider2').position, pos(2, 2));
  });
}
