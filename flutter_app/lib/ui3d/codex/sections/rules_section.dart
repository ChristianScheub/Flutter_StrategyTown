// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../hud/hud_style.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';
import 'rules_articles.dart';

/// The rules tab: one short article per part of the game.
class RulesSection extends CodexSection {
  const RulesSection();

  @override
  CodexTab get tab => CodexTab.rules;

  @override
  IconData get icon => Icons.menu_book_outlined;

  @override
  List<CodexEntry> entries(CodexContext c) => [
        for (final article in RuleArticle.values)
          () {
            final doc = RuleDoc(c, article);
            return CodexEntry(
              ref: CodexRef.rule(article.name),
              title: doc.title,
              subtitle: doc.subtitle,
              text: doc.words,
              art: (size) => Icon(ruleIcon(article), color: HudStyle.gold, size: size * 0.6),
            );
          }(),
      ];

  @override
  Widget page(CodexContext c, CodexEntry entry) {
    final doc = RuleDoc(c, RuleArticle.values.byName(entry.ref.id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(doc.title,
          style: TextStyle(color: HudStyle.gold, fontSize: c.wide ? 28 : 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(doc.intro, style: TextStyle(color: HudStyle.text, fontSize: c.wide ? 15 : 14, height: 1.35)),
      for (final (title, child) in doc.blocks) CodexBlock(title, child: child),
    ]);
  }
}
