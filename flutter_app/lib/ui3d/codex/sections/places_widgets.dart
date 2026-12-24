// Pieces the building, research and scenario pages share.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../hud/hud_style.dart';
import '../codex_widgets.dart';

/// The head of a page and its blocks: one column on a phone; with room, [main]
/// beside [side].
class PlacesPage extends StatelessWidget {
  final bool wide;
  final Widget head;
  final List<Widget> main, side;

  /// The order of the blocks in one column (null: [main], then [side]).
  final List<Widget>? narrow;

  const PlacesPage(
      {super.key, required this.wide, required this.head, this.main = const [], this.side = const [], this.narrow});

  @override
  Widget build(BuildContext context) {
    if (!wide || main.isEmpty || side.isEmpty) {
      return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, ...?narrow, if (narrow == null) ...[...main, ...side]]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: main)),
        const SizedBox(width: 18),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: side)),
      ]),
    ]);
  }
}

/// A sentence or two of a block.
class PlacesText extends StatelessWidget {
  final String text;
  final bool muted;

  const PlacesText(this.text, {super.key, this.muted = false});

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(color: muted ? HudStyle.muted : HudStyle.text, fontSize: muted ? 12.5 : 13.5, height: 1.35));
}

/// A line with a small icon in front.
class PlacesFact extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String text;

  const PlacesFact(this.icon, this.text, {super.key, this.tone = HudStyle.gold});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 17, color: tone),
          const SizedBox(width: 8),
          Expanded(child: PlacesText(text)),
        ]),
      );
}

/// Round pictures with a name under each, a few in a row; the rest behind one
/// more tile. One that the player does not have is dimmed.
class PlacesTiles extends StatefulWidget {
  final List<({Widget art, String name, String? note, bool dim, Key key, VoidCallback onTap})> tiles;

  /// How many are shown before "show all" (the tile for it counted).
  final int shown;
  final String Function(int hidden) more;
  final String showAll;

  const PlacesTiles(
      {super.key, required this.tiles, required this.shown, required this.more, required this.showAll});

  @override
  State<PlacesTiles> createState() => _PlacesTilesState();
}

class _PlacesTilesState extends State<PlacesTiles> {
  bool _all = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final columns = (box.maxWidth / 84).floor().clamp(3, 6);
        final width = (box.maxWidth - (columns - 1) * 6) / columns;
        final cut = !_all && widget.tiles.length > widget.shown;
        final shown = cut ? widget.tiles.take(widget.shown - 1).toList() : widget.tiles;

        Widget tile(Key key, Widget disc, String name, String? note, {required VoidCallback onTap, bool dim = false}) =>
            SizedBox(
              width: width,
              child: InkWell(
                key: key,
                borderRadius: BorderRadius.circular(10),
                onTap: onTap,
                child: Opacity(
                  opacity: dim ? 0.45 : 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(children: [
                      CodexDisc(size: 48, child: disc),
                      const SizedBox(height: 4),
                      Text(name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: HudStyle.text, fontSize: 11, height: 1.15)),
                      if (note != null)
                        Text(note,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: HudStyle.gold, fontSize: 10.5, height: 1.2)),
                    ]),
                  ),
                ),
              ),
            );

        return Wrap(spacing: 6, runSpacing: 8, children: [
          for (final t in shown) tile(t.key, t.art, t.name, t.note, onTap: t.onTap, dim: t.dim),
          if (cut)
            tile(
              const ValueKey('codex-show-all'),
              Text(widget.more(widget.tiles.length - shown.length),
                  style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800)),
              widget.showAll,
              null,
              onTap: () => setState(() => _all = true),
            ),
        ]);
      });
}
