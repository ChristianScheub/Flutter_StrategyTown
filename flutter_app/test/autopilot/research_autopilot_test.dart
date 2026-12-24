import 'package:flutter_city_frontend/services/autopilot/research_planner.dart';
import 'package:flutter_city_frontend/services/autopilot/research_runner.dart';
import 'package:flutter_city_frontend/services/autopilot/research_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

const me = 'player';

GameState rich(GameState s) => s.updatePlayerResources(
    me,
    s.getPlayerResources(me).addMultiple({
      ResourceType.wood: 100000,
      ResourceType.stone: 100000,
      ResourceType.iron: 100000,
      ResourceType.food: 100000,
    }));

GameState withLab({int universities = 1}) {
  final s = world(testMap(), [], buildings: [
    Building.create(BuildingType.library, const Position(x: 3, y: 3), ownerID: me),
    for (var i = 0; i < universities; i++)
      Building.create(BuildingType.university, Position(x: 5 + i * 2, y: 5), ownerID: me),
  ]);
  return rich(s);
}

GameState knowing(GameState s, Iterable<String> ids) => s.copyWith(research: {
      ...s.research,
      me: s.researchOf(me).copyWith(completed: {...s.researchOf(me).completed, ...ids}),
    });

/// Researches the first pick again and again until the autopilot has nothing
/// left; returns the state and what was researched, in order.
(GameState, List<String>) playOut(GameState s, ResearchSettings settings) {
  final done = <String>[];
  for (var picks = ResearchPlanner.ranked(s, me, settings); picks.isNotEmpty; picks = ResearchPlanner.ranked(s, me, settings)) {
    done.add(picks.first.tech.id);
    s = knowing(s, [picks.first.tech.id]);
  }
  return (s, done);
}

Set<String> chainOf(String id) => {
      id,
      for (final q in TechTree.standard.byId(id)!.requires) ...chainOf(q),
    };

