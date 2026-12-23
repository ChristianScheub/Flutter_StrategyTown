import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';

/// The name of [type], for [count] of them ("1 Knight", "33 Knights").
String troopName(UnitType type, int count) {
  final name = UnitSpecs.of(type).name;
  if (count == 1) return name;
  return name.endsWith('s') || name.endsWith('y') ? name : '${name}s';
}

/// A short name for a group of units by kind, the largest first:
/// "33 Knights + 2 Archers", "40 Musketeers + 12 Knights + 3 more".
String armyName(Iterable<Unit> units) {
  final byType = <UnitType, int>{};
  for (final u in units) {
    byType[u.type] = (byType[u.type] ?? 0) + 1;
  }
  if (byType.isEmpty) return tr('unitNames:none');
  final kinds = byType.entries.toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.index.compareTo(b.key.index));
  final shown = [for (final e in kinds.take(2)) '${e.value} ${troopName(e.key, e.value)}'];
  final rest = kinds.skip(2).fold<int>(0, (n, e) => n + e.value);
  return [...shown, if (rest > 0) tr('unitNames:more', args: {'count': rest})].join(' + ');
}

/// "(3, −12)": a tile as the player reads it.
String tileText(Position p) => '(${p.x}, ${p.y})';
