import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// What every mission of the First World War says the same way.

/// What Foch's armies know: the technologies of era IV they start with. Everything after that era stays closed.
const ww1Techs = {
  'bronze_weapons', 'ironworking', 'drill', 'masonry', 'writing', 'mathematics', 'gunpowder', 'artillery',
  'rifled_weapons', 'sharpshooters', 'machine_guns', 'heavy_ordnance', 'combustion', 'motorisation',
  'protective_equipment', 'airships', 'steel_hulls',
};

final Locks ww1Locks = Locks(techs: {for (final t in TechTree.standard.technologies) if (t.era > 4) t.id});

/// Food of the computer sides: they never starve before the round limit.
const enemyFood = 99999;

/// [count] units of [type] in rows of [wide] from ([x], [y]), row by row downwards.
List<Piece> block(UnitType type, int x, int y, int count, {int wide = 4, String? tag}) =>
    [for (var i = 0; i < count; i++) Piece.unit(type, x + i % wide, y + i ~/ wide, tag: tag)];

/// The same places for a `Spawn`.
List<(UnitType, int, int)> wave(UnitType type, int x, int y, int count, {int wide = 4}) =>
    [for (var i = 0; i < count; i++) (type, x + i % wide, y + i ~/ wide)];

/// The player's army: [count] units of [type] tagged as part of it.
List<Piece> army(UnitType type, int x, int y, int count, {int wide = 4}) => block(type, x, y, count, wide: wide, tag: 'army');

/// A wall line down the column [x], with the rows [gaps] left open.
List<Piece> wallLine(int x, int top, int bottom, {Set<int> gaps = const {}}) =>
    [for (var y = top; y <= bottom; y++) if (!gaps.contains(y)) wall(x, y)];
