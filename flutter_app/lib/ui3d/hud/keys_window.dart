// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';

/// One line of the list: the keys that do it (any of them) and what they do.
typedef KeyHelp = (List<String> keys, String what);

/// The keys and mouse actions of the map, opened with `?`: a card as large as
/// its content, in two columns where there is room.
class KeysWindow extends StatelessWidget {
  const KeysWindow({super.key});

  static const Map<String, List<KeyHelp>> groups = {
    'map': [
      (['←', '↑', '↓', '→'], 'move'),
      (['+', '−'], 'zoom'),
      (['M'], 'worldMap'),
      (['C'], 'firstCity'),
      (['T'], 'towerReach'),
    ],
    'turnAndUnits': [
      (['Enter'], 'endTurn'),
      (['Space'], 'nextIdle'),
      (['N'], 'nextNeedsYou'),
      (['B'], 'foundCity'),
      (['Esc', 'Right click'], 'cancelClose'),
    ],
    'windows': [
      (['R'], 'research'),
      (['D'], 'diplomacy'),
      (['S'], 'statistics'),
      (['A'], 'army'),
      (['?'], 'thisList'),
    ],
  };

  static const double _columnWidth = 320;
  static const double _gap = 32;

  static Future<void> show(BuildContext context) {
    final theme = HudStyle.theme(Theme.of(context));
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (_) => Theme(data: theme, child: const KeysWindow()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final two = MediaQuery.sizeOf(context).width >= 2 * _columnWidth + _gap + 80;
    Widget column(Iterable<String> titles) => SizedBox(
          width: _columnWidth,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            for (final title in titles) _group(context, title, groups[title]!),
          ]),
        );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: true,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Container(
            key: const ValueKey('keysCard'),
            width: (two ? 2 * _columnWidth + _gap : _columnWidth) + 42,
            decoration: HudStyle.box(color: const Color(0xFF131A24), radius: 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 6, 6),
                child: Row(children: [
                  const Icon(Icons.keyboard, color: HudStyle.gold, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(context.t('keysWindow:title'), style: TextStyle(color: HudStyle.gold, fontSize: 19, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    tooltip: context.t('common:close'),
                    constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
                    icon: const Icon(Icons.close, color: HudStyle.muted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ]),
              ),
              const Divider(height: 1, color: HudStyle.rim),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                  child: two
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          column(['map', 'windows']),
                          const SizedBox(width: _gap),
                          column(['turnAndUnits']),
                        ])
                      : column(groups.keys),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _group(BuildContext context, String title, List<KeyHelp> lines) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(context.t('keysWindow:$title').toUpperCase(),
              style: const TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        ),
        for (final (keys, what) in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(
                  width: 132,
                  child: Wrap(spacing: 4, runSpacing: 4, children: [
                    for (final k in keys) _cap(_keyName(context, k)),
                  ])),
              const SizedBox(width: 10),
              Expanded(child: Text(context.t('keysWindow:$what'), style: const TextStyle(color: HudStyle.text, fontSize: 13.5))),
            ]),
          ),
      ]);

  /// A key as it looks on a keyboard.
  /// A key as it is written on its cap: letters and Esc as they are, the named ones in the app's language.
  static String _keyName(BuildContext context, String key) => switch (key) {
        'Right click' => context.t('keyCaps:rightClick'),
        'Enter' => context.t('keyCaps:enter'),
        'Space' => context.t('keyCaps:space'),
        _ => key,
      };

  Widget _cap(String label) => Container(
        constraints: const BoxConstraints(minWidth: 28, minHeight: 26),
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: const BoxDecoration(
          color: Color(0x1FFFFFFF),
          borderRadius: BorderRadius.all(Radius.circular(6)),
          boxShadow: [BoxShadow(color: Color(0x66000000), offset: Offset(0, 2))],
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(label, style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      );
}
