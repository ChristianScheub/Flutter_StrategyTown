import 'package:equatable/equatable.dart';

class Position extends Equatable {
  final int x;
  final int y;

  const Position({required this.x, required this.y});

  /// One number per tile for sets and maps that are only asked, never read
  /// back into coordinates (|x|, |y| below 16384). The runs of tiles of a row
  /// or column land in different places of a hash table: with
  /// `(x + 16384) * 32768 + y` they pile up on the few low bits a table of
  /// some thousand entries looks at, and a look-up walks long chains.
  static int hashKey(int x, int y) => (x + 16384) * 40503 + (y + 16384);

  /// [v] shifted right by [shift] bits, rounded down, also for a negative [v]
  /// (the cell of a tile). A right shift of a negative number is not the same
  /// everywhere (compiled to JavaScript it comes out unsigned), so the shift is
  /// made on a positive number. [v] must be above -65536, as a tile and its
  /// surroundings are.
  static int floorShift(int v, int shift) => ((v + 0x10000) >> shift) - (0x10000 >> shift);
  
  // Serialization methods
  Map<String, dynamic> toJson() {
    return {
      'x': x,
      'y': y,
    };
  }
  
  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      x: json['x'],
      y: json['y'],
    );
  }

  Position copyWith({int? x, int? y}) {
    return Position(
      x: x ?? this.x,
      y: y ?? this.y,
    );
  }

  Position operator +(Position other) {
    return Position(
      x: x + other.x,
      y: y + other.y,
    );
  }

  Position operator -(Position other) {
    return Position(
      x: x - other.x,
      y: y - other.y,
    );
  }

  bool isAdjacent(Position other) {
    final dx = (x - other.x).abs();
    final dy = (y - other.y).abs();
    return (dx == 1 && dy == 0) || (dx == 0 && dy == 1);
  }

  // Berechnet die Manhattan-Distanz zwischen zwei Positionen (Bewegung nur orthogonal)
  int manhattanDistance(Position other) {
    return (x - other.x).abs() + (y - other.y).abs();
  }

  double distanceTo(Position other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return (dx * dx + dy * dy).toDouble();
  }

  @override
  List<Object?> get props => [x, y];

  // Positions are compared and hashed all the time (map keys, "who stands
  // here"). These give exactly what Equatable gives for [props], without
  // building a list for every call: the same equality and the same hash value.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Position && other.runtimeType == runtimeType && other.x == x && other.y == y;

  static final int _typeHash = const Position(x: 0, y: 0).runtimeType.hashCode;

  static int _combine(int hash, int value) {
    hash = 0x1fffffff & (hash + value.hashCode);
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  @override
  int get hashCode {
    var hash = _combine(_combine(0, x), y);
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    hash = hash ^ (hash >> 11);
    hash = 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
    return runtimeType == Position ? _typeHash ^ hash : runtimeType.hashCode ^ hash;
  }

  @override
  String toString() => 'Position($x, $y)';
}