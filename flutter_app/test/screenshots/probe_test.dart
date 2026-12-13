import 'package:flutter_city_frontend/widgets/founding_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'scenario.dart';

void main() {
  test('probe', () {
    final s = withHuman(playedGame(), 'ai_player_1');
    final cities = s.buildings.where((b) => b.type == BuildingType.cityCenter).toList();
    final settler = s.units.firstWhere((u) => u.ownerID == 'ai_player_1' && u.type == UnitType.settler);
    final out = StringBuffer();
    var best = 0;
    for (final c in cities.where((c) => c.ownerID == 'ai_player_1')) {
      for (var dx = -14; dx <= 14; dx++) {
        for (var dy = -14; dy <= 14; dy++) {
          final p = Position(x: c.position.x + dx, y: c.position.y + dy);
          if (!s.map.getTile(p).canBuildOn) continue;
          if (s.units.any((u) => u.position == p) || s.buildings.any((b) => b.position == p)) continue;
          if (BuildRules.cityGapKept(s, p)) continue;
          final u = settler.copyWith(position: p, actionsLeft: 2);
          final t = s.copyWith(units: [...s.units.where((x) => x.id != u.id), u]);
          final v = FoundingView.of(t, t, u, reach: MovementRules.validMoves(t, u));
          if (v == null) continue;
          if (v.sites.length > best) {
            best = v.sites.length;
            out.writeln('${p.x},${p.y} sites ${v.sites.length} near ${c.position.x},${c.position.y} msg ${v.messageAt(p)}');
          }
        }
      }
    }
    // ignore: avoid_print
    print('PROBE\n$out');
    // ignore: avoid_print
    print(cities.map((c) => '${c.ownerID}:${c.position.x},${c.position.y}').join(' '));
  });
}
