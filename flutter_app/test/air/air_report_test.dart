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
      'Your patrol: Propeller Bomber intercepted (−24 HP)',
      'Your flak: Propeller Bomber shot down',
      'Enemy patrol: your Propeller Bomber intercepted (−24 HP)',
    ]);
    expect([for (final l in lines) l.hit], [false, false, true]);
  });
}
