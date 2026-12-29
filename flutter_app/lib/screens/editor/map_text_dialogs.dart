// A map as a text: shown to be copied, and pasted to be taken in.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/map_library.dart';
import '../../ui3d/hud/hud_style.dart';
import 'editor_widgets.dart';

/// A window that scrolls as a whole, so that everything in it can be reached on a low screen with the keyboard up.
class _TextWindow extends StatelessWidget {
  const _TextWindow({required this.title, required this.children, required this.buttons});

  final String title;
  final List<Widget> children;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: HudStyle.gold)),
              const SizedBox(height: 10),
              ...children,
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: buttons),
            ]),
          ),
        ),
      );
}

const Size _button = Size(editorTouch, editorTouch);

/// Gives a text field the name a screen reader says, without showing it.
class _Named extends StatelessWidget {
  const _Named({required this.name, required this.child});

  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(child: Semantics(label: name, child: child));
}

/// The text of a map, to be sent to someone.
class MapExportDialog extends StatefulWidget {
  const MapExportDialog({super.key, required this.name, required this.text});

  final String name;
  final String text;

  @override
  State<MapExportDialog> createState() => _MapExportDialogState();
}

class _MapExportDialogState extends State<MapExportDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.text);
  bool _copied = false;
  bool _failed = false;
  final FocusNode _field = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.text));
    } catch (e) {
      // A browser may refuse: the player is told, and the text is marked to be copied by hand.
      debugPrint('The map text could not be copied: $e');
      if (!mounted) return;
      setState(() {
        _copied = false;
        _failed = true;
      });
      _field.requestFocus();
      _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
      return;
    }
    if (mounted) {
      setState(() {
        _copied = true;
        _failed = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _TextWindow(
        title: context.t('editor:exportTitle', args: {'name': widget.name}),
        buttons: [
          TextButton(
              key: const ValueKey('close'),
              style: TextButton.styleFrom(minimumSize: _button),
              onPressed: () => Navigator.pop(context),
              child: Text(context.t('common:close'))),
          FilledButton.icon(
              key: const ValueKey('copy-text'),
              style: FilledButton.styleFrom(minimumSize: _button),
              onPressed: _copy,
              icon: const Icon(Icons.copy),
              label: Text(context.t('editor:copyText'))),
        ],
        children: [
          Text(context.t('editor:exportHelp'), style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          _Named(
            name: context.t('editor:mapText'),
            child: TextField(
              key: const ValueKey('export-text'),
              controller: _text,
              focusNode: _field,
              readOnly: true,
              minLines: 2,
              maxLines: 4,
              style: const TextStyle(fontSize: 12),
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
          Semantics(
            liveRegion: true,
            child: _copied
                ? Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('editor:copied')))
                : _failed
                    ? Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(context.t('editor:copyFailed'),
                            key: const ValueKey('copy-failed'), style: const TextStyle(color: HudStyle.bad)))
                    : const SizedBox.shrink(),
          ),
        ],
      );
}

/// A field for the text of a map. Pops with the key of the map it became, null when the player let it be.
class MapImportDialog extends StatefulWidget {
  const MapImportDialog({super.key, required this.fallbackName});

  /// The name of a map that comes without one.
  final String fallbackName;

  @override
  State<MapImportDialog> createState() => _MapImportDialogState();
}

class _MapImportDialogState extends State<MapImportDialog> {
  final TextEditingController _text = TextEditingController();

  /// Why the text in the field was not taken in; gone as soon as the text is another one.
  MapImport? _refused;
  String _last = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      if (_text.text == _last) return;
      setState(() {
        _last = _text.text;
        _refused = null;
      });
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text != null && text.isNotEmpty && mounted) _text.text = text;
    } catch (e) {
      // A browser may not let the game read: the field takes a paste by hand.
      debugPrint('The clipboard could not be read: $e');
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() => _busy = true);
    final done = await MapLibrary.importText(_text.text, fallback: widget.fallbackName);
    if (!mounted) return;
    if (done.key != null) {
      Navigator.pop(context, done.key);
    } else {
      setState(() {
        _busy = false;
        _refused = done;
      });
    }
  }

  String? _why(BuildContext context) {
    final refused = _refused;
    if (refused == null) return null;
    return switch (refused.unreadable) {
      MapTextProblem.notAMap => context.t('editor:importNotAMap'),
      MapTextProblem.incomplete => context.t('editor:importIncomplete'),
      MapTextProblem.newer => context.t('editor:importNewer'),
      MapTextProblem.tooLarge => context.t('editor:importTooLarge'),
      null => storeProblemText(context, refused.problem!),
    };
  }

  @override
  Widget build(BuildContext context) {
    final why = _why(context);
    return PopScope(
      canPop: !_busy,
      child: _TextWindow(
        title: context.t('editor:importTitle'),
        buttons: [
          OutlinedButton.icon(
              key: const ValueKey('paste'),
              style: OutlinedButton.styleFrom(minimumSize: _button),
              onPressed: _busy ? null : _paste,
              icon: const Icon(Icons.paste),
              label: Text(context.t('editor:paste'))),
          TextButton(
              key: const ValueKey('cancel'),
              style: TextButton.styleFrom(minimumSize: _button),
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: Text(context.t('common:cancel'))),
          FilledButton(
              key: const ValueKey('do-import'),
              style: FilledButton.styleFrom(minimumSize: _button),
              onPressed: _busy || _text.text.trim().isEmpty ? null : _import,
              child: Text(context.t('editor:import'))),
        ],
        children: [
          _Named(
            name: context.t('editor:mapText'),
            child: TextField(
              key: const ValueKey('import-text'),
              controller: _text,
              minLines: 2,
              maxLines: 4,
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(border: const OutlineInputBorder(), hintText: context.t('editor:importHint'), hintMaxLines: 2),
            ),
          ),
          Semantics(
            liveRegion: true,
            child: why == null
                ? const SizedBox.shrink()
                : Padding(padding: const EdgeInsets.only(top: 6), child: Text(why, key: const ValueKey('import-error'), style: const TextStyle(color: HudStyle.bad))),
          ),
        ],
      ),
    );
  }
}
