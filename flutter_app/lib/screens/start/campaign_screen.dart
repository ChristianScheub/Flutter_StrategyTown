// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import '../../services/settings_service.dart';
import '../../services/store/full_version.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/scroll_hint.dart';
import 'campaign_common.dart';
import 'chapter_portrait.dart';
import 'mission_road_screen.dart';
import '../store/full_version_window.dart';

export 'mission_briefing_screen.dart' show showMissionBriefing;

/// How much room is left at each side of a card; the neighbour shows in it.
const double _side = 40;

/// The chapters of the campaign, as pages to swipe: [list of all chapters] [a card for each chapter]. It opens on the
/// card of the chapter opened last. Pops with the mission the player started.
class CampaignScreen extends StatefulWidget {
  const CampaignScreen({super.key, this.showChapter});

  /// The chapter whose card it opens on instead of the last played one (the end of a chapter leads to the next).
  final String? showChapter;

  @override
  State<CampaignScreen> createState() => _CampaignScreenState();
}

class _CampaignScreenState extends State<CampaignScreen> {
  Map<String, int>? _stars;
  String? _last;

  /// 0 is the list, then the chapters in order.
  int _page = 1;

  /// The page the pager last came to rest on.
  int _settled = 1;

  /// Whether the card shown was reached from the list: then Back returns to it.
  bool _cameFromList = false;
  PageController? _controller;

  @override
  void initState() {
    super.initState();
    _load();
    FullVersion.instance.addListener(_bought);
  }

  void _bought() => setState(() {});

  Future<void> _load() async {
    final stars = await SettingsService.loadCampaignStars();
    final last = await SettingsService.loadCampaignChapter();
    if (!mounted) return;
    final i = Campaign.chapters.indexWhere((c) => c.id == (widget.showChapter ?? last));
    setState(() {
      _stars = stars;
      _last = Campaign.chapters.any((c) => c.id == last) ? last : null;
      _page = _settled = i < 0 ? 1 : i + 1;
    });
  }

  @override
  void dispose() {
    FullVersion.instance.removeListener(_bought);
    _controller?.dispose();
    super.dispose();
  }

  PageController _controllerFor(double fraction) {
    final old = _controller;
    if (old != null && old.viewportFraction == fraction) return old;
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    return _controller = PageController(initialPage: _page, viewportFraction: fraction);
  }

  void _goTo(int page) {
    if (page < 0 || page > Campaign.chapters.length) return;
    final controller = _controller!;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(page);
    } else {
      controller.animateToPage(page, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    }
  }

  void _shown(int page) => setState(() => _page = page);

  /// Where the pages came to rest (a swipe taken back half way has not been anywhere).
  bool _rested(ScrollEndNotification n) {
    final at = _controller!.page!;
    final page = at.round();
    if (n.depth == 0 && (at - page).abs() < .01 && page != _settled) {
      setState(() {
        if (page == 0) {
          _cameFromList = false;
        } else if (_settled == 0) {
          _cameFromList = true;
        }
        _settled = page;
      });
    }
    return false;
  }

  /// The row of a locked chapter in the list offers the full version; bought, it leads to the chapter's card.
  Future<void> _showPage(int page) async {
    if (!await FullVersionWindow.require(context, (a) => a.chapter(Campaign.chapters[page - 1].id)) || !mounted) return;
    _goTo(page);
  }

  Future<void> _openChapter(Chapter chapter) async {
    if (!await FullVersionWindow.require(context, (a) => a.chapter(chapter.id)) || !mounted) return;
    await SettingsService.saveCampaignChapter(chapter.id);
    if (!mounted) return;
    setState(() => _last = chapter.id);
    final mission = await Navigator.of(context)
        .push<Scenario>(campaignRoute(context, (_) => MissionRoadScreen(chapter: chapter, stars: _stars!)));
    if (mission != null && mounted) Navigator.pop(context, mission);
  }

