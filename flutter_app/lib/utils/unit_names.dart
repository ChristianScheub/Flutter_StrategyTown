import 'package:flutter/widgets.dart' show BuildContext;
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../l10n/engine_texts.dart';

/// The name of [type], for [count] of them ("1 Knight", "33 Knights").
String troopName(UnitType type, int count) => type.nameIn(null, count: count);

/// What [units], all of [type], are called: by the name the mission of [state] gives them where it names them all
/// the same (see [Objectives.named]), else by their kind. [count] picks the plural, as in [UnitTypeTexts.nameIn].
String nameOfUnits(BuildContext? context, GameState state, UnitType type, Iterable<Unit> units, {int? count}) {
  final tags = {for (final u in units) ObjectiveLibrary.namedTagOf(state, u.id)};
  final kind = type.nameIn(context, count: count);
  final tag = tags.length == 1 ? tags.first : null;
  return tag == null ? kind : namedText(context, 'campaign:${state.scenario!.id}.unit.$tag', kind, count: count);
}

/// What [unit] is called, see [nameOfUnits].
String unitNameIn(BuildContext? context, GameState state, Unit unit) => nameOfUnits(context, state, unit.type, [unit]);

/// A short name for a group of units by kind, the largest first:
/// "33 Knights + 2 Archers", "40 Musketeers + 12 Knights + 3 more".
String armyName(Iterable<Unit> units, GameState state) {
  final byType = <UnitType, List<Unit>>{};
  for (final u in units) {
    (byType[u.type] ??= []).add(u);
  }
  if (byType.isEmpty) return tr('unitNames:none');
  final kinds = byType.entries.toList()
    ..sort((a, b) => b.value.length != a.value.length ? b.value.length.compareTo(a.value.length) : a.key.index.compareTo(b.key.index));
  final shown = [
    for (final e in kinds.take(2))
      '${e.value.length} ${nameOfUnits(null, state, e.key, e.value, count: e.value.length)}'
  ];
  final rest = kinds.skip(2).fold<int>(0, (n, e) => n + e.value.length);
  return [...shown, if (rest > 0) tr('unitNames:more', args: {'count': rest})].join(' + ');
}

/// "(3, −12)": a tile as the player reads it.
String tileText(Position p) => '(${p.x}, ${p.y})';
