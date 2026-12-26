import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/hud/part_news.dart';
import 'package:flutter_city_frontend/ui3d/render/place_signs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  setUpAll(Campaign.install);

  GameState at(String mission, {String? stage}) {
    final state = ScenarioStart.build(Campaign.byId(mission)!.resolve(const GameSetup()), worldSeed: 1).state;
    final progress = state.scenario!.objectives!;
    return stage == null ? state : state.copyWith(scenario: state.scenario!.withObjectives(progress.copyWith(stage: stage)));
  }

  test('Waterloo puts a sign on every place its texts speak of', () {
    final signs = PlaceSigns.of(at('napoleon_10'), (mission, place) => '$mission/$place');
    expect([for (final s in signs) s.name],
        [for (final p in ['hougoumont', 'lahaye', 'plancenoit', 'inn', 'mill']) 'napoleon_10/$p']);
  });

  test('every named place has its name in every language', () {
    final all = jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map<String, dynamic>;
    for (final mission in Campaign.missions) {
      for (final place in mission.objectives!.places) {
        for (final language in ['en', 'de']) {
          expect(((all[language]['campaign'][mission.id]['place'] ?? const {}) as Map)[place.id], isNotEmpty,
              reason: '$language ${mission.id} ${place.id}');
        }
      }
    }
  });

  test('the ground that counts is outlined in each part of Waterloo, and in no other great battle', () {
    String text(Area a) => '${a.left},${a.top},${a.right},${a.bottom}';
    List<String> areas(String stage) => [for (final a in PartNews.goalAreas(at('napoleon_10', stage: stage))) text(a)];
    expect(areas('farms'), ['24,2,32,10']);
    expect(areas('centre'), ['33,17,33,17']);
    expect(areas('home').toSet(), {'1,13,6,19'});
    expect(PartNews.goalAreas(at('napoleon_05')), isEmpty);
  });

  test('the ground stays outlined while the men stand there and the goal is still open', () {
    var state = at('napoleon_10', stage: 'farms');
    final army = {...state.scenario!.objectives!.tags['army']!};
    var put = 0;
    state = state.copyWith(units: [
      for (final u in state.units)
        army.contains(u.id) && put < 8 ? u.copyWith(position: Position(x: 24 + put % 4, y: 2 + put++ ~/ 4)) : u,
    ]);
    expect(put, 8);
    expect(PartNews.goalAreas(state), hasLength(1));
  });

  test('signs keep clear of each other and of the counts', () {
    const count = Rect.fromLTWH(70, 60, 60, 30);
    final rects = PlaceSigns.layout([const Size(100, 22), const Size(100, 22)], [const Offset(100, 100), const Offset(104, 102)], [count]);
    expect(rects[0].overlaps(count), isFalse);
    expect(rects[1].overlaps(count), isFalse);
    expect(rects[0].overlaps(rects[1]), isFalse);
  });
}
