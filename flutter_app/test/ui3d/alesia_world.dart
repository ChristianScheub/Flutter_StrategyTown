// The mission Alesia at chosen moments, for the screens of a great battle.
import 'dart:convert';

import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/save_codec.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

GameState alesiaStart({bool fog = false}) {
  final state = ScenarioStart.build(Campaign.byId('caesar_05')!.resolve(const GameSetup()), worldSeed: 1).state;
  return fog ? state.copyWith(fogOfWar: true) : state;
}

GameState _with(GameState s, ObjectiveState p) => s.copyWith(scenario: s.scenario!.withObjectives(p));

/// [s] in act 2: the ring is closed.
GameState alesiaRelief(GameState s) =>
    _with(s, s.scenario!.objectives!.copyWith(stage: 'relief', since: s.turn, fired: {'alarm'}));

/// [s] in act 3, the relief army gone; its general fell ([general]) or too few were left.
GameState alesiaFled(GameState s, {bool general = true}) {
  final p = s.scenario!.objectives!;
  final relief = s.scenario!.factionOf.entries.firstWhere((e) => e.value == 'relief').key;
  final army = {for (final g in ['relief.front', 'relief.upper', 'relief.lower', 'relief.guard', 'relief.general']) ...?p.tags[g]};
  return _with(
      s.copyWith(units: [for (final u in s.units) if (!army.contains(u.id)) u]),
      p.copyWith(stage: 'town', since: s.turn, fired: {'alarm', 'break'}, lost: {
        if (general) relief: {'commander': 1},
      }));
}

/// Puts [next] on the screen as a round would: the same game going on.
void play(ProviderContainer container, GameState next) {
  // ignore: invalid_use_of_protected_member
  container.read(gameStateProvider.notifier).state = next;
}

/// Saves [s] as the newest save of a mission the campaign no longer has (by default the old Alesia); returns its key.
Future<String> saveOfARemovedMission(GameState s, {String name = 'Quick Save', String mission = 'caesar_20'}) async {
  // What a game screen of an earlier test asked to have saved with a game reads its container, which is gone.
  AutoHarvestSave.areaToSave.clear();
  SaveGameService.exploredToSave = null;
  if (!await SaveGameService.saveGame(s, name: name)) throw StateError('not saved');
  final key = (await SaveGameService.getSaveList()).last['key'] as String;
  final store = await SaveStore.instance();
  final json = jsonDecode(SaveCodec.unpack((await store.read(key))!)) as Map<String, dynamic>;
  (json['scenario'] as Map<String, dynamic>)['id'] = mission;
  // Its map is not one of the app any more either.
  (json['map'] as Map<String, dynamic>)['mapId'] = mission;
  await store.write(key, SaveCodec.pack(jsonEncode(json)));
  return key;
}
