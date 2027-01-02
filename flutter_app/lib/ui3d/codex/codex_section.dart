// The contract between the encyclopedia window and its tabs. A tab lives in one
// file of `sections/`: it lists its entries and may draw its own page; the
// window does the tabs, the list, the search and the navigation.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'codex_strings.dart';
import 'codex_widgets.dart';

enum CodexTab { start, units, buildings, research, scenarios, rules }

/// One thing that can be looked up: a tab and the id of an entry in it.
@immutable
class CodexRef {
  final CodexTab tab;
  final String id;

  /// A place inside the entry to open at (null: its top). Not part of which
  /// entry it is.
  final String? part;

  const CodexRef(this.tab, this.id, {this.part});
  CodexRef.unit(UnitType type) : this(CodexTab.units, type.name);
  CodexRef.building(BuildingType type) : this(CodexTab.buildings, type.name);
  const CodexRef.tech(String id) : this(CodexTab.research, id);
  const CodexRef.scenario(String id) : this(CodexTab.scenarios, id);
  const CodexRef.rule(String id, {String? part}) : this(CodexTab.rules, id, part: part);

  /// The article of the counter types, with [role] unfolded.
  CodexRef.counterTypes([CombatRole? role]) : this.rule(RuleArticle.counterTypes.name, part: role?.name);

  @override
  bool operator ==(Object other) => other is CodexRef && other.tab == tab && other.id == id;

  @override
  int get hashCode => Object.hash(tab, id);

  @override
  String toString() => '${tab.name}/$id';
}

/// One row of a tab's list, and what the plain page shows of it.
class CodexEntry {
  final CodexRef ref;
  final String title;

  /// The second line of the row.
  final String subtitle;

  /// The header the row stands under in its list ('' for none).
  final String group;

  /// The chip it belongs to (null: shown under "All" only).
  final String? filter;

  /// The era badge (null: none).
  final int? era;

  /// Whether the player has it (null: no game, or nothing to unlock).
  final bool? unlocked;

  /// The name of the technology it still needs.
  final String? needs;

  /// The sentences of the plain page ('' for none).
  final String text;

  /// The picture, drawn at the given size.
  final Widget Function(double size) art;

  const CodexEntry({
    required this.ref,
    required this.title,
    required this.art,
    this.subtitle = '',
    this.group = '',
    this.filter,
    this.era,
    this.unlocked,
    this.needs,
    this.text = '',
  });
}

/// What a tab gets to build its entries and pages.
class CodexContext {
  /// The running game (null: none, nothing is locked then).
  final GameState? state;
  final CodexStrings strings;

  /// Room for the list beside the page.
  final bool wide;

  /// The place inside the shown entry that a link asked for.
  final String? part;

  /// Goes to another entry, of this tab or another.
  final void Function(CodexRef ref) open;

  /// The entry of [ref] (null: nothing lists it).
  final CodexEntry? Function(CodexRef ref) find;

  const CodexContext({
    required this.state,
    required this.strings,
    required this.wide,
    this.part,
    required this.open,
    required this.find,
  });

  Set<String> get researched {
    final s = state;
    return s == null ? const {} : s.researchOf(s.currentPlayerId).completed.toSet();
  }
}

abstract class CodexSection {
  const CodexSection();

  CodexTab get tab;
  IconData get icon;

  /// The chips over the list, as (filter id, label).
  List<(String, String)> filters(CodexContext c) => const [];

  /// Every entry of the tab, in the order of the list: the entries of a group
  /// stand together.
  List<CodexEntry> entries(CodexContext c);

  /// The page of [entry]. The plain one shows what every entry has.
  Widget page(CodexContext c, CodexEntry entry) => CodexEntryPage(context: c, entry: entry);
}
