import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';


/// One line of a city's training plan.
class TrainLine {
  final int id;
  final UnitType type;

  /// Units per round for a line that repeats, else the units still to train.
  final int count;

  /// Repeats every round (until [untilCities] cities, when given).
  final bool everyRound;
  final int? untilCities;

  const TrainLine(this.id, this.type, this.count, {this.everyRound = false, this.untilCities});

  TrainLine copyWith({int? count}) =>
      TrainLine(id, type, count ?? this.count, everyRound: everyRound, untilCities: untilCities);

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'count': count,
        'every': everyRound,
        if (untilCities != null) 'until': untilCities,
      };

  static TrainLine? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], count = json['count'];
    UnitType? type;
    for (final t in UnitType.values) {
      if (t.name == json['type']) type = t;
    }
    if (id is! int || count is! int || type == null || count < 1) return null;
    return TrainLine(id, type, count,
        everyRound: json['every'] == true, untilCities: json['until'] is int ? json['until'] as int : null);
  }
}

/// When a city trains its lines.
enum TrainWhen {
  always('Always'),
  atWar('At war only');

  final String _label;
  const TrainWhen(this._label);

  String get label => tr('trainWhen:$name.title', fallback: _label);
}

/// The rule row of one city: when it trains and how much of the store it
/// leaves alone.
class TrainRule {
  final TrainWhen when;
  final int reserve;
  const TrainRule({this.when = TrainWhen.always, this.reserve = 25});

  static const List<int> reserveChoices = [0, 10, 25, 40];

  TrainRule copyWith({TrainWhen? when, int? reserve}) => TrainRule(when: when ?? this.when, reserve: reserve ?? this.reserve);

  Map<String, dynamic> toJson() => {'when': when.name, 'reserve': reserve};

  factory TrainRule.fromJson(Object? json) {
    if (json is! Map) return const TrainRule();
    final reserve = json['reserve'];
    return TrainRule(
      when: TrainWhen.values.where((w) => w.name == json['when']).firstOrNull ?? TrainWhen.always,
      reserve: reserve is int && reserveChoices.contains(reserve) ? reserve : 25,
    );
  }

  @override
  bool operator ==(Object other) => other is TrainRule && other.when == when && other.reserve == reserve;

  @override
  int get hashCode => Object.hash(when, reserve);
}
