// Waiting units of one trigger that stand together share one name sign, and it covers nobody else.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/waiting_units.dart';
import 'package:flutter_city_frontend/ui3d/widgets/waiting_mark.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

WaitingUnit _unit(int x, int y, {String trigger = 'a', String name = 'Numidians'}) =>
    WaitingUnit(trigger: trigger, type: UnitType.rider, place: Position(x: x, y: y), name: name);

/// The map's projection at zoom 1: 64 by 32 per tile.
Offset _ground(Position p) => Offset((p.x - p.y) * 32.0, (p.x + p.y) * 16.0);

void main() {
  test('those that touch share a sign; parts that do not, other triggers and other names have their own', () {
    final groups = WaitingUnit.groups(
        [_unit(0, 0), _unit(1, 0), _unit(5, 5), _unit(2, 1), _unit(1, 1, trigger: 'b'), _unit(0, 1, name: 'Mago')]);
    expect([for (final g in groups) g.length]..sort(), [1, 1, 1, 3]);
  });

  test('the sign of a group stands under its middle; a single one keeps its place', () {
    final group = [_unit(2, 2), _unit(3, 2), _unit(4, 2)];
    final (_, rect) = waitingSigns([group], _ground, (_) => 80, 1).single;
    expect(rect.center.dx, closeTo(_ground(const Position(x: 3, y: 2)).dx, 0.1));
    expect(rect.top, greaterThan(_ground(const Position(x: 4, y: 2)).dy));
    final (_, single) = waitingSigns([[_unit(2, 2)]], _ground, (_) => 80, 1).single;
    expect(single.center, _ground(const Position(x: 2, y: 2)).translate(0, 30));
  });

  test('it moves down off a figure that is not its own, and off another sign, however near the map is', () {
    final group = [_unit(2, 2), _unit(3, 2)];
    final below = _unit(3, 3, trigger: 'b', name: 'Mago');
    for (final zoom in const [.6, 1.0, 1.8, 4.0]) {
      Offset ground(Position p) => _ground(p) * zoom;
      final signs = waitingSigns([group, [below]], ground, (_) => 80, zoom);
      final shared = signs.firstWhere((s) => s.$1.length == 2).$2, other = signs.firstWhere((s) => s.$1.length == 1).$2;
      expect(shared.overlaps(other), isFalse, reason: 'sign at $zoom');
      final at = ground(below.place);
      expect(shared.overlaps(Rect.fromLTRB(at.dx - 14 * zoom, at.dy - 26 * zoom, at.dx + 14 * zoom, at.dy + 2 * zoom)), isFalse,
          reason: 'figure at $zoom');
    }
  });
}
