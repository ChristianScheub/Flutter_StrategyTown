import 'package:equatable/equatable.dart';

enum ResourceType {
  wood,
  stone,
  iron,
  food,
}

class Resource extends Equatable {
  final ResourceType type;
  final int amount;

  const Resource({
    required this.type,
    required this.amount,
  });

  Resource copyWith({
    ResourceType? type,
    int? amount,
  }) {
    return Resource(
      type: type ?? this.type,
      amount: amount ?? this.amount,
    );
  }

  Resource operator +(Resource other) {
    if (type != other.type) {
      throw ArgumentError('Cannot add resources of different types');
    }
    return Resource(
      type: type,
      amount: saturatingAdd(amount, other.amount),
    );
  }

  Resource operator -(Resource other) {
    if (type != other.type) {
      throw ArgumentError('Cannot subtract resources of different types');
    }
    return Resource(
      type: type,
      amount: saturatingAdd(amount, -other.amount),
    );
  }

  /// The most of a resource a store holds. Games can run for ever, and the
  /// web build counts exactly only up to 2^53, so amounts, upgrade prices,
  /// building health and storage all stop here, on every platform.
  static const int maxAmount = 999999999;

  /// [a] + [b]; adding stops at [maxAmount] (what does not fit is lost).
  /// Taking away is never capped.
  static int saturatingAdd(int a, int b) {
    final sum = a + b;
    if (b <= 0 || sum <= maxAmount && sum >= a) return sum;
    return a > maxAmount ? a : maxAmount;
  }

  @override
  List<Object?> get props => [type, amount];

  @override
  String toString() => '$type: $amount';

  String get name => type.name;

  String get displayName => '${name[0].toUpperCase()}${name.substring(1)}';

  static final Map<ResourceType, String> resourceIcons = {
    ResourceType.wood: '🌲',
    ResourceType.stone: '🪨',
    ResourceType.iron: '⛏️',
    ResourceType.food: '🌾',
  };

  String get icon => resourceIcons[type] ?? '?';
}