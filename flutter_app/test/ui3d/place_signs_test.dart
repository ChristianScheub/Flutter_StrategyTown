import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/hud/part_news.dart';
import 'package:flutter_city_frontend/ui3d/render/place_signs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// Ground that is counted but needs no name: the player's own (\"your city\", \"your camp\").
final ownGround = <String>[
  'hannibal_01 home 1,7,7,14', // the player's own city
  // one wall with one sign
  for (final y in [7, 8, 9, 10, 12, 13, 14, 15]) 'hannibal_02 gate 26,$y,26,$y',
  'hannibal_07 lure 1,1,21,22', // this side of the river that runs across the map
  'caesar_19 home 1,1,8,20', // the player's own city
];

void main() {
  setUpAll(Campaign.install);

  GameState at(String mission, {String? stage}) {
    final state = ScenarioStart.build(Campaign.byId(mission)!.resolve(const GameSetup()), worldSeed: 1).state;
    final progress = state.scenario!.objectives!;
    return stage == null ? state : state.copyWith(scenario: state.scenario!.withObjectives(progress.copyWith(stage: stage)));
  }

  List<String> names(String mission, {String? stage, bool Function(Position)? explored, bool fog = false}) {
    var state = at(mission, stage: stage);
    if (fog) state = state.copyWith(fogOfWar: true);
    return [for (final s in PlaceSigns.of(state, (mission, place) => place, explored: explored)) s.name];
  }

  test('only the places of the part being played have a sign', () {
    expect(names('napoleon_10'), contains('hougoumont'));
    expect(names('napoleon_10'), isNot(contains('lahaye')));
    expect(names('napoleon_10', stage: 'centre'), contains('lahaye'));
  });

  test('a place to be searched for gets its sign only once it has been explored', () {
    final mission = Campaign.byId('alexander_05')!;
    final hidden = mission.objectives!.places.firstWhere((p) => p.hidden);
    final stage = hidden.stages.firstOrNull;
    expect(names('alexander_05', stage: stage, fog: true), isNot(contains(hidden.id)));
    expect(names('alexander_05', stage: stage, fog: true, explored: (_) => true), contains(hidden.id));
  });

  test('every sign stands on the map, in a part of its mission, alone on its tile, with a short name', () {
    final all = jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map<String, dynamic>;
    for (final mission in Campaign.missions) {
      final o = mission.objectives!;
      final rows = (mission.start as PlacedStart).rows;
      final stages = {for (final s in o.stages) s.id};
      for (final p in o.places) {
        final why = '${mission.id} ${p.id}';
        expect(p.y >= 0 && p.y < rows.length && p.x >= 0 && p.x < rows[p.y].length, isTrue, reason: why);
        expect(stages.containsAll(p.stages), isTrue, reason: why);
        for (final language in ['en', 'de']) {
          final name = ((all[language]['campaign'][mission.id]['place'] ?? const {}) as Map)[p.id] as String?;
          expect(name, isNotEmpty, reason: '$language $why');
          expect(name!.length, lessThanOrEqualTo(22), reason: '$language $why');
        }
      }
      for (final stage in stages) {
        final tiles = [for (final p in o.places) if (p.stages.isEmpty || p.stages.contains(stage)) (p.x, p.y)];
        expect(tiles.toSet().length, tiles.length, reason: '${mission.id} $stage');
      }
    }
  });

  test('a city a mission names stands where the mission says', () {
    for (final mission in Campaign.missions) {
      final state = at(mission.id);
      for (final name in mission.objectives!.cityNames) {
        expect(state.buildings.any((b) => b is CityCenter && b.position.x == name.x && b.position.y == name.y), isTrue,
            reason: '${mission.id} ${name.name}');
      }
    }
  });

  test('the ground each goal counts has a sign or a city with its name on it', () {
    final missing = <String>[];
    for (final mission in Campaign.missions) {
      final o = mission.objectives!;
      for (final stage in o.stages) {
        final state = at(mission.id, stage: stage.id);
        final view = ObjectiveView(state, state.scenario!.objectives!, state.turn);
        for (final goal in stage.goals) {
          for (final area in PartNews.areasOf(goal.when, view)) {
            final signed = o.places.any((p) =>
                    (p.stages.isEmpty || p.stages.contains(stage.id)) && area.contains(Position(x: p.x, y: p.y))) ||
                o.cityNames.any((c) => area.contains(Position(x: c.x, y: c.y)));
            if (!signed) {
              missing.add('${mission.id} ${goal.id} ${area.left},${area.top},${area.right},${area.bottom}');
            }
          }
        }
      }
    }
    expect(missing, ownGround);
  });

  test('every city has its name on the map, the one a mission calls it by, and only one sign on its tile', () {
    final state = at('napoleon_10');
    final places = PlaceSigns.of(state, (mission, place) => place);
    final cities = PlaceSigns.cities(state, state.buildings, state.currentPlayerId, places: places);
    expect([for (final c in cities) c.name], ['Plancenoit']);
    expect(CityArea.of(state).nameOf(state.buildings.whereType<CityCenter>().single.id), 'Plancenoit');
    final there = PlaceSign(cities.single.at, 'palace');
    expect(PlaceSigns.cities(state, state.buildings, state.currentPlayerId, places: [there]), isEmpty);
  });

  test('a city name stands below its city or above, and far out the less important one is left out', () {
    const size = Size(80, 22), foot = Offset(100, 100);
    final signs = [for (var i = 0; i < 12; i++) PlaceSign(Position(x: i, y: 0), 'city $i', rank: 3012 - i)];
    final rects = PlaceSigns.layout(signs, [for (final _ in signs) size], [for (final _ in signs) foot], const []);
    final shown = rects.nonNulls.toList();
    expect(rects.last!.top, greaterThan(foot.dy), reason: 'the most important one stands below');
    expect(shown.length, lessThan(signs.length));
    expect(rects.first, isNull, reason: 'the least important one gives way');
    for (var i = 0; i < shown.length; i++) {
      for (var j = i + 1; j < shown.length; j++) {
        expect(shown[i].overlaps(shown[j]), isFalse);
      }
    }
  });

  test('the ground that counts is outlined in each part of Waterloo', () {
    String text(Area a) => '${a.left},${a.top},${a.right},${a.bottom}';
    List<String> areas(String stage) => [for (final a in PartNews.goalAreas(at('napoleon_10', stage: stage))) text(a)];
    expect(areas('farms'), ['24,2,32,10']);
    expect(areas('centre'), ['33,17,33,17']);
    expect(areas('home').toSet(), {'1,13,6,19'});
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

  test('ground that is to be left has no outline, and the ground to hold keeps its own', () {
    var state = at('napoleon_05');
    final before = [for (final a in PartNews.goalAreas(state)) (a.left, a.top, a.right, a.bottom)];
    expect(before, [(1, 1, 15, 28)]);
    // the centre is behind the stream, others still stand on the heights: the goal is open, its ground stays
    final centre = {...state.scenario!.objectives!.tags['centre']!};
    var behind = 0, above = 0;
    state = state.copyWith(units: [
      for (final u in state.units)
        if (centre.contains(u.id))
          u.copyWith(position: Position(x: 2 + behind % 12, y: 2 + behind++ ~/ 12))
        else if (u.ownerID == state.currentPlayerId && above < 8)
          u.copyWith(position: Position(x: 21 + above++ % 4, y: 10 + above ~/ 4))
        else
          u,
    ]);
    expect(behind, greaterThanOrEqualTo(12));
    expect([for (final a in PartNews.goalAreas(state)) (a.left, a.top, a.right, a.bottom)], [(1, 1, 15, 28)]);
  });

  test('an enemy city the story names carries that name', () {
    final state = at('caesar_19');
    expect([for (final c in state.buildings.whereType<CityCenter>()) CityArea.of(state).nameOf(c.id)], contains('Gergovia'));
    expect(names('alexander_04'), contains('tyre'));
    expect(names('alexander_04', stage: 'city'), contains('tyre'));
  });

  test('many names painted one after another never lose a text that is being drawn', () {
    for (var round = 0; round < 3; round++) {
      final signs = [for (var i = 0; i < 400; i++) PlaceSign(Position(x: i, y: 0), 'town $round $i', rank: i)];
      final recorder = PictureRecorder();
      PlaceSigns.paint(Canvas(recorder), signs, [for (var i = 0; i < 400; i++) Offset(i * 7.0, i * 11.0)],
          scaler: TextScaler.noScaling);
      recorder.endRecording().dispose();
    }
  });

  test('a city a mission names and the own capital are never left out, however crowded it is', () {
    const size = Size(100, 22), foot = Offset(200, 200);
    const everywhere = [Rect.fromLTWH(-1000, -1000, 3000, 3000)];
    for (final mission in Campaign.missions.where((m) => m.objectives!.cityNames.isNotEmpty)) {
      final state = at(mission.id);
      final cities = PlaceSigns.cities(state, state.buildings, state.currentPlayerId);
      for (final name in mission.objectives!.cityNames) {
        final sign = cities.singleWhere((c) => c.at.x == name.x && c.at.y == name.y);
        expect(PlaceSigns.layout([sign], [size], [foot], everywhere).single, isNotNull, reason: '${mission.id} ${name.name}');
      }
    }
    const capital = PlaceSign(Position(x: 1, y: 1), 'a', rank: 999, capital: true);
    const other = PlaceSign(Position(x: 2, y: 2), 'b', rank: 2000);
    expect(PlaceSigns.layout([capital], [size], [foot], everywhere).single, isNotNull);
    expect(PlaceSigns.layout([other], [size], [foot], everywhere).single, isNull);
  });

  test('where only action dots and health bars are in the way, an important city takes their spot', () {
    const size = Size(100, 22), foot = Offset(200, 200);
    const dots = [Rect.fromLTWH(-1000, -1000, 3000, 3000)];
    const count = Rect.fromLTWH(150, 200, 100, 40); // under the city
    const sign = PlaceSign(Position(x: 1, y: 1), 'a', rank: 0);
    final rect = PlaceSigns.layout([sign], [size], [foot], [count], marks: dots).single!;
    expect(rect.overlaps(count), isFalse);
  });

  test('signs keep clear of each other and of the counts', () {
    const count = Rect.fromLTWH(70, 60, 60, 30);
    const signs = [PlaceSign(Position(x: 1, y: 1), 'a'), PlaceSign(Position(x: 2, y: 2), 'b')];
    final rects = [
      for (final r in PlaceSigns.layout(signs, [const Size(100, 22), const Size(100, 22)], [const Offset(100, 100), const Offset(104, 102)], [count]))
        r!,
    ];
    expect(rects[0].overlaps(count), isFalse);
    expect(rects[1].overlaps(count), isFalse);
    expect(rects[0].overlaps(rects[1]), isFalse);
  });
}
