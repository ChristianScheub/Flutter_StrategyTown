import '../../l10n/app_texts.dart';

/// How much of the game the player hands over.
enum ControlMode {
  manual('Manual', 'Everything by hand. All autopilot areas are paused.'),
  selective('Selective', 'You switch single areas on. The rest stays yours.'),
  full('Full', 'The game\'s computer player plays your side until you take over.');

  final String _label, _help;
  const ControlMode(this._label, this._help);

  String get label => tr('controlMode:$name.title', fallback: _label);
  String get help => tr('controlMode:$name.help', fallback: _help);
}

/// The settings of the full mode: the computer logic that plays the player's
/// side is one of the game's own computer players, so these are the settings
/// the game already has for one: its level and its play style (character).
class FullSettings {
  /// The level (`AiDifficulty.name`). Only levels without a head start are offered.
  final String level;

  /// The play style (`Doctrine.name`), null: the level's own (the adaptive level adapts by itself).
  final String? doctrine;

  /// The round from which the player plays by hand again (null: never).
  final int? handBack;

  /// After how many rounds the computer player asks to be read and confirmed
  /// again when the player lets rounds run ("Run N rounds"). One of [askChoices].
  final int askEvery;

  static const List<int> askChoices = [3, 5, 10, 20];
  static const int defaultAskEvery = 5;

  const FullSettings({this.level = 'hardRules', this.doctrine, this.handBack, this.askEvery = defaultAskEvery});

  FullSettings copyWith(
          {String? level, String? doctrine, bool clearDoctrine = false, int? handBack, bool clearHandBack = false, int? askEvery}) =>
      FullSettings(
        level: level ?? this.level,
        doctrine: clearDoctrine ? null : (doctrine ?? this.doctrine),
        handBack: clearHandBack ? null : (handBack ?? this.handBack),
        askEvery: askEvery ?? this.askEvery,
      );

  Map<String, dynamic> toJson() => {
        'level': level,
        if (doctrine != null) 'doctrine': doctrine,
        if (handBack != null) 'handBack': handBack,
        if (askEvery != defaultAskEvery) 'askEvery': askEvery,
      };

