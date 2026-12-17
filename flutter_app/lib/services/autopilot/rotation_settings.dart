/// The settings of the rotation autopilot (app only, saved next to the game):
/// wounded fighters walk to a city to heal and go back when they are well.
class RotationSettings {
  final bool enabled;

  /// A fighter below this share (percent) of its health retreats.
  final int retreatBelow;

  /// A healed fighter goes back to where it was at this share (percent).
  final int returnAt;

  const RotationSettings({this.enabled = false, this.retreatBelow = 50, this.returnAt = 90});

  static const RotationSettings off = RotationSettings();
  static const List<int> retreatChoices = [30, 50, 70];
  static const List<int> returnChoices = [70, 90, 100];

  RotationSettings copyWith({bool? enabled, int? retreatBelow, int? returnAt}) => RotationSettings(
      enabled: enabled ?? this.enabled, retreatBelow: retreatBelow ?? this.retreatBelow, returnAt: returnAt ?? this.returnAt);

  Map<String, dynamic> toJson() => {'enabled': enabled, 'retreat': retreatBelow, 'return': returnAt};

  factory RotationSettings.fromJson(Object? json) {
    if (json is! Map) return off;
    final r = json['retreat'], b = json['return'];
    return RotationSettings(
      enabled: json['enabled'] == true,
      retreatBelow: r is int && retreatChoices.contains(r) ? r : 50,
      returnAt: b is int && returnChoices.contains(b) ? b : 90,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RotationSettings && other.enabled == enabled && other.retreatBelow == retreatBelow && other.returnAt == returnAt;

  @override
  int get hashCode => Object.hash(enabled, retreatBelow, returnAt);
}
