/// A made-up language for tests: every English text, marked and made longer. It shows two things that English hides:
/// a text that does not come from the translations file has no marks, and a layout without room for a longer language
/// (German is about a third longer) overflows or cuts off.
library;

import 'dart:convert';

/// The marks around a translated text: characters the English texts do not use.
const open = '«';
const close = '»';

/// Values of the file that the code reads as settings and that must stay as they are.
const settings = {'common.namesInSentence'};

/// `{{placeholder}}` stays as it is, so that the values still get in.
final _part = RegExp(r'(\{\{[^}]*\}\})|([A-Za-z]+)');

/// "Attack" -> "«Attaacck»": each word grows by about [growth] of its length, its own letters repeated, so that lines
/// wrap where those of a longer language would.
String pseudoText(String english, {double growth = 0.35}) {
  final longer = english.replaceAllMapped(_part, (m) {
    final word = m[2];
    if (word == null) return m[1]!;
    var extra = (word.length * growth).round();
    final out = StringBuffer();
    for (var i = 0; i < word.length; i++) {
      out.write(word[i]);
      // Spread over the word, the first letter left alone.
      if (i > 0 && extra > 0 && i.isOdd) {
        out.write(word[i].toLowerCase());
        extra--;
      }
    }
    if (extra > 0) out.write(word[word.length - 1].toLowerCase() * extra);
    return out.toString();
  });
  return '$open$longer$close';
}

/// [translations] (the content of the file) with the English block replaced by the made-up language.
String pseudoTranslations(String translations) {
  final file = jsonDecode(translations) as Map<String, dynamic>;
  Object? walk(String path, Object? value) {
    if (value is Map<String, dynamic>) {
      return {for (final e in value.entries) e.key: walk(path.isEmpty ? e.key : '$path.${e.key}', e.value)};
    }
    if (value is! String || value.isEmpty || settings.contains(path)) return value;
    return pseudoText(value);
  }

  return jsonEncode({'en': walk('', file['en'])});
}

/// What is left of a shown [text] when everything translated is taken out. Translations sit in one another
/// ("«Buy «Kniights»»"), so the innermost go first. A translation the code cut short (its first sentence) has lost its
/// closing mark and counts as translated to the end.
String untranslatedPart(String text) {
  final marked = RegExp('$open[^$open$close]*$close');
  var rest = text;
  while (marked.hasMatch(rest)) {
    rest = rest.replaceAll(marked, ' ');
  }
  return rest.replaceAll(RegExp('$open[^$close]*\$'), ' ');
}
