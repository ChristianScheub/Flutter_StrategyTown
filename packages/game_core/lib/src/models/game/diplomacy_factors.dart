import 'package:equatable/equatable.dart';

import 'text_ref.dart';

/// One reason in an AI's answer to an offer: a label, a number (positive
/// speaks for a yes, negative for a no) and an optional note ("over 8 rounds,
/// ok", "fades in 40 rounds").
class DiplomacyFactor extends Equatable {
  final String label;
  final double value;
  final String? hint;

  /// [label] and [hint] as keys and values, for other languages. Not in [props].
  final TextRef? labelRef;
  final TextRef? hintRef;

  const DiplomacyFactor(this.label, this.value, [this.hint, this.labelRef, this.hintRef]);

  @override
  List<Object?> get props => [label, value, hint];
}

/// A hard reason that decides the answer by itself: no sum of other factors
/// outweighs it (a traitor, a war that is only a few rounds old, ...).
class DiplomacyVeto extends Equatable {
  final String label;
  final String? hint;

  /// [label] and [hint] as keys and values, for other languages. Not in [props].
  final TextRef? labelRef;
  final TextRef? hintRef;

  const DiplomacyVeto(this.label, [this.hint, this.labelRef, this.hintRef]);

  @override
  List<Object?> get props => [label, hint];
}

/// How an AI answers an offer, and why: the [factors] and the [vetoes] behind
/// the yes or no. The answer is a yes when no veto stands and the sum of the
/// factors is above [threshold].
class DiplomacyAnswer extends Equatable {
  /// The sum of the factors must be above this for a yes.
  static const double threshold = 0;

  /// A sum within this distance of the threshold is "unsure", not "likely".
  static const double closeCall = 10;

  final bool yes;

  /// The reason in one sentence, for the person who asks.
  final String why;

  /// [why] as a key and values, for other languages; null when [why] is empty. Not in [props].
  final TextRef? whyRef;
  final List<DiplomacyFactor> factors;
  final List<DiplomacyVeto> vetoes;

  /// With a no that a payment could turn into a yes: how many
  /// units of payment make the sum come out above the threshold. Null when no
  /// payment helps (a veto, a yes already, or an AI that takes none).
  final int? paymentUnits;

  const DiplomacyAnswer({
    required this.yes,
    required this.why,
    this.whyRef,
    this.factors = const [],
    this.vetoes = const [],
    this.paymentUnits,
  });

  double get sum => factors.fold(0.0, (a, f) => a + f.value);

  bool get vetoed => vetoes.isNotEmpty;

  /// How sure the answer is: a veto is certain, a sum close to the threshold is not.
  String get chance {
    if (vetoed) return yes ? 'likely yes' : 'likely no';
    if ((sum - threshold).abs() < closeCall) return 'unsure';
    return yes ? 'likely yes' : 'likely no';
  }

  @override
  List<Object?> get props => [yes, why, factors, vetoes, paymentUnits];
}
