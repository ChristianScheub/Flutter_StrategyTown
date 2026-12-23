/// The engine's sentences and labels in the language of the app. The engine writes English and hands over a [TextRef]
/// next to it (game_core, models/game/text_ref.dart); helpers that several screens share for engine things go here.
library;

import 'package:game_core/game_core.dart';

import 'app_texts.dart';
import 'engine_texts.dart';

/// [english], the engine's own string, in the language of the app: the text [ref] names, or [english] where the engine
/// gives no reference or the file does not have the key.
String sentence(TextRef? ref, String english) => ref == null
    ? english
    : tr(ref.key,
        args: {for (final MapEntry(:key, :value) in ref.args.entries) key: _argument(key, value)},
        count: ref.count,
        fallback: english);

/// [sentence] for a text that may be missing, such as the hint of a factor.
String? sentenceOrNull(TextRef? ref, String? english) => english == null ? null : sentence(ref, english);

/// [DiplomacyOpinion.word] ("neutral") in the language of the app.
String opinionWord(DiplomacyOpinion o) => tr('opinionWord:${o.word}', fallback: o.word);

/// [DiplomacyAnswer.chance] ("likely yes", "likely no" or "unsure"), worked out from the numbers as the engine does.
String chanceWord(DiplomacyAnswer a) => !a.vetoed && (a.sum - DiplomacyAnswer.threshold).abs() < DiplomacyAnswer.closeCall
    ? tr('diplomacyForecastText:unsure')
    : tr(a.yes ? 'diplomacyForecastText:likelyYes' : 'diplomacyForecastText:likelyNo');

extension DiplomaticStatusTexts on DiplomaticStatus {
  /// On its own ("War"); [inSentence] is the form inside a sentence ("war").
  String get title => tr('diplomaticStatus:$name', fallback: label);
  String get inSentence => tr('diplomaticStatusInline:$name', fallback: label.toLowerCase());
}

extension ProposalKindTexts on ProposalKind {
  /// On its own ("Peace"); [inSentence] is the form inside a sentence ("peace").
  String get title => tr('proposalKind:$name', fallback: label);
  String get inSentence => tr('proposalKindInline:$name', fallback: label.toLowerCase());
}

/// An id the engine puts into a text, as its name. Every other argument is shown as it is.
Object _argument(String name, Object value) => switch (name) {
      'techId' => techNameIn(null, '$value'),
      'resourceGive' || 'resourceGet' => ResourceType.values.asNameMap()['$value']?.wordIn(null) ?? value,
      'incident' => tr('incidentKind:$value', fallback: '$value'),
      _ => value,
    };
