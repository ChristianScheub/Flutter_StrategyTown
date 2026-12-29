import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// With fog of war a computer player at war posts a fighter as a lookout some tiles in front of a frontier city. It strikes
/// an enemy beside it, on every rule level, and stays at its post.
const me = 'ai_player', other = 'player', third = 'third';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner, String id) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(id: id);

/// A city of 'ai_player' at (0, 0) and one of 'player' at (16, 0): the post of the lookout is (6, 0).
/// 'third' has a city at (0, 10) and is at peace with everyone.
GameState world({Unit? lookout, List<Unit> units = const [], List<Building> cities = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 40; x++) {
    for (var y = -20; y <= 20; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  var diplomacy = const Diplomacy(defaultStatus: DiplomaticStatus.war);
  for (final p in [me, other]) {
    diplomacy = diplomacy.withRelation(p, third, const Relation(DiplomaticStatus.peace, since: 1));
  }
  return GameState.empty().copyWith(
    map: map,
    turn: 60,
    fogOfWar: true,
    playerManager: PlayerManager(players: {
      for (final id in [other, me, third]) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    diplomacy: diplomacy,
    currentPlayerId: other,
    units: [lookout ?? unit(UnitType.soldierTroop, 6, 0, me, 'lookout'), ...units],
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(16, 0), ownerID: other),
      Building.create(BuildingType.cityCenter, pos(0, 10), ownerID: third),
      ...cities,
    ],
  );
}

/// One turn of 'ai_player': whom [who] struck and where it stands then.
(List<Position>, Position) play(GameState start, AiProfile profile, {String who = 'lookout'}) {
  final session = _watched(start, me);
  RuleBasedAgent(profile: profile).playTurn(session, AiDirective.free);
  return (
    [for (final a in session.attacks) if (a.unitId == who) a.target],
    session.real.units.firstWhere((u) => u.id == who).position,
  );
}

/// A session that writes down the attacks that went through ([_Watched.attacks]).
PlayerSession _watched(GameState real, String playerId) {
  final attacks = <Attack>[];
  final session = PlayerSession(real, playerId, send: (session, command) {
    final result = PlayerSession.usualSend(session, command);
    if (result.ok && command is Attack) attacks.add(command);
    return result;
  });
  _attacks[session] = attacks;
  return session;
}

final _attacks = Expando<List<Attack>>();

extension _Watched on PlayerSession {
  List<Attack> get attacks => _attacks[this]!;
}

void main() {
  tearDown(AiExperiment.off.clear);

  Unit enemy(int x, {int y = 0, String id = 'theirs'}) => unit(UnitType.soldierTroop, x, y, other, id);
  final levels = {
    'Very easy': AiLevels.veryEasy,
    'Easy': AiLevels.easy,
    'Medium': AiLevels.medium,
    'Hard': AiLevels.hard,
    'Very hard': AiLevels.veryHard,
  };
  for (final MapEntry(key: name, value: profile) in levels.entries) {
    group(name, () {
      void expectTurn(GameState start, List<Position> strikes) {
        final (struck, at) = play(start, profile);
        expect(struck, strikes);
        expect(at, pos(6, 0), reason: 'it stays at its post');
      }

      test('strikes an enemy beside it and stays at its post', () {
        expectTurn(world(units: [enemy(7)]), [pos(7, 0)]);
      });

      test('is not lured away by an enemy it does not reach from there', () => expectTurn(world(units: [enemy(8)]), []));

      test('on its way it walks to its post first', () {
        expectTurn(world(lookout: unit(UnitType.soldierTroop, 4, 0, me, 'lookout'), units: [enemy(3)]), []);
      });

      test('leaves a neighbour in peace that it is not at war with', () {
        expectTurn(world(units: [unit(UnitType.soldierTroop, 7, 0, third, 'neutral')]), []);
      });

      test('strikes badly hurt too', () {
        final whole = unit(UnitType.soldierTroop, 6, 0, me, 'lookout');
        final hurt = whole.copyWith(combatCapability: whole.combatCapability!.copyWith(currentHealth: 1));
        expectTurn(world(lookout: hurt, units: [enemy(7)]), [pos(7, 0)]);
      });

      test('an archer strikes as far as it shoots', () {
        expectTurn(world(lookout: unit(UnitType.archer, 6, 0, me, 'lookout'), units: [enemy(8)]), [pos(8, 0)]);
      });

      test('would stand idle without the part', () {
        AiExperiment.off.add('lookoutStrike');
        expectTurn(world(units: [enemy(7)]), []);
      });

      if (!profile.arsenal.usesGas) {
        test('fires no gas, which this level does not use', () {
          final gas = unit(UnitType.gasArtillery, 6, 0, me, 'lookout');
          expect(play(world(lookout: gas, units: [enemy(8)]), profile).$1, isEmpty);
        });
      }
    });
  }

  test('with an army of forty two frontier cities have a lookout, and both strike', () {
    final s = world(
      cities: [
        Building.create(BuildingType.cityCenter, pos(0, -14), ownerID: me),
        Building.create(BuildingType.cityCenter, pos(16, -14), ownerID: other),
      ],
      units: [
        unit(UnitType.soldierTroop, 6, -14, me, 'second'),
        for (var i = 0; i < 40; i++) unit(UnitType.soldierTroop, -2, 0, me, 'army$i'),
        enemy(7),
        enemy(7, y: -14, id: 'theirs too'),
      ],
    );
    expect(play(s, AiLevels.easy).$1, [pos(7, 0)]);
    expect(play(s, AiLevels.easy, who: 'second').$1, [pos(7, -14)]);
  });
}
