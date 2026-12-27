// A player of a mission is told how it is lost, and at the end what lost it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  setUpAll(Campaign.install);

  GameState start() => ScenarioStart.build(Campaign.byId('foch_01')!.resolve(const GameSetup()), worldSeed: 1).state;
  Unit commanderOf(GameState s) => s.units.firstWhere((u) => u.ownerID == s.currentPlayerId && u.type == UnitType.commander);

  GameState lost(GameState s) {
    var next = s;
    for (var i = 0; i < 3 && !next.isGameOver; i++) {
      next = TurnService.finishRound(next);
    }
    expect(next.isGameOver, isTrue);
    return next;
  }

  test('the end of a lost mission says what lost it', () {
    final s = start();
    final commander = commanderOf(s);
    final noCommander = GameEndData.of(lost(s.copyWith(units: [for (final u in s.units) if (u.id != commander.id) u])));
    expect(noCommander.why, contains('You lost because:\nYour commander falls'));

    final small = s.copyWith(units: [for (final u in s.units) if (u.ownerID != s.currentPlayerId || u.id == commander.id) u]);
    expect(GameEndData.of(lost(small)).why, contains('You lost because:\nFewer than 12 units are left'));
  });

  test('a mission lost by waiting out its round says so', () {
    for (final (id, line) in [('frederick_03', 'Round 15 ends, the Saxons unbeaten'), ('napoleon_03', null)]) {
      var s = ScenarioStart.build(Campaign.byId(id)!.resolve(const GameSetup()), worldSeed: 1).state;
      for (var i = 0; i < 40 && !s.isGameOver; i++) {
        s = TurnService.finishRound(s);
      }
      expect(s.isGameOver, isTrue, reason: id);
      final why = GameEndData.of(s).why;
      expect(why, contains('You lost because:\n'), reason: id);
      if (line != null) expect(why, contains(line), reason: id);
    }
  });

  test('a verdict before the round ends names what held then, not what the round that began would add', () {
    var s = ScenarioStart.build(Campaign.byId('frederick_03')!.resolve(const GameSetup()), worldSeed: 1).state;
    for (var i = 0; i < 40 && !s.isGameOver; i++) {
      s = TurnService.finishRound(s);
    }
    // As it stands after the army fell in the enemy's turn of round 15: judged in 15, the game already in 16.
    final objectives = s.scenario!.objectives!;
    final fallen = s.copyWith(units: [for (final u in s.units) if (u.ownerID != s.currentPlayerId) u]);
    expect(objectives.verdict!.round, 15);
    expect(GameEndData.of(fallen).why, contains('Fewer than 8 units are left'));
  });

  test('the texts of the crossing name the units and rounds the rules ask for', () {
    final mission = Campaign.byId('foch_01')!.objectives!;
    final closing = mission.triggers.firstWhere((t) => t.id == 'closing');
    final units = ((closing.when as AllOf).of.last as Not).of as Units;
    final texts = (jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map<String, dynamic>);
    for (final language in ['en', 'de']) {
      final own = ((texts[language] as Map)['campaign'] as Map)['foch_01'] as Map;
      expect((own['notice'] as Map)['closing'], allOf(contains('${units.min}'), contains('${closing.warning}')), reason: language);
      for (final text in [(own['notice'] as Map)['lastRound'], (own['hint'] as Map)['rearguard'], (own['arrival'] as Map)['flank']]) {
        expect(text, contains('${units.min}'), reason: language);
      }
      for (final notice in mission.notices) {
        expect((own['notice'] as Map)[notice.id], isNotEmpty, reason: '$language ${notice.id}');
      }
    }
  });
}
