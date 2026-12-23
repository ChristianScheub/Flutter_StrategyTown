import 'package:equatable/equatable.dart';

/// The name of a text the engine writes in English, for a reader who shows it
/// in another language. It stands next to the English field (`label` and
/// `labelRef`, `why` and `whyRef` ...), is never saved, and is not part of the
/// equality of the object that carries it.
///
/// [key] is "section:name". [args] fill the {{placeholders}} of the text:
/// numbers (a decimal that the English rounds is given as written, "1.4"),
/// Roman era numbers, proper names and ids of the engine, never English words.
/// An id stands under a telling name ("techId", "incident", "resourceGive",
/// "resourceGet") and the reader puts the name in its own language. [count] is
/// set when the text has a plural: it picks the form and fills {{count}}.
class TextRef extends Equatable {
  final String key;
  final Map<String, Object> args;
  final int? count;

  const TextRef(this.key, [this.args = const {}, this.count]);

  @override
  List<Object?> get props => [key, args, count];
}
