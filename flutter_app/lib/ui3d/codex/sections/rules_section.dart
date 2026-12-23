// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../codex_section.dart';

/// The rules tab. Its articles are written together with the translation of
/// the game; until then the tab says that there is none.
class RulesSection extends CodexSection {
  const RulesSection();

  @override
  CodexTab get tab => CodexTab.rules;

  @override
  IconData get icon => Icons.menu_book_outlined;

  @override
  List<CodexEntry> entries(CodexContext c) => const [];
}
