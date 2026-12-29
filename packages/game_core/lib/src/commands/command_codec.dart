import '../models/buildings/building.dart';
import '../models/game/deal.dart';
import '../models/game/diplomacy.dart';
import '../models/map/position.dart';
import '../models/resource/resource.dart';
import '../models/units/unit.dart';
import 'game_command.dart';

/// Thrown when JSON does not describe a valid command.
class CommandParseException implements Exception {
  final String message;
  const CommandParseException(this.message);
  @override
  String toString() => 'CommandParseException: $message';
}

/// JSON <-> [GameCommand]. Shared by the REST API and any external agent so
/// the wire format is defined exactly once.
class CommandCodec {
  CommandCodec._();

  static Map<String, dynamic> toJson(GameCommand c) => {
        'type': c.type,
        'playerId': c.playerId,
        ...switch (c) {
          // moveUnit, attack and upgradeBuilding are also written by hand in `GameRecorder.commandLine`: a field added or
          // changed here has to be added there too, or recordings lose it.
          MoveUnit() => {'unitId': c.unitId, 'x': c.target.x, 'y': c.target.y, if (c.covert) 'covert': true},
          FoundCity() => {'unitId': c.unitId},
          BuildWithUnit() => {'unitId': c.unitId, 'buildingType': c.buildingType.name},
          BuildAt() => {
              'buildingType': c.buildingType.name,
              'x': c.position.x,
              'y': c.position.y,
            },
          Harvest() => {'unitId': c.unitId},
          TrainUnit() => {'buildingId': c.buildingId, 'unitType': c.unitType.name},
          // Also in `GameRecorder.commandLine` (see MoveUnit).
          UpgradeBuilding() => {'buildingId': c.buildingId},
          UpgradeUnit() => {'unitId': c.unitId},
          RepairWall() => {'buildingId': c.buildingId},
          SetAutoRepair() => {'buildingId': c.buildingId, 'on': c.on},
          // Also in `GameRecorder.commandLine` (see MoveUnit).
          Attack() => {'unitId': c.unitId, 'x': c.target.x, 'y': c.target.y},
          LayMine() => {'unitId': c.unitId},
          Demolish() => {'unitId': c.unitId},
          MoveCapital() => {'cityId': c.cityId},
          BuildOnWater() => {
              'unitId': c.unitId,
              'buildingType': c.buildingType.name,
              'x': c.target.x,
              'y': c.target.y,
            },
          Embark() => {'unitId': c.unitId, 'boatId': c.boatId},
          Disembark() => {'unitId': c.unitId, 'x': c.target.x, 'y': c.target.y},
          Exchange() => {
              'marketId': c.marketId,
              'from': c.from.name,
              'to': c.to.name,
              'amount': c.amount,
            },
          StartResearch() => {'universityId': c.universityId, 'techId': c.techId},
          BuyMastery() => {'line': c.line, if (c.level != null) 'level': c.level},
          ChooseEraGift() => {'line': c.line},
          DeclareWar() => {'other': c.other},
          Propose() => {'other': c.other, 'kind': c.kind.name, if (c.terms != null) 'terms': c.terms!.toJson()},
          EndDeal() => {'other': c.other},
          ChooseEventOption() => {'eventKey': c.eventKey, 'option': c.option},
          Respond() => {'from': c.from, 'accept': c.accept, if (c.kind != null) 'kind': c.kind!.name},
          LeaveAlliance() => <String, dynamic>{},
          GiveUp() => <String, dynamic>{},
          StealTechnology() => {'spyId': c.spyId, 'techId': c.techId},
          Hack() => {'target': c.target},
          AirAttack() => {
              'unitIds': c.unitIds,
              'x': c.target.x,
              'y': c.target.y,
              if (c.escortIds.isNotEmpty) 'escortIds': c.escortIds,
            },
          AirScout() => {'unitIds': c.unitIds, 'x': c.target.x, 'y': c.target.y},
          AirPatrol() => {'unitIds': c.unitIds, 'x': c.centre.x, 'y': c.centre.y},
          AirRelocate() => {'unitIds': c.unitIds, 'x': c.base.x, 'y': c.base.y},
          AirJump() => {'unitId': c.unitId, 'x': c.target.x, 'y': c.target.y},
          AirLift() => {'unitId': c.unitId, 'passengerIds': c.passengerIds, 'x': c.drop.x, 'y': c.drop.y},
          BeginTurn() => <String, dynamic>{},
        },
      };

