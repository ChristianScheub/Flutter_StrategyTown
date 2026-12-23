import 'dart:convert';
import 'dart:io';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/l10n/engine_labels.dart';
import 'package:flutter_city_frontend/ui3d/hud/rank_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The labels of l10n/engine_labels.dart: in English they are the engine's own, byte for byte, and they come from the
/// translations file, not from the fallback in the code.
void main() {
  final source = File(AppTexts.asset).readAsStringSync();
  final english = (jsonDecode(source) as Map<String, dynamic>)['en'] as Map<String, dynamic>;

  // The same file with a "~" before every text: what is read from the file shows the mark, a fallback does not.
  Object mark(Object? node) => node is Map<String, dynamic> ? {for (final e in node.entries) e.key: mark(e.value)} : '~$node';
  final marked = jsonEncode({'en': mark(english)});

  tearDown(() => AppTexts.use(source));

  /// Every case is (the label the app shows, the engine's English).
  void check(List<(String Function(), String)> cases) {
    expect(cases, isNotEmpty);
    AppTexts.use(source);
    for (final (shown, engine) in cases) {
      expect(shown(), engine);
    }
    AppTexts.use(marked);
    for (final (shown, engine) in cases) {
      expect(shown(), '~$engine');
    }
  }

  testWidgets('ranks', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }));
    check([for (final r in UnitRank.values) (() => rankLabel(context, r), r.label)]);
  });

  test('army groups', () {
    check([for (final g in ArmyGroup.values) (() => armyGroupName(g), g.label)]);
  });

  group('lines of the fight preview', () {
    const at = Position(x: 9, y: 9);

    Unit unit(UnitType type, Position p, String owner, int xp) {
      final u = UnitFactory.createUnit(type, p, ownerID: owner);
      return u.copyWith(combatCapability: u.combatCapability!.copyWith(xp: xp));
    }

    /// A real fight of the engine: [under] is the building of the defender, [others] more units on its tile.
    AttackBreakdown fight(
        {UnitType attacker = UnitType.knight, int attackerXp = 0, int defenderXp = 0, BuildingType? under, int others = 0}) {
      final a = unit(attacker, const Position(x: 8, y: 9), 'player', attackerXp);
      final d = unit(UnitType.archer, at, 'ai_player', defenderXp);
      final state = GameState(
        map: TileMap(),
        units: [a, d, for (var i = 0; i < others; i++) unit(UnitType.soldierTroop, at, 'ai_player', 0)],
        buildings: [if (under != null) Building.create(under, at, ownerID: 'ai_player')],
        resources: ResourcesCollection.initial(),
        cameraPosition: const Position(x: 0, y: 0),
        turn: 3,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
      );
      // Area attacks only hit players at war.
      return AttackBreakdown.of(DiplomacyRules.declareWar(state, 'player', 'ai_player').state, a, d);
    }

    List<(String Function(), String)> casesOf(AttackBreakdown b) =>
        [for (final l in b.lines) (() => breakdownLabel(b, l), l.label)];

    test('every key the engine writes, with its fixed words', () {
      final engine = File('../packages/game_core/lib/src/models/combat/attack_breakdown.dart').readAsStringSync();
      final keys = RegExp(r"BreakdownLine\('(\w+)'").allMatches(engine).map((m) => m[1]!).toSet();
      expect(keys, {
        'base', 'defence', 'garrison', 'era', 'defender_rank', 'cap', 'tech', 'rank', 'kind', 'stealth', 'defender_tech',
        'sword', 'laser', 'interception', 'splash',
      });
      final fixed = [for (final m in RegExp(r"BreakdownLine\('(\w+)', '([^'$]*)'").allMatches(engine)) (m[1]!, m[2]!)];
      expect(fixed, hasLength(11));
      final b = fight();
      check([for (final (key, label) in fixed) (() => breakdownLabel(b, BreakdownLine(key, label)), label)]);
    });

    test('the ranks of attacker and defender', () {
      for (final xp in [VeteranRules.veteranXp, VeteranRules.eliteXp]) {
        final b = fight(attackerXp: xp, defenderXp: VeteranRules.eliteXp);
        expect(b.lines.map((l) => l.key), containsAll(['rank', 'defender_rank']));
        check(casesOf(b));
      }
      // Ranks that give no line in today's rules have their words too.
      final b = fight();
      check([
        for (final r in UnitRank.values) ...[
          (
            () => breakdownLabel(_withRanks(b, r), BreakdownLine('rank', '${r.label} attacker')),
            '${r.label} attacker'
          ),
          (
            () => breakdownLabel(_withRanks(b, r), BreakdownLine('defender_rank', '${r.label} defender')),
            '${r.label} defender'
          ),
        ],
      ]);
    });

    test('the garrison of every building', () {
      for (final type in [
        BuildingType.defensiveTower,
        BuildingType.barracks,
        BuildingType.wall,
        BuildingType.fortress,
        BuildingType.flakTower,
        BuildingType.cityCenter,
      ]) {
        final b = fight(under: type);
        expect(b.lines.map((l) => l.key), contains('garrison'), reason: type.name);
        check(casesOf(b));
      }
    });

    test('an area attack, one and two units more', () {
      for (final others in [1, 2]) {
        final b = fight(attacker: UnitType.rocketLauncher, others: others);
        expect(b.splash, hasLength(others));
        check(casesOf(b));
      }
    });
  });

  test('stealth media', () {
    check([
      for (final m in StealthMedium.values) ...[
        (() => stealthMediumName(m), StealthInfo.mediumLabel(m)),
        (() => stealthDetectText(m, 1), '${StealthInfo.mediumLabel(m)} units within 1 tiles'),
        (() => stealthDetectText(m, 4), '${StealthInfo.mediumLabel(m)} units within 4 tiles'),
      ],
    ]);
  });

  test('air bases', () {
    final field = Building.create(BuildingType.airfield, const Position(x: 1, y: 1), ownerID: 'player');
    final carrier = UnitFactory.createUnit(UnitType.carrier, const Position(x: 2, y: 2), ownerID: 'player');
    final bases = [
      for (final d in [0, 1, 2, 12]) ...[
        AirBase(airfield: field, distance: d),
        AirBase(carrier: carrier, distance: d, seat: 2, seats: 5),
      ],
    ];
    check([for (final b in bases) (() => airBaseText(b), b.text)]);
  });

  test('city ranks', () {
    final cases = <(String Function(), String)>[];
    for (var level = 1; level <= 10; level++) {
      cases.add((() => cityRankText(CityArea.rankOf(level)), CityArea.rankOf(level)));
      final city = Building.create(BuildingType.cityCenter, const Position(x: 5, y: 5), ownerID: 'player')
          .copyWith(level: level) as CityCenter;
      final other = Building.create(BuildingType.cityCenter, const Position(x: 30, y: 30), ownerID: 'player');
      for (final capital in [city.id, other.id]) {
        final state = GameState(
          map: TileMap(),
          units: const [],
          buildings: [city, other],
          resources: ResourcesCollection.initial(),
          cameraPosition: const Position(x: 0, y: 0),
          turn: 3,
          playerManager: PlayerManager.withDefaultPlayersAndAI(),
          currentPlayerId: 'player',
        ).copyWith(capitals: {'player': capital});
        final rank = CityArea.rankIn(state, city);
        cases.add((() => cityRankText(rank), rank));
      }
    }
    expect(cases.map((c) => c.$2).toSet(),
        {'Village', 'Town', 'City', 'Capital', 'Village · Capital', 'Town · Capital', 'City · Capital'});
    check(cases);
  });

  test('levels of the computer players', () {
    check([
      for (final d in AiDifficulty.values) ...[
        (() => aiDifficultyDescription(d), d.description),
        (() => aiKindText(d), d.label.endsWith('AI') ? d.label : '${d.label} AI'),
        (() => aiChipText(d), d.label.endsWith('AI') ? d.label : 'AI: ${d.label}'),
      ],
    ]);
  });

  test('mastery lines and what their levels add', () {
    check([
      for (final line in MasteryLine.values) ...[
        (() => masteryLineName(line), MasteryRules.info(line).name),
        (
          () => masteryNoUnits(line),
          'You have no ${MasteryRules.info(line).name.toLowerCase()} units yet: no effect until you train some.'
        ),
        for (var level = 1; level <= MasteryRules.maxLevel; level++)
          (() => masteryEffectText(line, level), MasteryRules.effectText(line, level)),
      ],
    ]);
  });

  test('why a mastery level cannot be bought, and the names of refusals', () {
    final named = (english['engineActionError'] as Map<String, dynamic>).keys.toSet();
    // What BuyMastery and ChooseEraGift can answer.
    expect(
        named,
        containsAll([
          for (final e in ActionError.values)
            if (e.name.startsWith('mastery') ||
                const {
                  ActionError.cannotAct,
                  ActionError.gameOver,
                  ActionError.eliminated,
                  ActionError.noEraGift,
                  ActionError.noLibrary,
                  ActionError.noUniversity,
                  ActionError.universityBusy,
                  ActionError.notEnoughResources,
                }.contains(e))
              e.name,
        ]));

    final fromFile = <(String Function(), String)>[];
    final asTheyAre = <(String Function(), String)>[];
    for (final e in ActionError.values) {
      (named.contains(e.name) ? fromFile : asTheyAre).add((() => actionErrorText(e), e.name));
      for (final line in MasteryLine.values) {
        for (final next in [null, 1, 3, 9, 11]) {
          for (final wait in [0, 1, 4]) {
            final engine = MasteryRules.reasonText(e, line, next, wait);
            final shown = (() => masteryReasonText(e, line, next, wait), engine);
            // A refusal without a name in the file is shown as the engine names it.
            (engine == e.name && !named.contains(e.name) ? asTheyAre : fromFile).add(shown);
          }
        }
      }
    }
    check(fromFile);
    AppTexts.use(source);
    for (final (shown, engine) in asTheyAre) {
      expect(shown(), engine);
    }
  });
}

/// [b] with both ranks set to [rank].
AttackBreakdown _withRanks(AttackBreakdown b, UnitRank rank) => AttackBreakdown(
      baseAttack: b.baseAttack,
      defenceBase: b.defenceBase,
      garrison: b.garrison,
      garrisonBuilding: b.garrisonBuilding,
      eraGap: b.eraGap,
      defenceRank: b.defenceRank,
      raw: b.raw,
      defenceCapped: b.defenceCapped,
      techAttack: b.techAttack,
      rankAttack: b.rankAttack,
      kind: b.kind,
      techDefence: b.techDefence,
      sword: b.sword,
      attackerRank: rank,
      defenderRank: rank,
      damage: b.damage,
      lines: b.lines,
    );
