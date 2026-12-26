import 'package:game_core/game_core.dart';

import '../mission_kit.dart';

/// What every mission of the First World War says the same way.

/// Everything that was known before [era]: a start in [era] knows all of it, or the game would take it for an older one.
Set<String> erasBefore(int era) => {for (final t in TechTree.standard.technologies) if (t.era < era) t.id};

/// What Foch's armies know: the eras before the industrial one and what their war is fought with. No more of era IV, and
/// not its key technology (electricity): so the game starts in IV and not already on the way out of it.
final ww1Techs = {
  ...erasBefore(4),
  'rifled_weapons', 'sharpshooters', 'machine_guns', 'heavy_ordnance', 'combustion', 'motorisation', 'airships',
  'chemical_weapons', 'protective_equipment',
};

final Locks ww1Locks = Locks(techs: {for (final t in TechTree.standard.technologies) if (t.era > 4) t.id});

/// True once the group [tag] has been shot at while no troops of the player stand [before] it: guns with nobody to cover
/// them. A garrison answers that with a sortie, so none is shot to pieces from afar.
Condition gunsAlone(String tag, Area before) => AllOf([
      GroupStruck({tag}),
      Not(Units(types: const {UnitType.soldierTroop, UnitType.machineGunTeam, UnitType.dragoon, UnitType.tank, UnitType.armouredCar}, min: 6, area: before)),
    ]);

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