  factory FullSettings.fromJson(Object? json) {
    if (json is! Map) return const FullSettings();
    final back = json['handBack'];
    return FullSettings(
      level: json['level'] is String ? json['level'] as String : 'hardRules',
      doctrine: json['doctrine'] is String ? json['doctrine'] as String : null,
      handBack: back is int && back > 0 ? back : null,
      askEvery: json['askEvery'] is int && askChoices.contains(json['askEvery']) ? json['askEvery'] as int : defaultAskEvery,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FullSettings &&
      other.level == level &&
      other.doctrine == doctrine &&
      other.handBack == handBack &&
      other.askEvery == askEvery;

  @override
  int get hashCode => Object.hash(level, doctrine, handBack, askEvery);
}

/// The areas the autopilot can take care of, in the order they are listed.
enum AutopilotArea {
  workers('Workers'),
  research('Research'),
  architects('Architects'),
  training('Training'),
  upgrades('Upgrades'),
  repair('Repairs'),
  rotation('Rotation'),
  combat('Combat AI'),
  settlers('Settlers');

  final String _label;
  const AutopilotArea(this._label);

  String get label => tr('autopilotArea:$name.title', fallback: _label);
}

/// What the autopilot hub keeps: a pause switch for everything and the order
/// in which the areas get the money (the first one is served first).
class HubSettings {
  /// Everything is paused ("Stop all"); the settings of each area stay.
  final bool paused;

  /// The areas, the one that gets the money first at the top.
  final List<AutopilotArea> order;

  /// How much the player hands over (a new game starts by hand).
  final ControlMode mode;

  /// The settings of the full mode.
  final FullSettings full;

  /// The areas that save up: the price of their next purchase is kept from the areas below them.
  final Set<AutopilotArea> saving;

  const HubSettings(
      {this.paused = false,
      this.order = defaultOrder,
      this.mode = ControlMode.manual,
      this.full = const FullSettings(),
      this.saving = const {}});

  /// Whether the areas rest: "Stop all", or a mode in which the player or the
  /// computer logic plays everything.
  bool get areasPaused => paused || mode != ControlMode.selective;

  static const List<AutopilotArea> defaultOrder = [
    AutopilotArea.workers,
    AutopilotArea.research,
    AutopilotArea.architects,
    AutopilotArea.training,
    AutopilotArea.upgrades,
    AutopilotArea.repair,
  ];

  /// Areas that cost nothing and so take no part in the order of the money
  /// (healing in the city is free, so is founding a city); they always run first.
  static const Set<AutopilotArea> free = {AutopilotArea.rotation, AutopilotArea.combat, AutopilotArea.settlers};

  /// The areas that spend money, so the ones that can save up (repairs cost nothing).
  static const Set<AutopilotArea> paying = {
    AutopilotArea.workers,
    AutopilotArea.research,
    AutopilotArea.architects,
    AutopilotArea.training,
    AutopilotArea.upgrades,
  };

  static const HubSettings standard = HubSettings();

  /// Where [area] stands in the money order (0: first).
  int rankOf(AutopilotArea area) => order.indexOf(area);

  HubSettings _copy({bool? paused, List<AutopilotArea>? order, ControlMode? mode, FullSettings? full, Set<AutopilotArea>? saving}) =>
      HubSettings(
        paused: paused ?? this.paused,
        order: order ?? this.order,
        mode: mode ?? this.mode,
        full: full ?? this.full,
        saving: saving ?? this.saving,
      );

  HubSettings withPaused(bool value) => _copy(paused: value);

  HubSettings withMode(ControlMode value) => _copy(mode: value);

  HubSettings withFull(FullSettings value) => _copy(full: value);

  /// [area] saves up, or not. Areas that cost nothing never do.
  HubSettings withSaving(AutopilotArea area, bool value) {
    if (!paying.contains(area) || saving.contains(area) == value) return this;
    return _copy(saving: value ? {...saving, area} : ({...saving}..remove(area)));
  }

  /// Moves [area] one place up (-1) or down (+1); at the ends nothing changes.
  HubSettings moved(AutopilotArea area, int by) {
    final from = order.indexOf(area);
    final to = from + by;
    if (from < 0 || to < 0 || to >= order.length) return this;
    final next = [...order]..removeAt(from);
    next.insert(to, area);
    return _copy(order: next);
  }

  bool get isDefault =>
      !paused && _sameOrder(order, defaultOrder) && mode == ControlMode.manual && full == const FullSettings() && saving.isEmpty;

  Map<String, dynamic> toJson() => {
        'paused': paused,
        'order': [for (final a in order) a.name],
        'mode': mode.name,
        'full': full.toJson(),
        if (saving.isNotEmpty) 'saving': [for (final a in order) if (saving.contains(a)) a.name],
      };

  /// Reads what [toJson] gave; anything unreadable gives the standard.
  factory HubSettings.fromJson(Object? json) {
    if (json is! Map) return standard;
    final names = json['order'];
    final order = <AutopilotArea>[];
    if (names is List) {
      for (final n in names) {
        for (final a in AutopilotArea.values) {
          if (a.name == n && !free.contains(a) && !order.contains(a)) order.add(a);
        }
      }
    }
    // Areas that a save does not know yet go to the end.
    for (final a in defaultOrder) {
      if (!order.contains(a)) order.add(a);
    }
    // A save from before the modes keeps working as it did: areas by choice.
    final mode = ControlMode.values.where((m) => m.name == json['mode']).firstOrNull ?? ControlMode.selective;
    final saved = json['saving'];
    return HubSettings(
      paused: json['paused'] == true,
      order: order,
      mode: mode,
      full: FullSettings.fromJson(json['full']),
      saving: {
        if (saved is List)
          for (final a in paying)
            if (saved.contains(a.name)) a,
      },
    );
  }

  static bool _sameOrder(List<AutopilotArea> a, List<AutopilotArea> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is HubSettings &&
      other.paused == paused &&
      _sameOrder(other.order, order) &&
      other.mode == mode &&
      other.full == full &&
      other.saving.length == saving.length &&
      other.saving.containsAll(saving);

  @override
  int get hashCode => Object.hash(paused, Object.hashAll(order), mode, full, Object.hashAllUnordered(saving));
}
