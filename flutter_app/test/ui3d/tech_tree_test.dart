import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  final tree = TechTree.standard;

  test('every technology of an era gets its own place, after what it needs', () {
    for (final era in const [1, 2, 3]) {
      final techs = tree.technologies.where((t) => t.era == era).toList();
      final layout = TechLayout.of(techs);
      expect(layout.rects.length, techs.length);
      final rects = layout.rects.values.toList();
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          expect(rects[i].overlaps(rects[j]), isFalse, reason: 'era $era: two nodes overlap');
        }
      }
      for (final t in techs) {
        for (final r in t.requires) {
          final from = layout.rects[r];
          if (from == null) continue;
          expect(from.right, lessThan(layout.rects[t.id]!.left), reason: '${t.id} needs $r');
        }
      }
      for (final r in rects) {
        expect(r.right, lessThanOrEqualTo(layout.size.width));
        expect(r.bottom, lessThanOrEqualTo(layout.size.height));
      }
    }
  });

  test('the phone layout is narrower and keeps the same order', () {
    final techs = tree.technologies.where((t) => t.era == 1).toList();
    final wide = TechLayout.of(techs);
    final phone = TechLayout.of(techs, compact: true);
    expect(phone.size.width, lessThan(wide.size.width));
    expect(phone.label, TechLayout.compactLabelW);
    for (final t in techs) {
      expect(phone.rects[t.id]!.top, wide.rects[t.id]!.top, reason: t.id);
      expect(phone.rects[t.id]!.left, greaterThanOrEqualTo(phone.label));
    }
  });

  test('at the start the first technologies are available, the rest locked', () {
    final state = GameState(
      map: TileMap(),
      units: const [],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 1,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    for (final t in tree.technologies) {
      final s = TechTree3D.statusOf(state, 'player', t);
      if (!t.implemented) {
        expect(s, TechStatus.soon);
      } else if (t.era == 1 && t.requires.isEmpty) {
        expect(s, TechStatus.available, reason: t.id);
      } else {
        expect(s, isNot(TechStatus.researched));
      }
    }
  });
}
