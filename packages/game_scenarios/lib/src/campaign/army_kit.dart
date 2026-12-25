import 'package:game_core/game_core.dart';

/// What the missions with whole armies share.

/// [n] units of [type] in rows of [width], from ([x], [y]) rightwards and downwards.
List<Piece> block(UnitType type, int x, int y, int n, {int width = 1, String? tag}) =>
    [for (var i = 0; i < n; i++) Piece.unit(type, x + i % width, y + i ~/ width, tag: tag)];

/// The places of a [Spawn], laid out like [block].
List<(UnitType, int, int)> wave(UnitType type, int x, int y, int n, {int width = 1}) =>
    [for (var i = 0; i < n; i++) (type, x + i % width, y + i ~/ width)];

/// The commander falls.
const commanderLost = Not(Units(types: {UnitType.commander}));
