import 'package:game_core/game_core.dart';


/// What the missions of Caesar's life share.

/// [n] units of [type] in a column downwards from ([x], [y]), in rows of [width] columns.
List<Piece> block(UnitType type, int x, int y, int n, {int width = 1, String? tag}) =>
    [for (var i = 0; i < n; i++) Piece.unit(type, x + i % width, y + i ~/ width, tag: tag)];

/// The commander falls.
const commanderLost = Not(Units(types: {UnitType.commander}));
