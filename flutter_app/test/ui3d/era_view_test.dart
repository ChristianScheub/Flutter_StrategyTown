import 'package:flutter_city_frontend/ui3d/hud/era_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  final tree = TechTree.standard;

  group('the gate to the next era', () {
    test('counts the technologies against 60% and names the key technology', () {
      final three = eraIds(3).where((t) => t != 'engineering').toList();
      final s = eraWorld(research: {'h': {...upToEra(2), ...three.take(4)}});
      final gate = EraView.gateOf(s, 'h', 3)!;
      final total = eraIds(3).length;
      expect(gate.total, total);
      expect(gate.have, 4);
      expect(gate.needed, (total * 0.6).ceil());
      expect(gate.percent, (4 * 100 / total).round());
      expect(gate.goalPercent, 60);
      expect(gate.key!.id, 'engineering');
      expect(gate.open, isFalse);
    });

    test('opens with 60% including the key technology, not with the percentage alone', () {
      final three = eraIds(3).where((t) => t != 'engineering').toList();
      final noKey = eraWorld(research: {'h': {...upToEra(2), ...three.take(9)}});
      expect(EraView.gateOf(noKey, 'h', 3)!.open, isFalse, reason: 'the key technology is missing');
      final withKey = eraWorld(research: {'h': {...upToEra(2), ...three.take((eraIds(3).length * 0.6).ceil() - 1), 'engineering'}});
      final gate = EraView.gateOf(withKey, 'h', 3)!;
      expect(gate.have, (eraIds(3).length * 0.6).ceil());
      expect(gate.open, isTrue);
      expect(gate.keyDone, isTrue);
      expect(EraRules.eraOf(withKey, 'h'), 4);
    });

    test('the last era has no gate (nothing follows it)', () {
      expect(EraView.gateOf(eraWorld(), 'h', tree.maxEra), isNull);
    });

    test('the era before the last one has a gate to it, with radar as its key technology', () {
      final before = tree.maxEra - 1;
      final ids = eraIds(before);
      final need = (ids.length * TechTree.eraProgress).ceil();
      final s = eraWorld(research: {'h': {...upToEra(before - 1), 'radar', ...ids.where((id) => id != 'radar').take(need - 2)}});
      final gate = EraView.gateOf(s, 'h', before)!;
      expect(gate.next, tree.maxEra);
      expect(gate.key!.id, 'radar');
      expect(gate.keyDone, isTrue);
      expect(gate.needed, need);
      expect(gate.have, need - 1);
      expect(gate.open, isFalse);
      final open = eraWorld(research: {'h': {...upToEra(before - 1), 'radar', ...ids.where((id) => id != 'radar').take(need - 1)}});
      expect(EraView.gateOf(open, 'h', before)!.open, isTrue);
      expect(EraRules.eraOf(open, 'h'), tree.maxEra);
    });
  });

  group('the recommended technology', () {
    test('is the key technology of the own era while it can be started', () {
      // Era II is the player\'s era; ironworking is its key technology.
      final s = eraWorld(research: {'h': upToEra(1)});
      expect(EraRules.eraOf(s, 'h'), 2);
      final star = EraView.recommended(s, 'h');
      expect(star, 'ironworking');
      expect(TechTree3D.statusOf(s, 'h', tree.byId(star!)!), TechStatus.available);
    });

    test('else the technology that catching up shortens most, else the shortest', () {
      // Without the key technology available: era III, engineering is locked behind artillery.
      final s = eraWorld(research: {
        'h': upToEra(2),
        'c': {...upToEra(2), ...eraIds(3)},
      }, fog: false);
      final star = EraView.recommended(s, 'h')!;
      final t = tree.byId(star)!;
      expect(TechTree3D.statusOf(s, 'h', t), TechStatus.available);
      final saved = EraView.timeOf(s, 'h', t);
      // No other available technology of the era saves more rounds.
      for (final other in tree.technologies.where((x) => x.era == 3 && TechTree3D.statusOf(s, 'h', x) == TechStatus.available)) {
        final o = EraView.timeOf(s, 'h', other);
        if (tree.byId('engineering') == other) continue;
        expect(o.base - o.now, lessThanOrEqualTo(saved.base - saved.now));
      }
    });

    test('in the last era, which has no key technology, it is the first technology that can be started', () {
      final s = eraWorld(research: {'h': upToEra(tree.maxEra - 1)});
      expect(EraRules.eraOf(s, 'h'), tree.maxEra);
      expect(EraView.recommended(s, 'h'), 'computers', reason: 'the only technology of the era that has its requirements');
    });

    test('is null when nothing can be started', () {
      final all = {for (final t in tree.technologies) if (t.implemented) t.id};
      expect(EraView.recommended(eraWorld(research: {'h': all}), 'h'), isNull);
    });
  });

  group('catch-up', () {
    test('a technology a seen rival knows takes 30% less, an ally 50%; the cost stays', () {
      final tech = tree.byId(eraIds(3).first)!;
      final base = eraWorld(research: {'h': upToEra(2), 'a': upToEra(3)});
      final seen = EraView.timeOf(base, 'h', tech);
      expect(seen.catchUp, CatchUp.rival);
      expect(seen.now, lessThan(seen.base));
      expect(EraView.catchUpLabel(seen.catchUp), 'seen: −30%');
      final none = EraView.timeOf(eraWorld(), 'h', tech);
      expect(none.catchUp, CatchUp.none);
      expect(none.now, none.base);
      expect(EraView.catchUpLabel(none.catchUp), isNull);
    });

    test('with fog of war a rival that is not seen gives no catch-up and is not listed', () {
      final tech = tree.byId(eraIds(3).first)!;
      final s = eraWorld(research: {'h': upToEra(2), 'a': upToEra(3)}, fog: true);
      expect(EraRules.visibleRivals(s, 'h'), isEmpty);
      expect(EraView.timeOf(s, 'h', tech).catchUp, CatchUp.none);
      expect(EraView.knownBy(s, 'h', tech.id), isEmpty);
    });
  });

  group('the comparison of eras', () {
    test('lists the player first and every rival with era, technologies and the way on', () {
      final s = eraWorld(research: {'h': upToEra(2), 'a': upToEra(3), 'b': upToEra(1), 'c': upToEra(2)});
      final rows = EraView.standings(s, 'h');
      expect(rows.map((r) => r.id), ['h', 'a', 'b', 'c']);
      // All of an era researched opens the next one.
      expect(rows.map((r) => r.era), [3, 4, 2, 3]);
      expect(rows.first.techs, upToEra(2).length);
      expect(rows[1].next, 5);
      expect(EraView.against(rows.first, rows[1]), 1);
      expect(EraView.against(rows.first, rows[2]), -1);
      expect(EraView.against(rows.first, rows[3]), 0);
    });

    test('with fog of war a rival out of sight shows nothing but its name', () {
      final s = eraWorld(research: {'a': upToEra(4)}, fog: true);
      final a = EraView.standings(s, 'h').firstWhere((r) => r.id == 'a');
      expect(a.seen, isFalse);
      expect(a.era, isNull);
      expect(a.techs, isNull);
      expect(EraView.markOf(s, 'h', 'a'), isNull);
      expect(EraView.markOf(s, 'h', 'h'), 'III');
    });

    test('without fog the era marks of all players are shown', () {
      final s = eraWorld(research: {'a': upToEra(3)});
      expect(EraView.markOf(s, 'h', 'a'), 'IV');
      expect(EraView.markOf(s, 'h', 'b'), 'III');
    });
  });
}
