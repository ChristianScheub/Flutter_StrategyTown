import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// Counts what the missions use today (section 2.1). Copy it to packages/game_scenarios/test/ and run it with
/// `dart run test/count_missions.dart`.
void main() {
  Campaign.install();
  var withScripted = 0, withOrders = 0, fog = 0, near5 = 0, remember = 0, remembering = 0;
  final sides = <String, int>{}, kinds = <String, int>{}, conditions = <String, int>{};
  final cityOwners = <String>[], distances = <int>[];
  void count(Map<String, int> into, String key) => into[key] = (into[key] ?? 0) + 1;
  for (final m in Campaign.missions) {
    final p = m.start as PlacedStart;
    if (p.fogOfWar) fog++;
    if (p.sides.any((s) => s.role != null)) withScripted++;
    for (final s in p.sides) {
      count(sides, !s.seat.isAi ? 'human' : s.role != null ? 'script ${s.role!.name}' : 'central AI (${s.seat.level})');
      if (s.role != null && s.pieces.any((x) => x.building == BuildingType.cityCenter)) {
        cityOwners.add('${m.id}/${s.seat.id}');
      }
    }
    final o = m.objectives!;
    if (o.orders.isNotEmpty) withOrders++;
    for (final x in o.orders) {
      count(kinds, '${x.behaviour.runtimeType}');
      count(conditions, x.when == null ? 'always' : '${x.when.runtimeType}');
    }
    final empty = o.allTriggers.where((t) => t.then.isEmpty).length;
    remember += empty;
    if (empty > 0) remembering++;
    Iterable<Position> units(Iterable<Side> of) =>
        of.expand((s) => s.pieces.where((x) => x.unit != null).map((x) => x.position));
    var nearest = 1 << 20;
    for (final a in units(p.sides.where((s) => s.role != null))) {
      for (final b in units(p.sides.where((s) => !s.seat.isAi))) {
        final d = a.manhattanDistance(b);
        if (d < nearest) nearest = d;
      }
    }
    if (nearest == 1 << 20) continue;
    distances.add(nearest);
    if (nearest <= 5) near5++;
  }
  distances.sort();
  print('missions ${Campaign.missions.length}, with script sides $withScripted, with orders $withOrders, fog $fog');
  print('sides $sides');
  print('orders $kinds, conditions $conditions');
  print('script sides with a city $cityOwners');
  print('triggers without an effect: $remember in $remembering missions');
  print('nearest enemy: ${distances.length} missions, median ${distances[distances.length ~/ 2]}, within 5 tiles $near5');
}
