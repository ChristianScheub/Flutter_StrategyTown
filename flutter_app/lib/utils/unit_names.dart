// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/engine_texts.dart';

/// The name of [type], for [count] of them ("1 Knight", "33 Knights"): in the language of [context], else in English
/// (for the sentences that are still put together in English).
String troopName(UnitType type, int count, {BuildContext? context}) => type.nameIn(context, count: count);

/// A short name for a group of units by kind, the largest first:
/// "33 Knights + 2 Archers", "40 Musketeers + 12 Knights + 3 more".
String armyName(Iterable<Unit> units, {BuildContext? context}) {
  final byType = <UnitType, int>{};
  for (final u in units) {
    byType[u.type] = (byType[u.type] ?? 0) + 1;
  }
  if (byType.isEmpty) return namedText(context, 'common:noUnits', 'No units');
  final kinds = byType.entries.toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.index.compareTo(b.key.index));
  final shown = [for (final e in kinds.take(2)) '${e.value} ${troopName(e.key, e.value, context: context)}'];
  final rest = kinds.skip(2).fold<int>(0, (n, e) => n + e.value);
  return [
    ...shown,
    if (rest > 0) namedText(context, 'common:moreUnits', '$rest more', args: {'count': rest})
  ].join(' + ');
}

/// "(3, −12)": a tile as the player reads it.
String tileText(Position p) => '(${p.x}, ${p.y})';