  /// With reduced motion a swipe turns the page at once: nothing follows the finger and nothing glides.
  Widget _pager(BuildContext context, PageController controller, Widget pages) {
    if (!MediaQuery.disableAnimationsOf(context)) return pages;
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v != 0) _goTo(_page + (v < 0 ? 1 : -1));
      },
      child: pages,
    );
  }

  Widget _arrow(String key, IconData icon, String label, VoidCallback? onPressed) => IconButton.outlined(
        key: ValueKey(key),
        constraints: const BoxConstraints(minWidth: campaignTarget, minHeight: campaignTarget),
        onPressed: onPressed,
        icon: Icon(icon, semanticLabel: label, color: onPressed == null ? HudStyle.muted : HudStyle.gold),
      );

  Widget _bar(BuildContext context) {
    final count = Campaign.chapters.length;
    final args = {'number': _page, 'total': count};
    final forward = _arrow('next', Icons.chevron_right, context.t('campaignScreens:nextChapter'), _page < count ? () => _goTo(_page + 1) : null);
    final size = MediaQuery.sizeOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(children: [
        if (_page == 0)
          const Spacer()
        else ...[
          _arrow('previous', Icons.chevron_left, context.t('campaignScreens:previousChapter'), () => _goTo(_page - 1)),
          Expanded(
            child: Center(
              child: OutlinedButton.icon(
                key: const ValueKey('chapter-counter'),
                style: campaignButton,
                onPressed: () => _goTo(0),
                icon: const Icon(Icons.list),
                label: Text(
                  context.t(size.width > size.height ? 'campaignScreens:allChaptersCounter' : 'campaignScreens:counter', args: args),
                  textAlign: TextAlign.center,
                  semanticsLabel: context.t('campaignScreens:allChaptersCounter', args: args),
                ),
              ),
            ),
          ),
        ],
        forward,
      ]),
    );
  }

  Widget _pages(BuildContext context, Map<String, int> stars) => Column(children: [
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: LayoutBuilder(builder: (context, box) {
                final controller = _controllerFor((box.maxWidth - 2 * _side) / box.maxWidth);
                return _pager(
                  context,
                  controller,
                  NotificationListener<ScrollEndNotification>(
                    onNotification: _rested,
                    child: PageView.builder(
                      key: ValueKey(controller.viewportFraction),
                      controller: controller,
                      physics: MediaQuery.disableAnimationsOf(context) ? const NeverScrollableScrollPhysics() : null,
                      onPageChanged: _shown,
                      itemCount: Campaign.chapters.length + 1,
                      itemBuilder: (context, i) {
                        final Widget child;
                        if (i != _page) {
                          child = _Peek(
                            text: i == 0
                                ? context.t('campaignScreens:allChapters')
                                : '$i · ${context.t('campaign:chapters.${Campaign.chapters[i - 1].id}.title')}',
                            icon: i == 0 ? Icons.list : null,
                            left: i < _page,
                          );
                        } else if (i == 0) {
                          child = _ChapterList(stars: stars, last: _last, onTap: _showPage);
                        } else {
                          final chapter = Campaign.chapters[i - 1];
                          child = _ChapterCard(chapter: chapter, stars: stars, last: chapter.id == _last, onOpen: () => _openChapter(chapter));
                        }
                        return Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: child);
                      },
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        _bar(context),
      ]);

  @override
  Widget build(BuildContext context) {
    final stars = _stars;
    return PopScope(
      // While the glide from the list to a card still runs, the pager rests on the list: Back returns there.
      canPop: !(_page > 0 && (_cameFromList || _settled == 0)),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(0);
      },
      child: CampaignScaffold(
        title: context.t(_page == 0 ? 'campaignScreens:allChapters' : 'start:campaign'),
        body: stars == null ? const SizedBox.shrink() : _pages(context, stars),
      ),
    );
  }
}

/// The edge of a neighbouring page: its number and name, read from below.
class _Peek extends StatelessWidget {
  final String text;
  final IconData? icon;

  /// The page lies left of the one shown: its right edge is what peeks in.
  final bool left;

  const _Peek({required this.text, required this.left, this.icon});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          decoration: HudStyle.box(),
          alignment: left ? Alignment.centerRight : Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SizedBox(
            // What shows of the page.
            width: _side - 6,
            child: RotatedBox(
              quarterTurns: 1,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, size: 16, color: HudStyle.gold), const SizedBox(width: 6)],
                    Text(text,
                        maxLines: 1,
                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                        style: const TextStyle(color: HudStyle.gold, fontSize: 14)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The mark of a chapter that only the full version plays.
class _NeedsFullVersion extends StatelessWidget {
  const _NeedsFullVersion();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          // The word beside it names it; the sign stays silent.
          const ExcludeSemantics(child: FullVersionLock(size: 16)),
          const SizedBox(width: 6),
          Flexible(child: Text(context.t('fullVersion:title'), style: const TextStyle(color: HudStyle.gold, fontSize: 13))),
        ]),
      );
}

/// Page 1: every chapter in a row of its own.
class _ChapterList extends StatefulWidget {
  final Map<String, int> stars;
  final String? last;
  final void Function(int page) onTap;

  const _ChapterList({required this.stars, required this.last, required this.onTap});

  @override
  State<_ChapterList> createState() => _ChapterListState();
}

class _ChapterListState extends State<_ChapterList> {
  final _current = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _current.currentContext;
      // Only the list scrolls, not the pages around it.
      if (row != null) Scrollable.of(row).position.ensureVisible(row.findRenderObject()!, alignment: 0.5);
    });
  }

  Widget _row(BuildContext context, int number, Chapter chapter) {
    final state = ChapterState.of(chapter, widget.stars);
    final last = chapter.id == widget.last;
    final row = Material(
      key: ValueKey('list-${chapter.id}'),
      color: HudStyle.panel,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudStyle.radius),
          side: BorderSide(color: last ? HudStyle.gold : HudStyle.rim, width: last ? 2 : 1)),
      child: InkWell(
        borderRadius: BorderRadius.circular(HudStyle.radius),
        onTap: () => widget.onTap(number),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: campaignTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$number. ${context.t('campaign:chapters.${chapter.id}.title')}',
                  style: const TextStyle(color: HudStyle.gold, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              // A locked chapter says only that; "open" beside the lock would read as playable.
              if (FullVersion.access.chapter(chapter.id))
                Text.rich(signAndWord(state.icon, context.t(state.textKey)), style: const TextStyle(color: HudStyle.text, fontSize: 13))
              else
                const _NeedsFullVersion(),
              Text(context.t('campaign:starsOf', args: {'won': starsWon(chapter, widget.stars), 'all': chapter.missions.length * 3}),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
              if (last) Text(context.t('campaignScreens:lastPlayed'), style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );
    return last ? KeyedSubtree(key: _current, child: row) : row;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final two = box.maxWidth >= 500;
        final width = two ? (box.maxWidth - 8) / 2 : box.maxWidth;
        return ScrollHint(
          strip: true,
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, chapter) in Campaign.chapters.indexed) SizedBox(width: width, child: _row(context, i + 1, chapter)),
          ]),
        );
      });
}

