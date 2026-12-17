/// The areas the autopilot can take care of, in the order they are listed.
enum AutopilotArea {
  workers('Workers'),
  research('Research'),
  architects('Architects'),
  training('Training'),
  upgrades('Upgrades'),
  repair('Repairs'),
  rotation('Rotation');

  final String label;
  const AutopilotArea(this.label);
}

/// What the autopilot hub keeps: a pause switch for everything and the order
/// in which the areas get the money (the first one is served first).
class HubSettings {
  /// Everything is paused ("Stop all"); the settings of each area stay.
  final bool paused;

  /// The areas, the one that gets the money first at the top.
  final List<AutopilotArea> order;

  const HubSettings({this.paused = false, this.order = defaultOrder});

  static const List<AutopilotArea> defaultOrder = [
    AutopilotArea.workers,
    AutopilotArea.research,
    AutopilotArea.architects,
    AutopilotArea.training,
    AutopilotArea.upgrades,
    AutopilotArea.repair,
    AutopilotArea.rotation,
  ];

  static const HubSettings standard = HubSettings();

  /// Where [area] stands in the money order (0: first).
  int rankOf(AutopilotArea area) => order.indexOf(area);

  HubSettings withPaused(bool value) => HubSettings(paused: value, order: order);

  /// Moves [area] one place up (-1) or down (+1); at the ends nothing changes.
  HubSettings moved(AutopilotArea area, int by) {
    final from = order.indexOf(area);
    final to = from + by;
    if (from < 0 || to < 0 || to >= order.length) return this;
    final next = [...order]..removeAt(from);
    next.insert(to, area);
    return HubSettings(paused: paused, order: next);
  }

  bool get isDefault => !paused && _sameOrder(order, defaultOrder);

  Map<String, dynamic> toJson() => {'paused': paused, 'order': [for (final a in order) a.name]};

  /// Reads what [toJson] gave; anything unreadable gives the standard.
  factory HubSettings.fromJson(Object? json) {
    if (json is! Map) return standard;
    final names = json['order'];
    final order = <AutopilotArea>[];
    if (names is List) {
      for (final n in names) {
        for (final a in AutopilotArea.values) {
          if (a.name == n && !order.contains(a)) order.add(a);
        }
      }
    }
    // Areas that a save does not know yet go to the end.
    for (final a in defaultOrder) {
      if (!order.contains(a)) order.add(a);
    }
    return HubSettings(paused: json['paused'] == true, order: order);
  }

  static bool _sameOrder(List<AutopilotArea> a, List<AutopilotArea> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) => other is HubSettings && other.paused == paused && _sameOrder(other.order, order);

  @override
  int get hashCode => Object.hash(paused, Object.hashAll(order));
}
