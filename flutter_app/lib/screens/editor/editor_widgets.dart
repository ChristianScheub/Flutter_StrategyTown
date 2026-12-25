// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/map_library.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/scroll_hint.dart';
import '../start/start_backdrop.dart';

/// The target size of everything that is tapped in the map editor.
const editorTouch = 48.0;

/// The sentence for [issue].
String issueText(BuildContext context, MapIssue issue) => context.t('editor:issue_${issue.kind.name}',
    args: {'n': (issue.start ?? 0) + 1, 'm': (issue.other ?? 0) + 1});

/// The message for a map that was not stored.
String storeProblemText(BuildContext context, MapStoreProblem problem) => switch (problem) {
      MapStoreProblem.full => context.t('editor:notStoredFull'),
      MapStoreProblem.tooMany => context.t('editor:notStoredMany', args: {'count': MapLibrary.maxMaps}),
      MapStoreProblem.failed => context.t('editor:notStored'),
    };

/// A screen of the editor on the backdrop of the start screens, in the colours of the game.
class EditorFrame extends StatelessWidget {
  const EditorFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: HudStyle.theme(Theme.of(context)),
        child: Scaffold(
          backgroundColor: const Color(0xFF101826),
          body: Stack(fit: StackFit.expand, children: [
            const StartBackdrop(),
            const ColoredBox(color: Color(0xB3080C13)),
            SafeArea(child: child),
          ]),
        ),
      );
}

/// Back, the title and a line under it, and what the screen offers at the right.
class EditorHeader extends StatelessWidget {
  const EditorHeader({super.key, required this.title, this.subtitle, this.actions = const [], required this.onBack});

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Row(children: [
          IconButton.outlined(
              key: const ValueKey('back'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              style: IconButton.styleFrom(minimumSize: const Size.square(editorTouch)),
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: HudStyle.gold)),
              if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
            ]),
          ),
          ...actions,
        ]),
      );
}

/// The picture above and the controls below; held sideways the picture at the left and the controls at the right. The
/// header and the buttons stay, what is between them scrolls.
class EditorLayout extends StatelessWidget {
  const EditorLayout({super.key, required this.header, required this.picture, required this.controls, required this.buttons, this.share = .5});

  final Widget header;
  final Widget picture;
  final List<Widget> controls;
  final Widget buttons;

  /// The most of an upright screen's height that the controls take before they scroll.
  final double share;

  @override
  Widget build(BuildContext context) => EditorFrame(
        child: LayoutBuilder(builder: (context, c) {
          final sideways = c.maxWidth > c.maxHeight && MediaQuery.textScalerOf(context).scale(1) < 1.35;
          final scroll = ScrollHint(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: controls));
          final foot = Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 10), child: buttons);
          if (sideways) {
            return Row(children: [
              Expanded(child: picture),
              SizedBox(
                width: (c.maxWidth * .45).clamp(280, 380),
                child: ColoredBox(color: HudStyle.panelSolid, child: Column(children: [header, Expanded(child: scroll), foot])),
              ),
            ]);
          }
          // Very large text leaves no room for both: then the picture scrolls with the controls.
          final large = MediaQuery.textScalerOf(context).scale(1) >= 1.35 && (c.maxWidth < 600 || c.maxHeight < 700);
          // Wide enough: the picture beside what scrolls, so that both show at once.
          if (large && c.maxWidth >= 600) {
            return Column(children: [
              header,
              Expanded(child: ColoredBox(color: HudStyle.panelSolid, child: Row(children: [Expanded(child: picture), Expanded(child: scroll)]))),
              foot,
            ]);
          }
          if (large) {
            return Column(children: [
              header,
              Expanded(
                child: ColoredBox(
                  color: HudStyle.panelSolid,
                  child: ScrollHint(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [SizedBox(height: c.maxHeight < 500 ? 120 : 240, child: picture), ...controls])),
                ),
              ),
              foot,
            ]);
          }
          return Column(children: [
            header,
            // The picture takes what the controls leave; they take at most [share] of the screen.
            Expanded(child: picture),
            DecoratedBox(
              decoration: const BoxDecoration(color: HudStyle.panelSolid, border: Border(top: BorderSide(color: HudStyle.rim))),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(constraints: BoxConstraints(maxHeight: c.maxHeight * share), child: IntrinsicHeight(child: scroll)),
                foot,
              ]),
            ),
          ]);
        }),
      );
}

/// A row of choices, one of them marked; each at least [editorTouch] high, wrapped where they do not fit.
class EditorChoice<T> extends StatelessWidget {
  const EditorChoice({super.key, required this.keyPrefix, required this.values, required this.id, required this.label, required this.value, required this.onChanged});

  final String keyPrefix;
  final List<T> values;
  final String Function(T) id;
  final Widget Function(T) label;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 4, runSpacing: 6, children: [
        for (final v in values)
          Semantics(
            selected: v == value,
            button: true,
            child: InkWell(
              key: ValueKey('$keyPrefix-${id(v)}'),
              borderRadius: BorderRadius.circular(HudStyle.radius),
              onTap: () => onChanged(v),
              child: Container(
                constraints: const BoxConstraints(minHeight: editorTouch, minWidth: editorTouch),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: v == value ? const Color(0x55E3C27E) : const Color(0xFF1D2736),
                  border: Border.all(color: v == value ? HudStyle.gold : HudStyle.rim, width: v == value ? 2 : 1),
                  borderRadius: BorderRadius.circular(HudStyle.radius),
                ),
                child: Center(widthFactor: 1, heightFactor: 1, child: label(v)),
              ),
            ),
          ),
      ]);
}

/// Asks a yes or no; [safe] is the strong button.
Future<bool> confirm(BuildContext context, {required String title, required String text, required String doIt, required String safe}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialog) => HudStyle.themed(
      context,
      AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(key: const ValueKey('confirm'), onPressed: () => Navigator.pop(dialog, true), child: Text(doIt)),
          FilledButton(key: const ValueKey('keep'), onPressed: () => Navigator.pop(dialog, false), child: Text(safe)),
        ],
      ),
    ),
  );
  return answer ?? false;
}
