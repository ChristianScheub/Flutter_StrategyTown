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

  /// The largest amount an int holds on the native platforms.
  static final int maxAmount = -1 >>> 1;

  /// [a] + [b] that stops at the largest (or smallest) int instead of
  /// wrapping round to the other sign. Stores grow without limit in long
  /// games; past about 9.2e18 the plain sum turned negative and the army
  /// starved. (On the web numbers do not wrap, so this never steps in there.)
  static int saturatingAdd(int a, int b) {
    final sum = a + b;
    if (a > 0 && b > 0 && sum < 0) return maxAmount;
    if (a < 0 && b < 0 && sum >= 0) return -maxAmount - 1;
    return sum;
  }

  @override
  List<Object?> get props => [type, amount];

  @override
  String toString() => '$type: $amount';

  String get name => type.toString().split('.').last;

  String get displayName => '${name[0].toUpperCase()}${name.substring(1)}';

  static final Map<ResourceType, String> resourceIcons = {
    ResourceType.wood: '🌲',
    ResourceType.stone: '🪨',
    ResourceType.iron: '⛏️',
    ResourceType.food: '🌾',
  };

  String get icon => resourceIcons[type] ?? '?';
}