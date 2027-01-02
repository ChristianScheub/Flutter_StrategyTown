import 'package:game_core/game_core.dart';

const sweepIds = {'alexander_01','alexander_03','alexander_06','alexander_09','alexander_10','caesar_03','caesar_05','caesar_07','caesar_10','caesar_19','foch_10','ike_04','hannibal_01','hannibal_04','hannibal_06','napoleon_07','alexander_05','foundations_06','foundations_08','caesar_06','varga_05','varga_08','alexander_07','caesar_01','caesar_02','caesar_08','foch_01','foch_03','foch_04','genghis_06','genghis_08','ike_02','ike_07','ike_10','varga_10'};

int _range(UnitType t) => UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: 'x').combatCapability?.attackRange ?? 0;

int _d(Piece a, Piece b) => (a.x - b.x).abs() + (a.y - b.y).abs();

List<List<Piece>> _clusters(List<Piece> units) {
  final out = <List<Piece>>[];
  for (final u in units) {
    final near = [for (final c in out) if (c.any((v) => _d(u, v) <= 3)) c];
    final merged = [u, for (final c in near) ...c];
    out.removeWhere(near.contains);
    out.add(merged);
  }
  return out;
}

/// Every Stand of an enemy side becomes a garrison round its group and the forts beside it.
(List<Side>, Objectives) sweep(List<Side> sides, Objectives goals, List<War> wars) {
  final enemies = <String>{for (final w in wars) if (w.members.contains('you')) ...w.members}..remove('you');
  final player = sides.firstWhere((s) => s.seat.id == 'you');
  var reach = 0;
  for (final p in player.pieces) {
    final t = p.unit;
    if (t == null || UnitSpecs.of(t).domain != UnitDomain.land) continue;
    if (_range(t) > reach) reach = _range(t);
  }
  if (reach < 2) reach = 3;
  final orders = [...goals.orders];
  final result = <Side>[];
  var n = 0;
  for (final side in sides) {
    final id = side.seat.id;
    if (!enemies.contains(id)) {
      result.add(side);
      continue;
    }
    final walls = [for (final p in side.pieces) if (p.building == BuildingType.wall) p];
    final forts = [
      for (final p in side.pieces)
        if (p.building == BuildingType.fortress || p.building == BuildingType.defensiveTower) p
    ];
    Hold hold(List<Piece> units) {
      final all = [...units, for (final f in forts) if (units.any((u) => _d(u, f) <= 4)) f];
      var l = all.first.x, t = all.first.y, r = l, b = t;
      for (final p in all) {
        if (p.x < l) l = p.x;
        if (p.x > r) r = p.x;
        if (p.y < t) t = p.y;
        if (p.y > b) b = p.y;
      }
      final walled = walls.any((w) => units.any((u) => _d(u, w) <= 3));
      final ships = units.every((u) => UnitSpecs.of(u.unit!).domain == UnitDomain.water);
      final leash = walled ? 1 : ships ? 2 : (reach - 1).clamp(1, 4);
      return Hold(Area(l, t, r, b), leash: leash, meets: true);
    }

    final units = [for (final p in side.pieces) if (p.unit != null) p];
    for (var i = 0; i < orders.length; i++) {
      final o = orders[i];
      final b = o.behaviour;
      if (o.side != id || b is! Stand || b.holdFire) continue;
      final mine = [for (final u in units) if (o.groups == null || o.groups!.contains(u.tag)) u];
      if (mine.isEmpty) continue;
      orders[i] = Order(o.side, hold(mine), groups: o.groups, when: o.when, id: o.id, until: o.until);
    }
    final otherwise = goals.briefs[id]?.otherwise;
    if (otherwise is! Stand || otherwise.holdFire) {
      result.add(side);
      continue;
    }
    final pieces = [...side.pieces];
    for (final c in _clusters([for (final u in units) if (u.tag == null) u])) {
      final tag = '_g${n++}';
      for (final u in c) {
        pieces[pieces.indexOf(u)] = Piece.unit(u.unit!, u.x, u.y, tag: tag);
      }
      orders.add(Order(id!, hold(c), groups: {tag}));
    }
    for (final tag in {for (final u in units) if (u.tag != null) u.tag!}) {
      orders.add(Order(id!, hold([for (final u in units) if (u.tag == tag) u]), groups: {tag}));
    }
    result.add(Side(side.seat, pieces, role: side.role, brief: side.brief, techs: side.techs, stock: side.stock));
  }
  return (result, goals.withOrders(orders));
}
