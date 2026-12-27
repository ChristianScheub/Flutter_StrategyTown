import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/air_flights_overlay.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

AirHit hit(String by, UnitType shooter, String of, {bool killed = false}) => AirHit(
    shooterId: 's',
    shooterOwner: by,
    shooterType: shooter.name,
    targetId: 't',
    targetOwner: of,
    targetType: UnitType.bomber,
    at: const Position(x: 3, y: 3),
    damage: 24,
    killed: killed);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AppTexts.load);

  test('cancelled air reinforcements are told once, one\'s own only', () {
    final state = GameState(
        map: TileMap(),
        buildings: const [],
        units: const [],
        resources: ResourcesCollection.initial(),
        cameraPosition: const Position(x: 0, y: 0),
        turn: 3,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player');
    final before = state.copyWith(events: state.events.withAirNoBase(const [
      AirNoBase(round: 3, owner: 'player', unitType: UnitType.fighter, count: 1),
    ]));
    final after = before.copyWith(turn: 4, events: before.events.withAirNoBase(const [
      AirNoBase(round: 4, owner: 'player', unitType: UnitType.bomber, count: 2),
      AirNoBase(round: 4, owner: 'ai_player', unitType: UnitType.bomber, count: 1),
    ]));
    expect([for (final l in RoundReport.noBaseNews(before, after, 'player')) l.text],
        ['Reinforcements cancelled, no base: Propeller Bombers ×2.']);
  });

  test('the report says whose aircraft was hit, and by a patrol or by air defence; old flights are not told again', () {
    final state = GameState(
      map: TileMap(),
      buildings: const [],
      units: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    AirFlightRecord flight(int round, List<AirHit> hits, {String owner = 'ai_player'}) => AirFlightRecord(
        round: round,
        owner: owner,
        order: AirOrder.attack,
        unitType: UnitType.bomber,
        count: 1,
        from: const Position(x: 0, y: 0),
        to: const Position(x: 3, y: 3),
        hits: hits);
    final before = state.copyWith(
        events: state.events.withAirFlight(flight(1, [hit('player', UnitType.fighter, 'ai_player')])));
    final after = before.copyWith(
        events: before.events
            .withAirFlight(flight(3, [
              hit('player', UnitType.fighter, 'ai_player'),
              // (their escort hits my patrol: no line of a patrol of theirs)
              hit('ai_player', UnitType.fighter, 'player'),
              hit('player', UnitType.mobileFlak, 'ai_player', killed: true),
            ]))
            .withAirFlight(flight(3, [hit('ai_player', UnitType.fighter, 'player')], owner: 'player')));
    final lines = RoundReport.airNews(
        AirFlightsOverlay.since(before.events.airFlights, after.events.airFlights, before.turn), 'player', (_) => 'there');
    expect([for (final l in lines) l.text], [
      'Your patrol: Propeller Bomber intercepted (−24\u00a0HP)',
      'Your flak: Propeller Bomber shot down',
      'Enemy patrol: your Propeller Bomber intercepted (−24\u00a0HP)',
    ]);
    expect([for (final l in lines) l.hit], [false, false, true]);
  });

  test('what an enemy air strike did to the units of the target is told as that', () {
    const at = Position(x: 3, y: 3);
    final tank = UnitFactory.createUnit(UnitType.tank, at, ownerID: 'player', currentTurn: 1);
    var before = GameState(
      map: TileMap(),
      buildings: const [],
      units: [tank],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    before = before.copyWith(
        diplomacy: before.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.war, since: 1)));
    const strike = AirFlightRecord(
        round: 3, owner: 'ai_player', order: AirOrder.attack, unitType: UnitType.bomber, count: 1, from: Position(x: 0, y: 0), to: at);
    final hurt = CombatSystem.damageUnit(before, tank, 38, 'ai_player').copyWith(turn: 4);
    final report = RoundReport.between(before, hurt, 'player', flights: [strike]);
    expect([for (final e in report.entries) e.text], contains('Air strike: Tank −38\u00a0HP'));
    final gone = RoundReport.between(before, before.copyWith(turn: 4, units: const []), 'player', flights: [strike]);
    expect([for (final e in gone.entries) e.text], contains('Air strike: Tank lost'));

    final tower = Building.create(BuildingType.flakTower, at, ownerID: 'player');
    final built = before.copyWith(units: const [], buildings: [tower]);
    final damaged = built.copyWith(turn: 4, buildings: [tower.copyWith(currentHealth: tower.currentHealth - 38)]);
    String? line(GameState after, List<AirFlightRecord> flights) =>
        RoundReport.between(built, after, 'player', flights: flights).entries.map((e) => e.text).firstOrNull;
    expect(line(damaged, [strike]), 'Air strike: Flak Tower −38\u00a0HP');
    expect(line(built.copyWith(turn: 4, buildings: const []), [strike]), 'Air strike: Flak Tower lost');
    // Without a flight there the line names no cause.
    expect(line(damaged, const []), isNot(contains('Air strike')));
  });
}