void main() {
  const on = ResearchSettings(enabled: true);

  test('settings: default off, json round trip, junk falls back', () {
    expect(ResearchSettings.off.enabled, isFalse);
    expect(ResearchSettings.off.mastery, isFalse);
    expect(ResearchSettings.off.buildMore, isFalse);
    const s = ResearchSettings(enabled: true, goal: ResearchGoal.era, era: 3, pickGift: true, mastery: true);
    expect(ResearchSettings.fromJson(s.toJson()), s);
    expect(ResearchSettings.fromJson('x'), ResearchSettings.off);
    expect(ResearchSettings.fromJson({'era': 99, 'goal': 'nope'}).era, 2);
  });

  test('without a library nothing is planned', () {
    final s = rich(world(testMap(), [], buildings: [Building.create(BuildingType.university, const Position(x: 5, y: 5), ownerID: me)]));
    expect(ResearchPlanner.ranked(s, me, on), isEmpty);
  });

  test('the plan fills every free university with a different technology', () {
    final s = withLab(universities: 2);
    final steps = ResearchPlanner.steps(s, me, on);
    final started = steps.map((e) => e.$1).whereType<StartResearch>().toList();
    expect(started.length, 2);
    expect(started[0].techId, isNot(started[1].techId));
    expect(started[0].universityId, isNot(started[1].universityId));
  });

  test('the first pick is the star of the tree (recommended path)', () {
    final s = withLab();
    final first = ResearchPlanner.ranked(s, me, on).first;
    expect(first.reason, 'recommended');
  });

  test('goal: one technology only takes what leads there', () {
    final s = withLab();
    final target = TechTree.standard.technologies.firstWhere((t) => t.implemented && t.requires.isNotEmpty);
    final closure = <String>{};
    void walk(String id) {
      if (!closure.add(id)) return;
      for (final q in TechTree.standard.byId(id)!.requires) {
        walk(q);
      }
    }

    walk(target.id);
    final ranked = ResearchPlanner.ranked(s, me, ResearchSettings(enabled: true, goal: ResearchGoal.tech, techId: target.id));
    expect(ranked, isNotEmpty);
    for (final p in ranked) {
      expect(closure, contains(p.tech.id));
    }
  });

  test('goal: one technology also opens the eras on the way', () {
    final tree = TechTree.standard;
    for (final target in tree.technologies.where((t) => t.implemented)) {
      final (s, done) = playOut(withLab(), ResearchSettings(enabled: true, goal: ResearchGoal.tech, techId: target.id));
      expect(s.researchOf(me).completed, contains(target.id), reason: target.id);
      // Not much beyond the chain, the keys and what 60% of each era takes
      // (a filler of a later era can bring a requirement of an earlier one).
      final needed = {...chainOf(target.id), for (var e = 1; e < target.era; e++) ...chainOf(TechTree.eraKeys[e]!)};
      for (var e = 1; e <= tree.maxEra; e++) {
        final quota = e < target.era ? (tree.technologies.where((t) => t.era == e).length * TechTree.eraProgress).ceil() : 0;
        final must = needed.where((id) => tree.byId(id)!.era == e).length;
        final got = done.where((id) => tree.byId(id)!.era == e).length;
        expect(got, lessThanOrEqualTo((quota > must ? quota : must) + 2), reason: '${target.id}: era $e');
      }
    }
  });

  test('goal: a technology behind a closed era keeps researching once its chain is done', () {
    final tree = TechTree.standard;
    final target = tree.byId('fighters')!;
    // Era III: eras I and II are open, five of era III and the whole chain up to it are known.
    final three = [for (final t in tree.technologies) if (t.era < 3) t.id];
    final chain = [for (final id in chainOf(target.id)) if (tree.byId(id)!.era == 3) id];
    final s = knowing(withLab(), [...three, ...chain]);
    expect(ResearchRules.eraUnlocked(s, me, 4), isFalse);
    final ranked = ResearchPlanner.ranked(s, me, ResearchSettings(enabled: true, goal: ResearchGoal.tech, techId: target.id));
    expect(ranked, isNotEmpty);
    expect(ranked.every((p) => p.tech.era == 3), isTrue);
  });

  test('goal: an era is reached without getting stuck', () {
    for (var era = 2; era <= TechTree.standard.maxEra; era++) {
      final (s, _) = playOut(withLab(), ResearchSettings(enabled: true, goal: ResearchGoal.era, era: era));
      expect(EraRules.eraOf(s, me), era);
    }
  });

  test('goal: an era already reached gives nothing', () {
    final s = withLab();
    expect(ResearchPlanner.ranked(s, me, const ResearchSettings(enabled: true, goal: ResearchGoal.era, era: 1)), isEmpty);
  });

  test('the same state gives the same plan', () {
    final s = withLab(universities: 2);
    String sig() => ResearchPlanner.steps(s, me, on).map((e) => '${e.$1.type}:${e.$2}').join('|');
    expect(sig(), sig());
  });

  group('the runner', () {
    ResearchRunner runnerFor(GameState Function() read, GameState Function(GameState) set) =>
        ResearchRunner(read: read, dispatch: (c) {
          final r = executeCommand(read(), c);
          if (r.ok) set(r.state);
          return r;
        }, schedule: (f) => f());

    test('switching on starts research at once, once a turn; off does nothing', () {
      var s = withLab();
      final runner = runnerFor(() => s, (n) => s = n);
      runner.update(const ResearchSettings(enabled: false, goal: ResearchGoal.era));
      expect(s.researchOf(me).active, isEmpty);
      runner.update(on);
      expect(s.researchOf(me).active.length, 1);
      expect(runner.last, isNotEmpty);
    });

    test('paused does nothing', () {
      var s = withLab();
      final runner = runnerFor(() => s, (n) => s = n)..paused = true;
      runner.update(on);
      expect(s.researchOf(me).active, isEmpty);
    });

    test('a university the player started by hand is left alone', () {
      var s = withLab();
      final uni = s.buildings.firstWhere((b) => b.type == BuildingType.university);
      final tech = ResearchPlanner.ranked(s, me, on).first.tech;
      s = applyAll(s, [StartResearch(me, uni.id, tech.id)]);
      final runner = runnerFor(() => s, (n) => s = n);
      runner.update(on);
      expect(s.researchOf(me).active.length, 1);
    });

    test('a pending era gift is picked only when asked for', () {
      var s = withLab();
      final r = s.researchOf(me);
      s = s.copyWith(research: {...s.research, me: r.copyWith(giftsPending: 1)});
      expect(ResearchPlanner.steps(s, me, on).any((e) => e.$1 is ChooseEraGift), isFalse);
      expect(ResearchPlanner.steps(s, me, const ResearchSettings(enabled: true, pickGift: true)).any((e) => e.$1 is ChooseEraGift), isTrue);
    });
  });
}
