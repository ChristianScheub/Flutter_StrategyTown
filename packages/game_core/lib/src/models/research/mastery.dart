import 'package:equatable/equatable.dart';

/// A line of military mastery: a group of unit types whose attack and health
/// grow with repeatable research (see `MasteryRules`). Armour, navy and air
/// are rows of the table that cannot be bought yet.
enum MasteryLine { infantry, ranged, cavalry, siege, fortification, armour, navy, air }

/// A mastery level being researched at one university (the same slot a
/// technology would take). It becomes [level] of [line] when [turnsLeft] runs
/// out.
class ActiveMastery extends Equatable {
  final MasteryLine line;
  final int level;
  final int turnsLeft;
  const ActiveMastery(this.line, this.level, this.turnsLeft);

  ActiveMastery ticked() => ActiveMastery(line, level, turnsLeft - 1);

  Map<String, dynamic> toJson() => {'line': line.name, 'level': level, 'turnsLeft': turnsLeft};

  factory ActiveMastery.fromJson(Map<String, dynamic> json) => ActiveMastery(
        MasteryLine.values.firstWhere((l) => l.name == json['line']),
        json['level'] as int,
        json['turnsLeft'] as int,
      );

  @override
  List<Object?> get props => [line, level, turnsLeft];
}
