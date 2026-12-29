import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/covert_crossing.dart' show me, owner, pos, world;

GameState field(List<Unit> units, {bool war = false, List<Building> extra = const []}) {
  final s = world(units: units, extra: extra, war: war);
  var map = s.map;
  for (var x = -8; x <= 8; x++) {
    map = map.withTile(Tile(position: pos(x, 0), type: TileType.grass));
  }
  return s.copyWith(map: map);
}

void main() {
  setUp(() => GameRng.seed(1));
  test('all concealed land types forgo capture', () {
    for (final t in UnitType.values) {
      final spec = UnitSpecs.of(t);
      if (spec.domain == UnitDomain.land && spec.stealth != null) {
        expect(spec.captures, isFalse, reason: t.name);
      }
    }
  });

  for (final type in [UnitType.partisan, UnitType.rider]) {
    test('an undefended library against ${type.name}', () {
      final u = UnitFactory.createUnit(type, pos(-3, 0), ownerID: me);
      final library = Building.create(BuildingType.library, pos(-4, 0), ownerID: owner);
      final s = field([u], war: true, extra: [library]);
      final result = MovementRules.moveUnit(s, me, u.id, library.position);
      expect(result.ok, type == UnitType.rider, reason: result.error?.name);
      expect(result.state.buildings.singleWhere((b) => b.type == BuildingType.library).ownerID,
          type == UnitType.rider ? me : owner);
    });
  }

  test('exoskeletons do not let a partisan capture an undefended library', () {
    final partisan = UnitFactory.createUnit(UnitType.partisan, pos(-3, 0), ownerID: me);
    final library = Building.create(BuildingType.library, pos(-4, 0), ownerID: owner);
    final state = field([partisan], war: true, extra: [library])
        .copyWith(research: {me: const PlayerResearch(completed: {'exoskeletons'})});
    expect(MovementRules.strideOf(state, partisan), 2);
    expect(MovementRules.moveUnit(state, me, partisan.id, library.position).ok, isFalse);
  });

  test('declaring war cannot turn infiltrators into library capturers', () {
    final units = [for (final sign in [-1, 1]) UnitFactory.createUnit(UnitType.partisan, pos(sign * 3, 0), ownerID: me)];
    final libraries = [for (final sign in [-1, 1]) Building.create(BuildingType.library, pos(sign * 7, 0), ownerID: owner)];
    final declaration = DiplomacyRules.declareWar(field(units, extra: libraries), me, owner);
    expect(declaration.ok, isTrue, reason: declaration.error?.name);
    var s = declaration.state;
    for (var i = 0; i < units.length; i++) {
      final move = MovementRules.moveUnit(s, me, units[i].id, libraries[i].position);
      expect(move.ok, isFalse);
      s = move.state;
    }
    expect(s.buildings.where((b) => b.type == BuildingType.library).map((b) => b.ownerID), [owner, owner]);
  });

  test('closed borders require an explicit covert move', () {
    final u = UnitFactory.createUnit(UnitType.partisan, pos(-6, 0), ownerID: me);
    final s = field([u]);
    expect(MovementRules.moveUnit(s, me, u.id, pos(-4, 0)).error, ActionError.borderClosed);
    expect(MovementRules.moveUnit(s, me, u.id, pos(-4, 0), covert: true).ok, isTrue);
  });

  test('city range, counter-intelligence and adjacent sight', () {
    final stealth = UnitSpecs.of(UnitType.partisan).stealth!;
    for (final radius in [3, 5]) {
      final s = world(done: {if (radius == 5) owner: {'counter_intelligence'}});
      expect(StealthRules.detectedAt(s, {owner}, pos(-radius, 0), stealth), isTrue);
      expect(StealthRules.detectedAt(s, {owner}, pos(-radius - 1, 0), stealth), isFalse);
    }
    final s = field([UnitFactory.createUnit(UnitType.rider, pos(-7, 0), ownerID: owner)]);
    expect(StealthRules.detectedAt(s, {owner}, pos(-6, 0), stealth), isTrue);
    expect(StealthRules.detectedAt(s, {owner}, pos(-5, 0), stealth), isFalse);
  });
}
