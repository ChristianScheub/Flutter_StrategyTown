// The building blocks the pages of all tabs are made of.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../utils/amounts.dart';
import '../hud/hud_style.dart';
import '../hud/model_icon.dart';
import 'codex_section.dart';

const codexCard = Color(0x0FFFFFFF);
const codexTile = Color(0xFF18212F);

/// The round frame of a picture.
class CodexDisc extends StatelessWidget {
  final double size;
  final Widget child;
  final Color? ring;

  const CodexDisc({super.key, required this.size, required this.child, this.ring});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(colors: [Color(0xFF3A4860), Color(0xFF1A2230)]),
          border: Border.all(color: ring ?? const Color(0x33E3C27E), width: ring == null ? 1 : 2.2),
        ),
        child: child,
      );
}

class CodexEraBadge extends StatelessWidget {
  final int era;

  const CodexEraBadge(this.era, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 24),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: HudStyle.muted)),
        child: Text(EraRules.romanOf(era),
            style: const TextStyle(color: HudStyle.muted, fontSize: 10.5, fontWeight: FontWeight.w800)),
      );
}

/// A small fact in a rounded box.
class CodexPill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? tone;

  const CodexPill(this.text, {super.key, this.icon, this.tone});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tone?.withValues(alpha: 0.6) ?? const Color(0x33FFFFFF)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: tone ?? HudStyle.muted), const SizedBox(width: 4)],
          Flexible(
            child: Text(text,
                style: TextStyle(color: tone ?? HudStyle.text, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

/// The small gold heading of a list group or a page block.
class CodexHeading extends StatelessWidget {
  final String text;
  final String? trailing;

  const CodexHeading(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final title = Text(text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1));
    if (trailing == null) return title;
    // (what stands at the end goes to a line of its own where the two do not fit)
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      children: [title, Text(trailing!, style: const TextStyle(color: HudStyle.muted, fontSize: 12))],
    );
  }
}

/// A titled part of a page.
class CodexBlock extends StatelessWidget {
  final String title;
  final String? trailing;
  final Widget child;

  const CodexBlock(this.title, {super.key, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.only(bottom: 7), child: CodexHeading(title, trailing: trailing)),
          child,
        ]),
      );
}

/// The head of a page: picture, name, facts, whether the player has it, text.
class CodexHero extends StatelessWidget {
  final bool wide;
  final Widget Function(double size) art;
  final String title;
  final List<Widget> pills;

  /// (icon, colour, words), or null.
  final (IconData, Color, String)? status;
  final String text;

  const CodexHero({
    super.key,
    required this.wide,
    required this.art,
    required this.title,
    this.pills = const [],
    this.status,
    this.text = '',
  });

  @override
  Widget build(BuildContext context) {
    final words = text.isEmpty
        ? null
        : Text(text, style: TextStyle(color: HudStyle.text, fontSize: wide ? 15 : 14, height: 1.35));
    final (icon, tone, line) = status ?? (null, null, null);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        CodexDisc(
            size: wide ? 138 : 100,
            ring: HudStyle.gold.withValues(alpha: 0.55),
            child: art(wide ? 112 : 80)),
        SizedBox(width: wide ? 18 : 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(color: HudStyle.gold, fontSize: wide ? 28 : 21, fontWeight: FontWeight.w800)),
            if (pills.isNotEmpty) ...[const SizedBox(height: 6), Wrap(spacing: 6, runSpacing: 6, children: pills)],
            if (line != null) ...[
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: tone, size: 16),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(line,
                        style: TextStyle(color: tone, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.25))),
              ]),
            ],
            if (wide && words != null) ...[const SizedBox(height: 8), words],
          ]),
        ),
      ]),
      if (!wide && words != null) ...[const SizedBox(height: 10), words],
    ]);
  }
}

/// Numbers as tiles, at most [columns] in a row.
class CodexStatGrid extends StatelessWidget {
  final int columns;

  /// (icon, value, label).
  final List<(IconData, String, String)> stats;

  const CodexStatGrid({super.key, required this.columns, required this.stats});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        if (stats.isEmpty) return const SizedBox.shrink();
        final cols = stats.length < columns ? stats.length : columns;
        final width = (size.maxWidth - (cols - 1) * 8) / cols;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (icon, value, label) in stats)
            Container(
              width: width,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                  color: codexTile,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0x26E3C27E))),
              child: Column(children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 15, color: HudStyle.muted),
                    const SizedBox(width: 5),
                    Text(value,
                        style: const TextStyle(color: HudStyle.text, fontSize: 19, fontWeight: FontWeight.w800)),
                  ]),
                ),
                Text(label,
                    textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
              ]),
            ),
        ]);
      });
}

/// A price in the game's resources.
class CodexCost extends StatelessWidget {
  final Map<ResourceType, int> cost;
  final String? note;

  const CodexCost(this.cost, {super.key, this.note});

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final e in cost.entries)
          Row(mainAxisSize: MainAxisSize.min, children: [
            ResourceIcon(e.key, size: 19),
            const SizedBox(width: 5),
            Text(shortAmount(e.value),
                style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w800)),
          ]),
        if (note != null) Text(note!, style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
      ]);
}

/// A row that leads to another entry.
class CodexLink extends StatelessWidget {
  final Widget art;
  final String kicker, title;
  final VoidCallback onTap;

  const CodexLink({super.key, required this.art, required this.kicker, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: codexCard,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: HudStyle.touch + 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(children: [
                SizedBox(width: 36, child: Center(child: art)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(kicker, style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
                        Text(title,
                            style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700)),
                      ]),
                ),
                const Icon(Icons.chevron_right, color: HudStyle.gold, size: 20),
              ]),
            ),
          ),
        ),
      );
}

/// The plain page of an entry: its head. A tab with more to say draws its own.
class CodexEntryPage extends StatelessWidget {
  final CodexContext context;
  final CodexEntry entry;

  const CodexEntryPage({super.key, required this.context, required this.entry});

  @override
  Widget build(BuildContext buildContext) {
    final s = context.strings;
    final unlocked = entry.unlocked;
    return CodexHero(
      wide: context.wide,
      art: entry.art,
      title: entry.title,
      pills: [
        if (entry.group.isNotEmpty && entry.era == null) CodexPill(entry.group),
        if (entry.era != null) CodexPill(s.era(entry.era!)),
      ],
      status: unlocked == null
          ? null
          : unlocked
              ? (Icons.check_circle, HudStyle.good, s.available)
              : (Icons.lock_outline, HudStyle.gold, entry.needs == null ? s.locked : s.needsResearch(entry.needs!)),
      text: entry.text,
    );
  }
}