class _ChapterCard extends StatelessWidget {
  final Chapter chapter;
  final Map<String, int> stars;
  final bool last;
  final VoidCallback onOpen;

  const _ChapterCard({required this.chapter, required this.stars, required this.last, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final state = ChapterState.of(chapter, stars);
    final won = starsWon(chapter, stars), all = chapter.missions.length * 3;
    final button = FilledButton(
      key: ValueKey('open-${chapter.id}'),
      style: campaignButton,
      onPressed: onOpen,
      child: Text(context.t('campaignScreens:openChapter'), textAlign: TextAlign.center),
    );
    final head = <Widget>[
      Text(context.t('campaign:chapters.${chapter.id}.title'),
          style: const TextStyle(color: HudStyle.gold, fontSize: 22, fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      if (FullVersion.access.chapter(chapter.id))
        Text.rich(signAndWord(state.icon, context.t(state.textKey)), style: const TextStyle(color: HudStyle.text, fontSize: 14))
      else
        const _NeedsFullVersion(),
    ];
    final tail = <Widget>[
      if (last)
        Text(context.t('campaignScreens:lastPlayed'),
            style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Text(context.t('campaign:chapters.${chapter.id}.card'), style: const TextStyle(color: HudStyle.muted, fontSize: 15)),
      const SizedBox(height: 14),
      Text(context.t('campaign:starsOf', args: {'won': won, 'all': all}), style: const TextStyle(color: HudStyle.text, fontSize: 13)),
      const SizedBox(height: 6),
      LinearProgressIndicator(value: all == 0 ? 0 : won / all, minHeight: 6, color: HudStyle.gold, backgroundColor: HudStyle.rim),
    ];
    Widget text(List<Widget> children, {bool fill = false}) => ScrollHint(
          strip: true,
          fill: fill,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: fill
              ? IntrinsicHeight(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        );
    return Container(
      key: ValueKey('chapter-${chapter.id}'),
      decoration: HudStyle.box(),
      child: LayoutBuilder(builder: (context, box) {
        // Low and wide (a phone held sideways): the figure and the button move beside the text, so that the text keeps
        // the height.
        if (box.maxHeight < 420 && box.maxWidth >= 480) {
          final action = Padding(
            padding: const EdgeInsets.all(8),
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .4), child: button),
          );
          return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: Align(alignment: Alignment.topLeft, child: text([...head, const SizedBox(height: 4), ...tail]))),
            // As wide as the button and no wider: the figure takes nothing from the text.
            IntrinsicWidth(child: Column(children: [Expanded(child: ChapterPortrait(chapter.id)), action])),
          ]);
        }
        return Column(children: [
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: text([
                ...head,
                Expanded(child: ChapterPortrait(chapter.id, maxHeight: box.maxHeight * .6)),
                ...tail,
              ], fill: true),
            ),
          ),
          Padding(padding: const EdgeInsets.all(8), child: Center(child: button)),
        ]);
      }),
    );
  }
}
