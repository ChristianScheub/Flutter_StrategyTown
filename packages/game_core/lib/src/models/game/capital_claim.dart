import 'package:equatable/equatable.dart';

/// A captured capital whose countdown runs (see `CapitalRules`): [holder]
/// keeps the old capital [cityId] of [loser]; at the end of the round
/// [lastRound] the realm of [loser] passes to it.
class CapitalClaim extends Equatable {
  final String loser;
  final String cityId;
  final String holder;
  final int lastRound;

  const CapitalClaim({required this.loser, required this.cityId, required this.holder, required this.lastRound});

  CapitalClaim copyWith({String? holder, int? lastRound}) => CapitalClaim(
      loser: loser, cityId: cityId, holder: holder ?? this.holder, lastRound: lastRound ?? this.lastRound);

  Map<String, dynamic> toJson() => {'loser': loser, 'city': cityId, 'holder': holder, 'lastRound': lastRound};

  factory CapitalClaim.fromJson(Map<String, dynamic> json) => CapitalClaim(
        loser: json['loser'] as String,
        cityId: json['city'] as String,
        holder: json['holder'] as String,
        lastRound: json['lastRound'] as int,
      );

  @override
  List<Object?> get props => [loser, cityId, holder, lastRound];
}
