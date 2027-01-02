import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/ai_units.dart';

/// The comparison of the unit mix (arsenal concept 6.5, PR 0.3d): it fails only for a legacy role that moves by more
/// than 10 points or for a ship or an aircraft of a new type.

Map<String, dynamic> level(Map<String, num> shares, {List<String> outside = const []}) => {
      'total': 100,
      'trained': <String, int>{},
      'roleShare': {for (final r in CombatRole.values) r.name: shares[r.name] ?? 0},
      'outsideLegacyShipsAndAircraft': outside,
    };

Map<String, dynamic> mix(Map<String, dynamic> veryEasy, Map<String, dynamic> easy) => {
      'levels': {'veryEasy': veryEasy, 'easy': easy},
    };

void main() {
  final base = mix(level({'footman': 30, 'ranged': 30, 'none': 40}), level({'footman': 20, 'ranged': 35, 'siege': 5, 'none': 40}));

  group('the unit mix comparison', () {
    test('the same mix has no problem', () {
      expect(problemsOf(base, base), isEmpty);
    });

    test('a legacy role may move by 10 points, not by more', () {
      final within = mix(level({'footman': 40, 'ranged': 30, 'none': 30}), base['levels']['easy'] as Map<String, dynamic>);
      expect(problemsOf(within, base), isEmpty, reason: 'footman +10.0 and none -10.0 are on the border of the band');
      final over = mix(level({'footman': 40.1, 'ranged': 30, 'none': 29.9}), base['levels']['easy'] as Map<String, dynamic>);
      expect(problemsOf(over, base), contains(startsWith('veryEasy: role footman')));
      expect(problemsOf(over, base), contains(startsWith('veryEasy: role none')), reason: 'none moved by 10.1 too');
    });

    test('a role that only new types have is not gated', () {
      final pikes = mix(level({'footman': 30, 'ranged': 30, 'none': 40, 'pikeman': 60}), base['levels']['easy'] as Map<String, dynamic>);
      expect(CombatRole.pikeman, isIn(CombatRole.values));
      expect(legacyRoles, isNot(contains(CombatRole.pikeman)));
      expect(problemsOf(pikes, base), isEmpty);
    });

    test('a ship or an aircraft of a new type is a problem, whatever the shares are', () {
      final cut = mix(base['levels']['veryEasy'] as Map<String, dynamic>, level({'footman': 20, 'ranged': 35, 'siege': 5, 'none': 40}, outside: ['submarine']));
      expect(problemsOf(cut, base).single, contains('submarine'));
    });

    test('the legacy types are the first 31 and their roles are the ones of the table', () {
      expect(legacyTypes, hasLength(31));
      expect(legacyRoles, {
        CombatRole.cavalry, CombatRole.footman, CombatRole.ranged, CombatRole.siege, CombatRole.armour,
        CombatRole.warship, CombatRole.fighter, CombatRole.bomber, CombatRole.none,
      });
      expect(band, 10.0);
    });
  });

  group('--versus: what each level trains against an enemy army in sight (stage 1, the counter picker)', () {
    Map<String, int> train(String enemy, AiDifficulty l) => versus(enemy, l);

    test('against cavalry Medium and up train pikemen (and machine-gun teams), Very easy and Easy train neither', () {
      for (final l in [AiDifficulty.medium, AiDifficulty.hardRules, AiDifficulty.mediumEnhanced]) {
        final pikes = versus('cavalry', l, techs: const ['pike_formations', 'cavalry_doctrine', 'artillery']);
        expect(pikes['pikeman'], greaterThan(0), reason: l.name);
        // (without the mechanised infantry, which takes the place of the machine-gun team)
        final t = versus('cavalry', l, techs: const ['pike_formations', 'machine_guns', 'cavalry_doctrine', 'artillery']);
        expect(t['machineGunTeam'], greaterThan(0), reason: l.name);
        expect(t['pikeman'] ?? 0, 0, reason: '${l.name}: the machine-gun team has taken the place of the pikeman');
        expect(t['knight'] ?? 0, 0, reason: l.name);
      }
      for (final l in [AiDifficulty.veryEasy, AiDifficulty.easy]) {
        final t = train('cavalry', l);
        expect(t['pikeman'] ?? 0, 0, reason: l.name);
        expect(t['machineGunTeam'] ?? 0, 0, reason: l.name);
      }
    });

    test('against armour they train anti-armour units, against aircraft the mobile flak', () {
      for (final l in [AiDifficulty.medium, AiDifficulty.hardRules]) {
        expect(train('armour', l)['tankDestroyer'], greaterThan(0), reason: l.name);
        expect(train('air', l)['mobileFlak'], greaterThan(0), reason: l.name);
      }
      expect(train('air', AiDifficulty.easy)['mobileFlak'] ?? 0, 0, reason: 'at ArsenalSkill.none the list is strongest first, as before');
    });

    test('the same state gives the same answer twice', () {
      expect(train('cavalry', AiDifficulty.medium), train('cavalry', AiDifficulty.medium));
    });
  });
}
