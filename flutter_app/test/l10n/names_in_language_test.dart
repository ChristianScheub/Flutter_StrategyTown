import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/l10n/engine_sentences.dart';
import 'package:flutter_city_frontend/l10n/engine_texts.dart';
import 'package:flutter_city_frontend/utils/unit_names.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The names of the game follow the language of the app, plural and all.
void main() {
  final english = File(AppTexts.asset).readAsStringSync();
  tearDown(() => AppTexts.use(english));

  Unit unit(UnitType type) => UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'p');

  test('in an English app the names have their real plural', () {
    expect(troopName(UnitType.knight, 1), 'Knight');
    expect(troopName(UnitType.knight, 33), 'Knights');
    expect(troopName(UnitType.spy, 2), 'Spies');
    expect(BuildingType.library.nameIn(null, count: 2), 'Libraries');
    expect(ResourceType.wood.wordIn(null), 'wood');
  });

  testWidgets('a second language names units, buildings, resources and technologies', (tester) async {
    final tech = TechTree.standard.technologies.first;
    final texts = jsonDecode(english) as Map<String, dynamic>;
    texts['de'] = {
      'common': {'namesInSentence': 'as written'},
      'unit': {
        'knight': {'name': 'Ritter', 'name_plural': 'Ritter'},
        'archer': {'name': 'Bogenschütze', 'name_plural': 'Bogenschützen'},
      },
      'building': {
        'farm': {'name': 'Bauernhof', 'name_plural': 'Bauernhöfe'},
      },
      'resource': {
        'wood': {'name': 'Holz'},
      },
      'era': {'1': 'Erstes Zeitalter'},
      'tech': {
        tech.id: {'name': 'Ein Fortschritt'},
      },
    };
    AppTexts.use(jsonEncode(texts));

    late BuildContext context;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('de'),
      supportedLocales: AppTexts.locales,
      localizationsDelegates: AppTexts.delegates,
      home: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }),
    ));
    await tester.pumpAndSettle();

    expect(UnitType.knight.nameIn(context), 'Ritter');
    expect(UnitType.archer.nameIn(context, count: 3), 'Bogenschützen');
    expect(BuildingType.farm.nameIn(context, count: 2), 'Bauernhöfe');
    expect(ResourceType.wood.nameIn(context), 'Holz');
    expect(ResourceType.wood.wordIn(context), 'Holz');
    expect(tech.nameIn(context), 'Ein Fortschritt');
    // Without a context too: the sentences built outside the widgets follow the app.
    expect(armyName([unit(UnitType.knight), unit(UnitType.knight), unit(UnitType.archer)], GameState.empty()), '2 Ritter + 1 Bogenschütze');
    expect(troopName(UnitType.archer, 3), 'Bogenschützen');
    expect(eraNameIn(null, 1), 'Erstes Zeitalter');
    // A sentence of the engine names its resources too, even where its template is still English.
    final trade = sentence(
        const TextRef('dealFactor:tradeAmounts', {'giveAmount': 3, 'resourceGive': 'wood', 'getAmount': 2, 'resourceGet': 'iron'}),
        '3 wood for 2 iron a round');
    expect(trade, '3 Holz for 2 Iron a round');
    // What the language does not have stays English.
    expect(ResourceType.iron.nameIn(context), 'Iron');
  });
}
