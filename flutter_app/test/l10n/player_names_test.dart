import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/l10n/player_names.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// The names in a game are saved in English; the screen says them in the language of the app, from the file.
void main() {
  final file = jsonDecode(File(AppTexts.asset).readAsStringSync()) as Map<String, dynamic>;

  test('every side of a mission has its name in English and German', () {
    for (final chapter in Campaign.chapters) {
      for (final mission in chapter.missions) {
        for (final side in (mission.start as PlacedStart).sides.where((s) => s.seat.isAi)) {
          String? name(String language) => ((file[language] as Map)['faction'] as Map)[mission.id]?[side.seat.id] as String?;
          final where = 'faction:${mission.id}.${side.seat.id}';
          expect(name('en'), side.seat.name, reason: where);
          expect(name('de'), isNotEmpty, reason: where);
        }
      }
    }
  });

  test('a saved name is shown translated, what the file does not know as it is', () {
    var players = const PlayerManager().addHumanPlayer(name: 'Player', id: 'h');
    players = players.addAIPlayer(name: 'Red Baron', id: 'a').addAIPlayer(name: 'Computer 2', id: 'b').addAIPlayer(name: 'The Wolves', id: 'w');
    final state = GameState.empty().copyWith(playerManager: players);
    expect([for (final id in ['h', 'a', 'b', 'w', 'nobody']) playerNameIn(state, id)], ['Player', 'Red Baron', 'Computer 2', 'The Wolves', 'nobody']);

    final german = AppTexts.forLocale(const Locale('de'));
    expect(german.t('playerName:player'), 'Spieler');
    expect(german.t('faction:foundations_07.wolves'), 'Die Wölfe');
    expect(german.t('leader:redBaron'), 'Roter Baron');
  });
}
