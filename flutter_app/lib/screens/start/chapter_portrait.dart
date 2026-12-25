// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The picture of the chapter [id]: its commander (the first chapter: a settlement), rendered by tool/portraits.
String chapterPortraitAsset(String id) => 'assets/chapters/$id.webp';

/// The figure of a chapter in whatever room is left over: it asks for none itself and stays away where less than
/// [minHeight] is free, so it never takes any from the text. Decoration only, without a name for screen readers.
class ChapterPortrait extends StatelessWidget {
  static const double minHeight = 120;

  final String id;
  final double maxHeight;

  const ChapterPortrait(this.id, {super.key, this.maxHeight = double.infinity});

  @override
  // (positioned children count for nothing in the size a stack asks for)
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: LayoutBuilder(builder: (context, box) {
            final free = box.maxHeight - 8;
            if (free < minHeight) return const SizedBox.shrink();
            // It stands on the text below it.
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: box.maxWidth,
                height: free.clamp(0, maxHeight),
                child: Image.asset(
                  chapterPortraitAsset(id),
                  key: ValueKey('portrait-$id'),
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            );
          }),
        ),
      ]);
}
