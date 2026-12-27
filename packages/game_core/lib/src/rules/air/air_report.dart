import 'package:equatable/equatable.dart';

import '../../models/map/position.dart';
import '../../models/units/air_order.dart';
import '../../models/units/unit.dart';

/// One hit on an aircraft on its way, or by an escort on an interceptor.
class AirHit extends Equatable {
  /// The building or unit that shot, and who owns it.
  final String shooterId;
  final String shooterOwner;

  /// The shooting building's or unit's type name.
  final String shooterType;

  final String targetId;
  final String targetOwner;
  final UnitType targetType;

  /// Where on the way it happened.
  final Position at;

  final int damage;
  final bool killed;

  /// The people who saw [at] when it happened (only kept in a flight record).
  final List<String> witnesses;

  AirHit seenBy(List<String> players) => AirHit(
      shooterId: shooterId,
      shooterOwner: shooterOwner,
      shooterType: shooterType,
      targetId: targetId,
      targetOwner: targetOwner,
      targetType: targetType,
      at: at,
      damage: damage,
      killed: killed,
      witnesses: players);

  @override
  List<Object?> get props =>
      [shooterId, shooterOwner, shooterType, targetId, targetOwner, targetType, at, damage, killed, witnesses];

  Map<String, dynamic> toJson() => {
        'by': shooterId,
        'byOwner': shooterOwner,
        'byType': shooterType,
        'target': targetId,
        'targetOwner': targetOwner,
        'targetType': targetType.name,
        'x': at.x,
        'y': at.y,
        'damage': damage,
        if (killed) 'killed': true,
        if (witnesses.isNotEmpty) 'seen': witnesses,
      };

  factory AirHit.fromJson(Map<String, dynamic> json) => AirHit(
        shooterId: json['by'] as String,
        shooterOwner: json['byOwner'] as String,
        shooterType: json['byType'] as String,
        targetId: json['target'] as String,
        targetOwner: json['targetOwner'] as String,
        targetType: UnitType.values.byName(json['targetType'] as String),
        at: Position(x: json['x'] as int, y: json['y'] as int),
        damage: json['damage'] as int,
        killed: json['killed'] == true,
        witnesses: [...(json['seen'] as List<dynamic>? ?? const []).cast<String>()],
      );

  const AirHit({
    required this.shooterId,
    required this.shooterOwner,
    required this.shooterType,
    required this.targetId,
    required this.targetOwner,
    required this.targetType,
    required this.at,
    required this.damage,
    required this.killed,
    this.witnesses = const [],
  });
}

/// What one air order did: the way flown and the hits on the way. The same answer the preview gets, when the rule is
/// asked about the state as the player sees it.
class AirReport {
  /// The tiles flown over, from the base to the target.
  final List<Position> path;

  /// Hits in the order they happened.
  final List<AirHit> hits;

  /// The ids of the flying aircraft that were shot down.
  final Set<String> shotDown;

  const AirReport({required this.path, this.hits = const [], this.shotDown = const {}});
}

/// A flight that was flown, for the round report and the animation of the flights of others: not part of the checksum.
class AirFlightRecord extends Equatable {
  final int round;
  final String owner;
  final AirOrder order;
  final UnitType unitType;
  final int count;
  final Position from;
  final Position to;
  final List<AirHit> hits;

  /// The people who saw the base and the target when it flew (with fog of war).
  final List<String> sawFrom;
  final List<String> sawTo;

  const AirFlightRecord({
    required this.round,
    required this.owner,
    required this.order,
    required this.unitType,
    required this.count,
    required this.from,
    required this.to,
    this.hits = const [],
    this.sawFrom = const [],
    this.sawTo = const [],
  });

  @override
  List<Object?> get props => [round, owner, order, unitType, count, from, to, hits, sawFrom, sawTo];

  Map<String, dynamic> toJson() => {
        'round': round,
        'owner': owner,
        'order': order.name,
        'type': unitType.name,
        'count': count,
        'x': from.x,
        'y': from.y,
        'toX': to.x,
        'toY': to.y,
        if (hits.isNotEmpty) 'hits': [for (final h in hits) h.toJson()],
        if (sawFrom.isNotEmpty) 'sawFrom': sawFrom,
        if (sawTo.isNotEmpty) 'sawTo': sawTo,
      };

  factory AirFlightRecord.fromJson(Map<String, dynamic> json) => AirFlightRecord(
        round: json['round'] as int,
        owner: json['owner'] as String,
        order: AirOrder.values.byName(json['order'] as String),
        unitType: UnitType.values.byName(json['type'] as String),
        count: json['count'] as int,
        from: Position(x: json['x'] as int, y: json['y'] as int),
        to: Position(x: json['toX'] as int, y: json['toY'] as int),
        hits: [for (final h in (json['hits'] as List<dynamic>? ?? const [])) AirHit.fromJson(h as Map<String, dynamic>)],
        sawFrom: [...(json['sawFrom'] as List<dynamic>? ?? const []).cast<String>()],
        sawTo: [...(json['sawTo'] as List<dynamic>? ?? const []).cast<String>()],
      );
}

/// Aircraft that were to arrive but did not, because their owner had no base for them (kept for the round report).
class AirNoBase extends Equatable {
  final int round;
  final String owner;
  final UnitType unitType;
  final int count;
  const AirNoBase({required this.round, required this.owner, required this.unitType, required this.count});

  @override
  List<Object?> get props => [round, owner, unitType, count];

  Map<String, dynamic> toJson() => {'round': round, 'owner': owner, 'type': unitType.name, 'count': count};

  factory AirNoBase.fromJson(Map<String, dynamic> json) => AirNoBase(
        round: json['round'] as int,
        owner: json['owner'] as String,
        unitType: UnitType.values.byName(json['type'] as String),
        count: json['count'] as int,
      );
}
