/// Texts written into the code of the app. What the player reads belongs in `flutter_app/assets/i18n/translations.json`
/// (docs/i18n.md); this finds the string literals that look as if they should be there.
library;

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// The named arguments whose value a widget shows.
const _shownArguments = {
  'errorText',
  'helperText',
  'hintText',
  'label',
  'labelText',
  'message',
  'semanticLabel',
  'semanticsLabel',
  'subtitle',
  'text',
  'title',
  'tooltip',
};

/// The widgets whose first argument is shown.
const _textWidgets = {'Text', 'SelectableText'};

/// Calls whose strings nobody reads in the game: names of widgets, patterns, the log.
const _notShownCalls = {'Key', 'ValueKey', 'PageStorageKey', 'RegExp', 'print', 'debugPrint', 'log', 'engineLog', 'eventLog'};

final _twoLetters = RegExp('[A-Za-z]{2,}');

/// The classes of what is thrown: `FormatException`, `StateError` (not a function such as `showError`).
final _thrown = RegExp(r'^_?[A-Z]\w*(Exception|Error)$');
final _capitalisedWord = RegExp(r'(^|[^A-Za-z])[A-Z][a-z]+');
final _twoWords = RegExp('[A-Za-z]{2,} [A-Za-z]{2,}');

/// "section:key.path" of a translation.
final _textKey = RegExp(r'^[a-z][A-Za-z]*:[A-Za-z0-9_.{}]*$');
final _path = RegExp(r'^\S*/\S*$|\.(dart|fmat|frag|glb|jpg|json|ogg|png|ttf|vert|wav)\b');

/// `lumberCamp`, `game_save_`, `EXT_color_buffer_float`: names in the code, not words.
final _identifier = RegExp(r'^[A-Za-z0-9_.:{}\-]*([a-z][A-Z]|[A-Za-z]_|[a-z]\.[a-z])[A-Za-z0-9_.:{}\-]*$');

/// Whether [text] reads like a word or a sentence of the game: a capitalised word, or two words in a row.
bool readsLikeText(String text) =>
    !_textKey.hasMatch(text) &&
    !_path.hasMatch(text) &&
    !_identifier.hasMatch(text) &&
    (_capitalisedWord.hasMatch(text) || _twoWords.hasMatch(text));

/// The string literals in the Dart [source] that a player could read, in the order of the file; what an interpolation
/// puts in shows as `{}`. A literal counts when it is put straight into a widget that shows it, or when it reads like
/// text wherever it is (a label in an enum, a `switch` that names things).
List<String> fixedTexts(String source) {
  final found = <String>[];
  parseString(content: source, throwIfDiagnostics: false).unit.accept(_Literals(found));
  return found;
}

/// The name of what is called: `Text`, `ValueKey`, `debugPrint`, `FormatException`, `t` of `context.t`.
String? _calledName(AstNode? node) {
  if (node is MethodInvocation) return node.methodName.name;
  if (node is InstanceCreationExpression) return node.constructorName.type.name.lexeme;
  return null;
}

class _Literals extends RecursiveAstVisitor<void> {
  _Literals(this.found);

  final List<String> found;

  /// Where nobody reads a string: thrown and asserted messages, `toString`, the calls of [_notShownCalls], font names.
  bool _hidden(AstNode node) {
    for (AstNode? p = node.parent; p != null; p = p.parent) {
      if (p is ThrowExpression || p is Assertion || p is Annotation || p is Directive) return true;
      if (p is MethodDeclaration && p.name.lexeme == 'toString') return true;
      if (p is NamedArgument && p.name.lexeme == 'fontFamily') return true;
      final name = _calledName(p);
      if (name != null && (_notShownCalls.contains(name) || _thrown.hasMatch(name))) return true;
    }
    return false;
  }

  /// Whether the literal goes into something that shows it: as it is, or as one of the values an expression picks or
  /// joins (`on ? 'attack' : 'defend'`, `name ?? 'nobody'`, a `switch`, `'gold ' + n`, `'${open ? 'on' : 'off'}'`).
  bool _shown(Expression node) {
    var value = node;
    while (true) {
      final parent = value.parent;
      if (parent is ConditionalExpression && value != parent.condition ||
          parent is BinaryExpression && const {'??', '+'}.contains(parent.operator.lexeme) ||
          parent is ParenthesizedExpression ||
          parent is SwitchExpression && value != parent.expression) {
        value = parent as Expression;
      } else if (parent is SwitchExpressionCase && value == parent.expression || parent is InterpolationExpression) {
        value = parent!.parent! as Expression;
      } else if (parent is NamedArgument) {
        return _shownArguments.contains(parent.name.lexeme);
      } else {
        // The first argument that has no name: `Text(key: k, 'attack')`.
        return parent is ArgumentList &&
            _textWidgets.contains(_calledName(parent.parent)) &&
            parent.arguments.where((a) => a is! NamedArgument).firstOrNull == value;
      }
    }
  }

  void _take(StringLiteral node, String text) {
    if (!_twoLetters.hasMatch(text.replaceAll('{}', ' ')) || _hidden(node)) return;
    if ((_shown(node) && !_textKey.hasMatch(text)) || readsLikeText(text)) found.add(text);
  }

  /// The fixed parts of a literal, `{}` where a value comes in.
  String _text(StringLiteral node) => switch (node) {
        SimpleStringLiteral() => node.value,
        AdjacentStrings() => node.strings.map(_text).join(),
        StringInterpolation() => node.elements.map((e) => e is InterpolationString ? e.value : '{}').join(),
      };

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) => _take(node, _text(node));

  @override
  void visitStringInterpolation(StringInterpolation node) {
    _take(node, _text(node));
    // A literal inside a ${…} is one of its own: "${on ? 'On' : 'Off'}".
    super.visitStringInterpolation(node);
  }

  @override
  void visitAdjacentStrings(AdjacentStrings node) {
    _take(node, _text(node));
    for (final part in node.strings) {
      if (part is StringInterpolation) part.visitChildren(this);
    }
  }
}