  static GameCommand fromJson(Map<String, dynamic> json) {
    final type = _string(json, 'type');
    final player = _string(json, 'playerId');
    return switch (type) {
      'airAttack' => AirAttack(player, _strings(json, 'unitIds'), _position(json),
          escortIds: json['escortIds'] == null ? const [] : _strings(json, 'escortIds')),
      'airScout' => AirScout(player, _strings(json, 'unitIds'), _position(json)),
      'airPatrol' => AirPatrol(player, _strings(json, 'unitIds'), _position(json)),
      'airRelocate' => AirRelocate(player, _strings(json, 'unitIds'), _position(json)),
      'airJump' => AirJump(player, _string(json, 'unitId'), _position(json)),
      'airLift' => AirLift(player, _string(json, 'unitId'), _strings(json, 'passengerIds'), _position(json)),
      'beginTurn' => BeginTurn(player),
      'moveUnit' => MoveUnit(player, _string(json, 'unitId'), _position(json), covert: json['covert'] == true),
      'foundCity' => FoundCity(player, _string(json, 'unitId')),
      'buildWithUnit' => BuildWithUnit(
          player, _string(json, 'unitId'), _enum(BuildingType.values, json, 'buildingType')),
      'buildAt' => BuildAt(
          player, _enum(BuildingType.values, json, 'buildingType'), _position(json)),
      'harvest' => Harvest(player, _string(json, 'unitId')),
      'trainUnit' => TrainUnit(
          player, _string(json, 'buildingId'), _enum(UnitType.values, json, 'unitType')),
      'upgradeBuilding' => UpgradeBuilding(player, _string(json, 'buildingId')),
      'upgradeUnit' => UpgradeUnit(player, _string(json, 'unitId')),
      'repairWall' => RepairWall(player, _string(json, 'buildingId')),
      'setAutoRepair' => SetAutoRepair(player, _string(json, 'buildingId'),
          json['on'] is bool ? json['on'] as bool : throw const CommandParseException('Missing or invalid "on"')),
      'attack' => Attack(player, _string(json, 'unitId'), _position(json)),
      'layMine' => LayMine(player, _string(json, 'unitId')),
      'demolish' => Demolish(player, _string(json, 'unitId')),
      'moveCapital' => MoveCapital(player, _string(json, 'cityId')),
      'buildOnWater' => BuildOnWater(player, _string(json, 'unitId'),
          _enum(BuildingType.values, json, 'buildingType'), _position(json)),
      'embark' => Embark(player, _string(json, 'unitId'), _string(json, 'boatId')),
      'disembark' => Disembark(player, _string(json, 'unitId'), _position(json)),
      'exchange' => Exchange(
          player,
          _string(json, 'marketId'),
          _enum(ResourceType.values, json, 'from'),
          _enum(ResourceType.values, json, 'to'),
          json['amount'] is int ? json['amount'] as int : throw const CommandParseException('Missing or invalid "amount"')),
      'startResearch' =>
        StartResearch(player, _string(json, 'universityId'), _string(json, 'techId')),
      'buyMastery' => BuyMastery(player, _string(json, 'line'),
          level: json['level'] is int ? json['level'] as int : null),
      'chooseEraGift' => ChooseEraGift(player, _string(json, 'line')),
      'declareWar' => DeclareWar(player, _string(json, 'other')),
      'propose' => Propose(player, _string(json, 'other'), _enum(ProposalKind.values, json, 'kind'),
          json['terms'] is Map<String, dynamic> ? DealTerms.fromJson(json['terms'] as Map<String, dynamic>) : null),
      'endDeal' => EndDeal(player, _string(json, 'other')),
      'chooseEventOption' => ChooseEventOption(player, _string(json, 'eventKey'), _string(json, 'option')),
      'respond' => Respond(player, _string(json, 'from'),
          json['accept'] is bool ? json['accept'] as bool : throw const CommandParseException('Missing or invalid "accept"'),
          kind: json['kind'] == null ? null : _enum(ProposalKind.values, json, 'kind')),
      'leaveAlliance' => LeaveAlliance(player),
      'giveUp' => GiveUp(player),
      'stealTechnology' => StealTechnology(player, _string(json, 'spyId'), _string(json, 'techId')),
      'hack' => Hack(player, _string(json, 'target')),
      _ => throw CommandParseException('Unknown command type: $type'),
    };
  }

  static List<String> _strings(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is List && value.every((e) => e is String)) return value.cast<String>();
    throw CommandParseException('"$key" must be a list of strings');
  }

  static String _string(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v is String && v.isNotEmpty) return v;
    throw CommandParseException('Missing or invalid "$key"');
  }

  static Position _position(Map<String, dynamic> json) {
    final x = json['x'];
    final y = json['y'];
    if (x is int && y is int) return Position(x: x, y: y);
    throw const CommandParseException('Missing or invalid "x"/"y"');
  }

  static T _enum<T extends Enum>(List<T> values, Map<String, dynamic> json, String key) {
    final name = _string(json, key);
    for (final v in values) {
      if (v.name == name) return v;
    }
    throw CommandParseException('Unknown $key: $name');
  }
}
