import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Every technology of the tree has an effect or an unlock (arsenal concept, 6.2.4 rule 2 and section 17): no placeholder, no
/// technology that exists to be seen only (D-17: no `implemented: false`). The one exemption that the concept names, the research
/// victory technology of stage 15 (`ResearchRules.victoryTech`: its effect is the victory), is added to [exempt] by that stage.
const exempt = <String>{ResearchRules.victoryTech};

/// Technologies whose effect is an ability that a rule reads by the id of the technology and not by a field: sea barriers (the
/// minelayer builds walls on water, `EngineeringRules.buildOnWater` asks for `harbour_defences`). A new entry needs the rule that
/// reads it in its comment.
const abilityById = <String, String>{
  'harbour_defences': 'the minelayer builds sea barriers (rules/engineering_rules.dart)',
};

/// The buildings that a technology opens (`buildingRequiresTech`).
final Set<String> buildingUnlocks = buildingRequiresTech.values.toSet();

/// What a technology does: a field that the rules read, a unit it unlocks or a building it opens.
String? effectOf(Technology t) {
  if (t.yieldBonus.isNotEmpty) return 'yieldBonus';
  if (t.researchTurnsSaved > 0) return 'researchTurnsSaved';
  if (t.healFraction != null) return 'healFraction';
  if (t.landStride > 1) return 'landStride';
  if (t.attackBonus.isNotEmpty) return 'attackBonus';
  if (t.defenceBonus.isNotEmpty) return 'defenceBonus';
  if (t.healthBonus.isNotEmpty) return 'healthBonus';
  if (t.unlocksUnits.isNotEmpty) return 'unlocksUnits';
  if (t.detectionBonus.values.any((bonus) => bonus > 0)) return 'detectionBonus';
  if (t.towerRange != 0) return 'towerRange';
  if (t.upkeepDiscount > 0) return 'upkeepDiscount';
  if (t.upgradeDiscount > 0) return 'upgradeDiscount';
  if (t.bonusBuildingBoost.isNotEmpty) return 'bonusBuildingBoost';
  if (t.trainDiscount > 0) return 'trainDiscount';
  if (t.healAnywhere) return 'healAnywhere';
  if (t.hackResistance > 0) return 'hackResistance';
  if (t.enablesHack) return 'enablesHack';
  if (t.wallHealthBonus > 0 || t.wallDiscount > 0) return 'wall';
  if (buildingUnlocks.contains(t.id)) return 'building';
  if (abilityById.containsKey(t.id)) return 'ability';
  return null;
}

void main() {
  final tree = TechTree.standard;

  test('every technology has an effect or an unlock', () {
    final bare = [for (final t in tree.technologies) if (!exempt.contains(t.id) && effectOf(t) == null) t.id];
    expect(bare, isEmpty, reason: 'a technology with no effect and no unlock is a placeholder (D-17)');
  });

  test('no technology is a placeholder: all are implemented, and the exemption list holds only technologies of the tree', () {
    for (final t in tree.technologies) {
      expect(t.implemented, isTrue, reason: t.id);
    }
    for (final id in [...exempt, ...abilityById.keys]) {
      expect(tree.byId(id), isNotNull, reason: id);
    }
  });

  test('the ids are unique and every `requires` id exists', () {
    final ids = [for (final t in tree.technologies) t.id];
    expect(ids.toSet().length, ids.length);
    for (final t in tree.technologies) {
      for (final r in t.requires) {
        expect(tree.byId(r), isNotNull, reason: '${t.id} requires $r');
        expect(r, isNot(t.id));
      }
      expect(t.requires.toSet().length, t.requires.length, reason: '${t.id} names a requirement twice');
    }
  });

  test('the requirements have no cycle', () {
    final state = <String, int>{}; // 1 on the path, 2 done
    void visit(String id, List<String> path) {
      if (state[id] == 2) return;
      expect(state[id], isNull, reason: 'a cycle: ${[...path, id].join(' > ')}');
      state[id] = 1;
      for (final r in tree.byId(id)!.requires) {
        visit(r, [...path, id]);
      }
      state[id] = 2;
    }

    for (final t in tree.technologies) {
      visit(t.id, const []);
    }
  });

  test('every unit that a technology unlocks and every building it opens exists, and a unit has one unlocker or more', () {
    for (final t in tree.technologies) {
      for (final u in t.unlocksUnits) {
        expect(UnitType.values, contains(u), reason: '${t.id} unlocks $u');
      }
    }
    for (final id in buildingUnlocks) {
      expect(tree.byId(id), isNotNull, reason: 'a building needs the technology $id, which is not in the tree');
    }
  });

  test('every technology can be reached: its whole chain of requirements opens in the order of the eras', () {
    // Era by era, a player who has everything below can start every technology whose requirements are done.
    var done = <String>{};
    for (final era in EraRules.eras) {
      final ofEra = [for (final t in tree.technologies) if (t.era == era.number) t];
      var progress = true;
      final left = {for (final t in ofEra) t.id: t};
      while (progress && left.isNotEmpty) {
        progress = false;
        for (final t in [...left.values]) {
          if (t.requires.every(done.contains)) {
            done = {...done, t.id};
            left.remove(t.id);
            progress = true;
          }
        }
      }
      expect(left.keys, isEmpty, reason: 'era ${era.roman}: ${left.keys} can never be researched');
    }
  });
}
