// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../render/scene_painter.dart' show OwnerColors;
import '../../widgets/ai_level_label.dart';
import 'era_chip.dart' show EraBadge, EraComparison;
import 'era_gift.dart';
import 'era_view.dart';
import 'hud_nav.dart';
import 'tech_tree_3d.dart';
import 'hud_style.dart';
import 'income_view.dart';
import 'victory_view.dart';
import 'weather_report.dart';
import 'diplomacy_3d.dart';
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/engine_sentences.dart';

/// The statistics over the 3D map: how the game is won first (while it runs), then the ranking with the score split into its
/// parts and a tab each for the economy, the military, the buildings,
/// research and the timeline (share of every player over the rounds). On a
/// wide screen the ranking stays on the left and the tabs sit beside it.
class Stats3D extends ConsumerStatefulWidget {
  const Stats3D({super.key, this.initialTab, this.initialResource = ResourceType.wood});

  /// The tab the window opens with; null: "Victory" while the game runs, else the overview.
  final StatsTab? initialTab;

  /// The resource the economy tab opens with.
  final ResourceType initialResource;

  static Future<void> show(BuildContext context,
      {StatsTab? tab, ResourceType resource = ResourceType.wood}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(data: theme, child: HudPageFrame(active: HudDoor.empire, child: Stats3D(initialTab: tab, initialResource: resource))),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  /// Colours of the parts of the score (apart from the player colours).
  static const Map<ScoreCategory, Color> categoryColors = {
    ScoreCategory.economy: Color(0xFFE3C27E),
    ScoreCategory.military: Color(0xFFFF8A7A),
    ScoreCategory.cities: Color(0xFF6FD0D8),
    ScoreCategory.buildings: Color(0xFFB99CF0),
    ScoreCategory.research: Color(0xFF8FD48A),
  };

  static const Map<ScoreCategory, IconData> categoryIcons = {
    ScoreCategory.economy: Icons.paid_outlined,
    ScoreCategory.military: Icons.gpp_good_outlined,
    ScoreCategory.cities: Icons.fort_outlined,
    ScoreCategory.buildings: Icons.home_work_outlined,
    ScoreCategory.research: Icons.science_outlined,
  };

  static String categoryName(ScoreCategory c) => switch (c) {
        ScoreCategory.economy => tr('statsCategory:economy'),
        ScoreCategory.military => tr('statsCategory:military'),
        ScoreCategory.cities => tr('statsCategory:cities'),
        ScoreCategory.buildings => tr('statsCategory:buildings'),
        ScoreCategory.research => tr('statsCategory:research'),
      };

  @override
  ConsumerState<Stats3D> createState() => _Stats3DState();
}

enum StatsTab { victory, overview, economy, military, buildings, research, timeline, events, eras }

enum TimelineMetric { score, production, army, cities }

const _soft = Color(0xFFC9CFD6);
const _well = Color(0x47000000);

/// Scores and amounts: with thousands separators below 10,000, short above.
String _fmt(int v) {
  if (v.abs() >= 10000) return shortAmount(v);
  final neg = v < 0;
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${neg ? '−' : ''}$b';
}

String _signed(int v) => v > 0 ? '+${_fmt(v)}' : (v < 0 ? _fmt(v) : '±0');

const _tabular = [FontFeature.tabularFigures()];

class _Stats3DState extends ConsumerState<Stats3D> {
  late StatsTab _tab = widget.initialTab ??
      (ref.read(gameStateProvider).isGameOver ? StatsTab.overview : StatsTab.victory);
  late ResourceType _resource = widget.initialResource;
  TimelineMetric _metric = TimelineMetric.score;

  late GameState _state;
  late String _me;
  late List<PlayerStats> _ranking;
  late OwnerColors _colors;

  /// What I see now (with fog of war), worked out once per state.
  bool Function(Position)? _sees;

  /// The history entry one round back (what "since round" compares with).
  RoundStats? _before;

  String _name(String id) => _state.playerManager.getPlayer(id)?.name ?? id;
  Color _color(String id) => _colors.of(id, own: id == _me);
  bool _own(String id) => id == _me;

  /// With fog of war, while the game runs, the others' armies are not known
  /// (their points and economy are); after the game everything is shown.
  bool get _armiesHidden => _state.fogOfWar && !_state.isGameOver && !Vision.agiSight(_state, _me);
  bool _armyKnown(String id) => !_armiesHidden || Vision.sideOf(_state, _me).contains(id);

  String _level(String id) {
    final level = AiLevelLabel.of(ref, _state, id);
    return level == null ? context.t('stats:humanPlayer') : AiLevelLabel.kind(level);
  }

  void _prepare() {
    _state = ref.watch(gameStateProvider);
    _me = _state.currentPlayerId;
    _ranking = StatsService.ranking(_state);
    // The same set as the map and the comparison of eras use, so the colours agree.
    _colors = OwnerColors.of({
      for (final u in _state.units)
        if (u.ownerID != _me) u.ownerID,
      for (final b in _state.buildings)
        if (b.ownerID != _me) b.ownerID,
    });
    _sees = null;
    final h = _state.history;
    _before = h.length >= 2 ? h[h.length - 2] : null;
  }

  @override
  Widget build(BuildContext context) {
    _prepare();
    // The game ended while the window was open: the Victory tab is gone.
    if (!_tabList.contains(_tab)) _tab = StatsTab.overview;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          // The rows are dense tables of numbers: large text is honoured up to
          // 1.3x so the columns still line up on a phone.
          body: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: SafeArea(
              child: LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth >= 900;
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1100 : 720),
                    child: Container(
                      margin: const EdgeInsets.all(12),
                      decoration: HudStyle.box(color: HudStyle.panelSolid, radius: 16),
                      clipBehavior: Clip.antiAlias,
                      child: Column(children: [
                        _title(context),
                        const Divider(height: 1, color: HudStyle.rim),
                        Expanded(child: wide ? _wideBody() : _narrowBody()),
                      ]),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
      child: Row(children: [
        const Icon(Icons.emoji_events_outlined, color: HudStyle.gold, size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('stats:title'), style: const TextStyle(color: HudStyle.text, fontSize: 20, fontWeight: FontWeight.w700)),
            Text(context.t('stats:subtitle', args: {'round': _state.turn}),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        ),
        IconButton(
          tooltip: context.t('common:close'),
          icon: const Icon(Icons.close, color: HudStyle.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ]),
    );
  }

  // Layouts ------------------------------------------------------------------

  Widget _narrowBody() {
    return Column(children: [
      Stack(children: [
        _tabs(_tabList),
        // A soft edge says the tabs go on to the right.
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          width: 28,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [HudStyle.panelSolid.withValues(alpha: 0), HudStyle.panelSolid]),
              ),
            ),
          ),
        ),
      ]),
      Expanded(
        child: _tab == StatsTab.victory
            ? _victory()
            : ListView(
                key: PageStorageKey('stats-${_tab.name}'),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
                children: _content(_tab),
              ),
      ),
    ]);
  }

  Widget _wideBody() {
    final tab = _tab == StatsTab.overview ? StatsTab.economy : _tab;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        width: 400,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 18),
          children: _overview(),
        ),
      ),
      const VerticalDivider(width: 1, color: HudStyle.rim),
      Expanded(
        child: Column(children: [
          _tabs(_tabList.where((t) => t != StatsTab.overview).toList(), selected: tab),
          Expanded(
            child: tab == StatsTab.victory
                ? _victory()
                : ListView(
                    key: PageStorageKey('stats-wide-${tab.name}'),
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                    children: _content(tab),
                  ),
          ),
        ]),
      ),
    ]);
  }

  Widget _victory() => VictoryView(
        state: _state,
        color: _color,
        onDiplomacy: () => Diplomacy3D.show(context),
        onResearch: () => TechTree3D.show(context),
      );

  List<Widget> _content(StatsTab tab) => switch (tab) {
        // Its own widget, with its own list (see [_victory]).
        StatsTab.victory => const [],
        StatsTab.overview => _overview(),
        StatsTab.economy => _economy(),
        StatsTab.military => _military(),
        StatsTab.buildings => _buildings(),
        StatsTab.research => _research(),
        StatsTab.timeline => _timeline(),
        StatsTab.events => [EventHistory(state: _state, me: _me)],
        StatsTab.eras => [
          EraComparison(
            key: const ValueKey('statsEras'),
            state: _state,
            embedded: true,
            onClose: () {},
            onMastery: () => TechTree3D.show(context, tab: TechTreeTab.mastery),
            onGift: () => EraGiftDialog.show(context),
          ),
        ],
      };

  /// The tabs shown: the events only in a game that has them.
  List<StatsTab> get _tabList => [
        for (final t in StatsTab.values)
          if ((t != StatsTab.events || _state.eventFrequency.isOn || _state.events.log.isNotEmpty) &&
              // A game that is over has no way left to win.
              (t != StatsTab.victory || !_state.isGameOver))
            t,
      ];

  String _tabLabel(StatsTab t) => switch (t) {
        StatsTab.victory => context.t('stats:tabVictory'),
        StatsTab.overview => context.t('stats:tabOverview'),
        StatsTab.economy => context.t('stats:tabEconomy'),
        StatsTab.military => context.t('stats:tabMilitary'),
        StatsTab.buildings => context.t('stats:tabBuildings'),
        StatsTab.research => context.t('stats:tabResearch'),
        StatsTab.timeline => context.t('stats:tabTimeline'),
        StatsTab.events => context.t('stats:tabEvents'),
        StatsTab.eras => context.t('stats:tabEras'),
      };

  Widget _tabs(List<StatsTab> tabs, {StatsTab? selected}) {
    final current = selected ?? _tab;
    return SizedBox(
      height: 56,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 8, 36, 4),
        child: Row(children: [
          for (final t in tabs)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _pill(
                key: ValueKey('stats-tab-${t.name}'),
                label: _tabLabel(t),
                selected: t == current,
                onTap: () => setState(() => _tab = t),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _pill(
      {Key? key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
      Widget? leading,
      bool compact = false}) {
    return Semantics(
      key: key,
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: HudStyle.touch),
            padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? HudStyle.gold : const Color(0xFF2A3546),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: selected ? HudStyle.gold : HudStyle.rim),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (leading != null) ...[leading, SizedBox(width: compact ? 4 : 6)],
                Text(label,
                    style: TextStyle(
                      color: selected ? const Color(0xFF241A08) : HudStyle.text,
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 13 : 14,
                    )),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // Shared pieces ------------------------------------------------------------

  Widget _heading(String text, {String? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
      child: Row(children: [
        Expanded(
          child: Text(text.toUpperCase(),
              style:
                  const TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          // Right-aligned over the values it names.
          Flexible(
            fit: FlexFit.tight,
            child: Text(trailing, textAlign: TextAlign.end, style: const TextStyle(color: _soft, fontSize: 12)),
          ),
        ],
      ]),
    );
  }

  Widget _card({required Widget child, bool own = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: own ? const Color(0x2E5B9BE6) : const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(HudStyle.radius),
        border: Border.all(color: own ? const Color(0xB35B9BE6) : const Color(0x1FFFFFFF), width: own ? 1.5 : 1),
      ),
      child: child,
    );
  }

  Widget _dot(String id, {double size = 14}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _color(id),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x73EFE8DA), width: 1.5),
        ),
      );

  /// The place, or "–" for 0 (nothing to rank: a value of zero).
  Widget _rank(int place) => SizedBox(
        width: 26,
        child: Text(place == 0 ? '–' : '$place',
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              color: place == 1 ? HudStyle.gold : HudStyle.text,
              fontWeight: FontWeight.w800,
              fontSize: 16,
              fontFeatures: _tabular,
            )),
      );

  /// Rank, colour, name and a second line (the AI level by default).
  Widget _who(int place, String id, {String? second}) {
    return Row(children: [
      _rank(place),
      _dot(id),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_own(id) ? context.t('stats:you', args: {'name': _name(id)}) : _name(id),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: HudStyle.text, fontSize: 15, fontWeight: _own(id) ? FontWeight.w800 : FontWeight.w600)),
          Text(second ?? _level(id),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _soft, fontSize: 12)),
        ]),
      ),
    ]);
  }

  /// A bar of [fraction] of the width, made of [parts] (value, colour).
  Widget _bar(double fraction, List<(int, Color)> parts, {double height = 10}) {
    final total = parts.fold(0, (a, p) => a + p.$1);
    return Container(
      height: height,
      decoration: BoxDecoration(color: _well, borderRadius: BorderRadius.circular(height / 2)),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: fraction.clamp(0.0, 1.0),
        child: total == 0
            ? const SizedBox.shrink()
            : Row(children: [
                for (final (v, c) in parts)
                  if (v > 0)
                    Expanded(
                      flex: v,
                      child: Container(
                        margin: const EdgeInsets.only(right: 1),
                        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
              ]),
      ),
    );
  }

  Widget _legend(List<(String, Color)> items) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
      child: Wrap(spacing: 12, runSpacing: 4, children: [
        for (final (label, color) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            // The empty part of a bar is nearly black: drawn as a light outline
            // so it is seen on the dark panel.
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color == _well ? HudStyle.muted.withValues(alpha: 0.4) : color,
                  border: color == _well ? Border.all(color: HudStyle.muted) : null,
                  borderRadius: BorderRadius.circular(2),
                )),
            const SizedBox(width: 5),
            Text(label, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
      ]),
    );
  }

  Widget _value(String big, String small, {double width = 88}) {
    return SizedBox(
      width: width,
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(big,
            style: const TextStyle(
                color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w800, fontFeatures: _tabular)),
        Text(small, maxLines: 1, style: const TextStyle(color: HudStyle.muted, fontSize: 12, fontFeatures: _tabular)),
      ]),
    );
  }

  List<Widget> _empty(String text) => [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
          child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted)),
        ),
      ];

  // Overview -----------------------------------------------------------------

  /// Place of every player at the start of the comparison, by its score then.
  Map<String, int> _placesBefore() {
    final before = _before;
    if (before == null) return const {};
    final ids = [
      for (final s in _ranking)
        if (before.players.containsKey(s.playerId)) s.playerId
    ];
    final places = placesOf([for (final id in ids) before.players[id]!.score]);
    return {for (var i = 0; i < ids.length; i++) ids[i]: places[i]};
  }

  List<Widget> _overview() {
    if (_ranking.isEmpty) return _empty(context.t('stats:nobody'));
    final top = _ranking.first.total;
    final placesBefore = _placesBefore();
    final places = placesOf([for (final s in _ranking) s.total]);
    final mine = _ranking.indexWhere((s) => _own(s.playerId));
    return [
      _heading(context.t('stats:rankingTotal'),
          trailing: _before == null ? null : context.t('stats:changeSinceRound', args: {'round': _before!.round})),
      _legend([
        for (final c in ScoreCategory.values) (_categoryLabel(c), Stats3D.categoryColors[c]!),
      ]),
      for (var i = 0; i < _ranking.length; i++) _leaderCard(places[i], _ranking[i], top, placesBefore),
      if (mine >= 0) _gaps(mine, places),
      ..._othersRelations(),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
        child: Text(
          context.t('stats:scoreExplainer'),
          style: const TextStyle(color: HudStyle.muted, fontSize: 12, height: 1.35),
        ),
      ),
    ];
  }

  Widget _leaderCard(int place, PlayerStats s, int top, Map<String, int> placesBefore) {
    final id = s.playerId;
    final own = _own(id);
    final was = placesBefore[id];
    final before = _before?.players[id]?.score;
    return _card(
      own: own,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: _who(place, id)),
          // How the player stands to me (war, pact, alliance) and its era.
          if (!own && _relationIcon(id) != null) _relationIcon(id)!,
          if (EraView.markOf(_state, _me, id) case final mark?)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                  label: context.t('stats:eraMark', args: {'mark': '$mark'}),
                  child: EraBadge(mark, key: ValueKey('eraMark-$id'), size: 20, filled: own)),
            ),
          _change(was == null ? null : was - place),
          const SizedBox(width: 8),
          _value(_fmt(s.total), before == null ? context.t('stats:points') : context.t('stats:sinceChange', args: {'change': _signed(s.total - before)})),
        ]),
        const SizedBox(height: 8),
        _bar(top == 0 ? 0 : s.total / top, [
          for (final c in ScoreCategory.values) (s.score[c]!, Stats3D.categoryColors[c]!),
        ]),
        _standing(id),
        if (own) ...[
          const SizedBox(height: 10),
          Row(children: [
            for (final c in ScoreCategory.values) ...[
              Expanded(child: _categoryTile(c, s)),
              if (c != ScoreCategory.values.last) const SizedBox(width: 4),
            ],
          ]),
        ],
      ]),
    );
  }

  /// How [id] stands to me, as a small symbol: crossed swords for war, a
  /// handshake for a pact, a shield for an alliance; nothing for plain peace.
  Widget? _relationIcon(String id) {
    final status = _state.diplomacy.status(_me, id);
    final (IconData icon, Color color, String label) = switch (status) {
      DiplomaticStatus.war => (Icons.sports_kabaddi, HudStyle.bad, context.t('stats:relWar')),
      DiplomaticStatus.pact => (Icons.handshake_outlined, const Color(0xFF3FA7A0), context.t('stats:relPact')),
      DiplomaticStatus.alliance => (Icons.shield, HudStyle.good, context.t('stats:relAlliance')),
      DiplomaticStatus.peace => (Icons.circle, Colors.transparent, context.t('stats:relPeace')),
    };
    if (status == DiplomaticStatus.peace) return null;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        label: label,
        child: Tooltip(
          message: label,
          child: Icon(icon, key: ValueKey('relation-$id-${status.name}'), size: 16, color: color),
        ),
      ),
    );
  }

  /// What is known of a player: cities, units, fighters, buildings; with fog
  /// of war only what is seen of the others; "Eliminated"; or the rounds left
  /// without a city and a settler.
  Widget _standing(String id) {
    final hidden = _state.fogOfWar && !Vision.agiSight(_state, _me) && !Vision.sideOf(_state, _me).contains(id);
    final seen = hidden ? (_sees ??= Vision.of(_state, _me, reveal: true).sees) : null;
    // The units of another player that the player cannot see are not counted (6.2.2 rule 7): the counts read what the player's side has found.
    final concealed = StealthRules.concealedFrom(_state, Vision.sideOf(_state, _me));
    final units = _state.units.where((u) => u.ownerID == id && !concealed.contains(u.id) && (seen == null || seen(u.position))).length;
    final buildings = _state.buildings.where((b) => b.ownerID == id);
    final cities = buildings.where((b) => b.type == BuildingType.cityCenter).length;
    final army = _state.units.where((u) => u.ownerID == id && u.isCombatUnit && !concealed.contains(u.id)).length;
    final left = hidden ? null : _state.roundsToTakeCity(id);
    final eliminated = cities == 0 && !_state.units.any((u) => u.ownerID == id) && !CapitalRules.keptIn(_state, id);
    final cityWord = context.t('stats:cityCount', count: cities);
    final buildingWord = context.t('stats:buildingCount', count: buildings.length);
    final claim = CapitalRules.claimOf(_state, id);
    final noSettler = '${left == null ? '' : context.t('stats:noCitySettler', count: left)}'
        '${claim == null ? '' : ' · ${context.t('capital:standing', count: CapitalRules.roundsLeft(_state, claim))}'}';
    final text = eliminated
        ? context.t('stats:eliminated')
        : hidden
            ? context.t('stats:standingSeen', args: {
                'cities': cityWord,
                'buildings': buildingWord,
                'units': context.t('stats:unitCount', count: units),
              })
            : '${context.t('stats:standingFull', args: {
                    'cities': cityWord,
                    'units': context.t('stats:unitCount', count: units),
                    'army': army,
                    'buildings': buildingWord,
                  })}$noSettler';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(text,
          key: ValueKey('standing-$id'),
          style: TextStyle(color: left != null || claim != null || eliminated ? HudStyle.bad : HudStyle.muted, fontSize: 12)),
    );
  }

  /// The relations among the others that are not plain peace.
  List<Widget> _othersRelations() {
    final others = [for (final id in _state.activePlayerIds) if (id != _me) id];
    final lines = [
      for (var i = 0; i < others.length; i++)
        for (var j = i + 1; j < others.length; j++)
          if (_state.diplomacy.status(others[i], others[j]) case final st when st != DiplomaticStatus.peace)
            context.t('stats:betweenPair', args: {'a': _name(others[i]), 'b': _name(others[j]), 'status': st.inSentence}),
    ];
    if (lines.isEmpty) return const [];
    return [
      _heading(context.t('stats:betweenOthers')),
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(line, key: ValueKey('others-$line'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
        ),
    ];
  }

  /// Places won (up) or lost (down) since the round before.
  Widget _change(int? up) {
    if (up == null || up == 0) {
      return const SizedBox(width: 34);
    }
    final good = up > 0;
    return Tooltip(
      message: good ? context.t('stats:up', args: {'number': up}) : context.t('stats:down', args: {'number': -up}),
      child: SizedBox(
        width: 34,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(good ? Icons.arrow_drop_up : Icons.arrow_drop_down,
              size: 18, color: good ? HudStyle.good : HudStyle.bad),
          Text('${up.abs()}',
              style: TextStyle(color: good ? HudStyle.good : HudStyle.bad, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  /// The place of [id] in [c] (players with the same points share a place),
  /// or null while it has no points there.
  int? _placeIn(ScoreCategory c, String id) {
    final mine = _ranking.firstWhere((s) => s.playerId == id).score[c]!;
    if (mine == 0) return null;
    return 1 + _ranking.where((s) => s.score[c]! > mine).length;
  }

  String _categoryLabel(ScoreCategory c) => switch (c) {
        ScoreCategory.economy => context.t('stats:categoryEconomy'),
        ScoreCategory.military => context.t('stats:categoryMilitary'),
        ScoreCategory.cities => context.t('stats:categoryCities'),
        ScoreCategory.buildings => context.t('stats:categoryBuildings'),
        ScoreCategory.research => context.t('stats:categoryResearch'),
      };

  Widget _categoryTile(ScoreCategory c, PlayerStats s) {
    final color = Stats3D.categoryColors[c]!;
    final place = _placeIn(c, s.playerId);
    return Tooltip(
      message: context.t('stats:categoryTip', args: {'category': _categoryLabel(c), 'points': _fmt(s.score[c]!)}) +
          (place == null ? '' : context.t('stats:placeSuffix', args: {'place': place})),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 5),
        decoration: BoxDecoration(color: _well, borderRadius: BorderRadius.circular(8)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Stats3D.categoryIcons[c], size: 14, color: color),
            const SizedBox(width: 4),
            Expanded(
              child: Text(place == null ? '' : '#$place',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  textAlign: TextAlign.end,
                  style:
                      const TextStyle(color: _soft, fontSize: 12, fontWeight: FontWeight.w700, fontFeatures: _tabular)),
            ),
          ]),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(_fmt(s.score[c]!),
                style: const TextStyle(
                    color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700, fontFeatures: _tabular)),
          ),
          // The whole word, smaller where the tile is narrow (not cut off).
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(_categoryLabel(c),
                key: ValueKey('categoryLabel-${c.name}'),
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(color: _soft, fontSize: 11)),
          ),
        ]),
      ),
    );
  }

  Widget _gaps(int mine, List<int> places) {
    final me = _ranking[mine];
    final above = _ranking.take(mine).where((s) => s.total > me.total).lastOrNull;
    final below = _ranking.skip(mine + 1).where((s) => s.total < me.total).firstOrNull;
    final parts = <String>[
      if (above != null) context.t('stats:behind', args: {'points': _fmt(above.total - me.total), 'name': _name(above.playerId)}),
      if (below != null) context.t('stats:ahead', args: {'points': _fmt(me.total - below.total), 'name': _name(below.playerId)}),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
      child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 2, children: [
        for (final p in parts) Text(p, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
      ]),
    );
  }

  // Economy ------------------------------------------------------------------

  static const Map<ResourceType, Color> _resourceColors = {
    ResourceType.wood: Color(0xFFC08A55),
    ResourceType.stone: Color(0xFFB9B3AA),
    ResourceType.iron: Color(0xFF8FA6BF),
    ResourceType.food: Color(0xFFE3C21C),
  };

  static const Map<ResourceType, IconData> _resourceIcons = {
    ResourceType.wood: Icons.forest_outlined,
    ResourceType.stone: Icons.landscape_outlined,
    ResourceType.iron: Icons.hardware_outlined,
    ResourceType.food: Icons.grass,
  };


  /// The buildings that bring in [r].
  static List<BuildingType> _producers(ResourceType r) => switch (r) {
        ResourceType.wood => [BuildingType.lumberCamp],
        ResourceType.stone || ResourceType.iron => [BuildingType.mine],
        ResourceType.food => [BuildingType.farm],
      };

  List<Widget> _economy() {
    if (_ranking.isEmpty) return _empty(context.t('stats:nobody'));
    final r = _resource;
    final sorted = [..._ranking]..sort((a, b) => (b.production[r] ?? 0).compareTo(a.production[r] ?? 0));
    final best = sorted.first.production[r] ?? 0;
    final all = sorted.fold(0, (a, s) => a + (s.production[r] ?? 0));
    final color = _resourceColors[r]!;
    final meIndex = sorted.indexWhere((s) => _own(s.playerId));
    return [
      Row(children: [
        for (final t in ResourceType.values) ...[
          Expanded(
            child: _pill(
              key: ValueKey('stats-resource-${t.name}'),
              label: t.nameIn(context),
              selected: t == r,
              compact: true,
              leading: Icon(_resourceIcons[t], size: 16, color: t == r ? const Color(0xFF241A08) : _resourceColors[t]),
              onTap: () => setState(() => _resource = t),
            ),
          ),
          if (t != ResourceType.values.last) const SizedBox(width: 4),
        ],
      ]),
      const SizedBox(height: 10),
      if (meIndex >= 0)
        _economyHero(sorted[meIndex], _placesOrNone([for (final s in sorted) s.production[r] ?? 0])[meIndex],
            sorted.length, all, color),
      if (meIndex >= 0) ..._incomeCards(r),
      _heading(context.t('stats:productionPerRound'), trailing: context.t('stats:stockNet')),
      for (final (i, place) in _placesOrNone([for (final s in sorted) s.production[r] ?? 0]).indexed)
        _economyRow(place, sorted[i], best, color),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 0),
        child: Text(
          r == ResourceType.food
              ? context.t('stats:foodNote')
              : context.t('stats:producersNote', args: {
                  'producers': [for (final b in _producers(r)) inSentence(context, b.nameIn(context, count: 2))]
                      .join(context.t('common:and')),
                }),
          style: const TextStyle(color: HudStyle.muted, fontSize: 12, height: 1.35),
        ),
      ),
    ];
  }

  /// The own income statement of [r] and, on a wide screen, of all four
  /// resources side by side (what comes in, what goes out, what is left).
  List<Widget> _incomeCards(ResourceType r) {
    String nameOf(String id) => _name(id);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return [
      _heading(context.t('stats:incomeStatement', args: {'resource': r.wordIn(context)}), trailing: context.t('stats:perRound')),
      _card(
        own: true,
        child: IncomeTable(
            key: ValueKey('income-table-${r.name}'),
            statement: IncomeRules.of(_state, _me, r),
            nameOf: nameOf,
            emptyHint: incomeEmptyHint(r, context)),
      ),
      if (wide) ...[
        _heading(context.t('stats:allResources'), trailing: context.t('stats:perRound')),
        _card(child: IncomeMatrix(state: _state, playerId: _me)),
      ],
    ];
  }

  /// Places of [values] ([placesOf]), 0 where the value is 0: nobody is
  /// first at producing nothing.
  static List<int> _placesOrNone(List<int> values) {
    final places = placesOf(values);
    return [for (var i = 0; i < values.length; i++) values[i] == 0 ? 0 : places[i]];
  }

  Widget _economyHero(PlayerStats s, int place, int of, int all, Color color) {
    final r = _resource;
    final made = s.production[r] ?? 0;
    final producers = _producers(r);
    final count = producers.fold(0, (a, b) => a + (s.buildingsByType[b] ?? 0));
    final share = all == 0 ? 0.0 : made / all;
    return _card(
      own: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('stats:yourProduction', args: {'resource': r.wordIn(context)}),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_fmt(made),
              style: const TextStyle(
                  color: HudStyle.text, fontSize: 30, fontWeight: FontWeight.w800, fontFeatures: _tabular)),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text(context.t('stats:perRound'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
          ),
          const Spacer(),
          if (place == 0)
            const Text('–',
                key: ValueKey('noRank'),
                style: TextStyle(color: HudStyle.muted, fontSize: 22, fontWeight: FontWeight.w800))
          else
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('#$place',
                  style: TextStyle(
                      color: place == 1 ? HudStyle.gold : HudStyle.text,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: _tabular)),
              Text(context.t('stats:ofTotal', args: {'total': of}), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
            ]),
        ]),
        const SizedBox(height: 4),
        Text(
          '${context.t('stats:producerCount', count: count, args: {'producers': [for (final b in producers) inSentence(context, b.nameIn(context, count: count))].join('/')})}'
          '${made == 0 ? context.t('stats:noProductionYet') : ''}'
          '${r == ResourceType.food ? context.t('stats:upkeepNet', args: {'upkeep': _fmt(s.upkeep), 'net': _signed(s.net(r))}) : ''}',
          style: const TextStyle(color: _soft, fontSize: 12),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Text(context.t('stats:shareOfAll'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          const SizedBox(width: 8),
          Expanded(child: _bar(share, [(1, color)], height: 8)),
          const SizedBox(width: 8),
          Text('${(share * 100).round()}%',
              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontFeatures: _tabular)),
        ]),
      ]),
    );
  }

  Widget _economyRow(int place, PlayerStats s, int best, Color color) {
    final r = _resource;
    final made = s.production[r] ?? 0;
    return _card(
      own: _own(s.playerId),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: _who(place, s.playerId,
                  second: context.t('stats:stockNetLine', args: {
                            'stock': shortAmount(s.stock[r] ?? 0),
                            'net': _signed(_own(s.playerId) ? IncomeRules.of(_state, _me, r).net : s.net(r)),
                          }))),
          _value(_fmt(made), context.t('stats:perRoundShort'), width: 70),
        ]),
        const SizedBox(height: 8),
        _bar(best == 0 ? 0 : made / best, [(1, _own(s.playerId) ? HudStyle.own : color)], height: 8),
      ]),
    );
  }

  // Military -----------------------------------------------------------------

  static const _civilianColor = Color(0xFF8FA6BF);
  static const _militaryColor = Color(0xFFFF8A7A);

  List<Widget> _military() {
    if (_ranking.isEmpty) return _empty(context.t('stats:nobody'));
    final sorted = [
      for (final s in _ranking)
        if (_armyKnown(s.playerId)) s,
    ]..sort((a, b) => b.armyStrength.compareTo(a.armyStrength));
    final most = sorted.fold(0, (m, s) => s.units > m ? s.units : m);
    final mine = sorted.where((s) => _own(s.playerId)).firstOrNull;
    // Nobody has fought or has fighters yet: say so instead of rows of zeros.
    final noArmy = sorted.every((s) => s.militaryUnits == 0 && s.armyStrength == 0 && s.kills == 0 && s.losses == 0);
    return [
      _heading(context.t('stats:armyByStrength'), trailing: noArmy ? null : context.t('stats:killsLosses')),
      if (_armiesHidden)
        Padding(
          key: const ValueKey('armiesHidden'),
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(context.t('stats:fogArmies'),
              style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
        ),
      if (noArmy)
        Container(
          key: const ValueKey('noArmy'),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HudStyle.rim),
          ),
          child: Column(children: [
            const Icon(Icons.shield_outlined, color: HudStyle.gold, size: 28),
            const SizedBox(height: 6),
            Text(context.t('stats:noArmy'), style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(context.t('stats:noArmyHint'),
                textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
          ]),
        )
      else ...[
        _legend([
          (context.t('stats:civilianUnits'), _civilianColor),
          (context.t('stats:militaryUnits'), _militaryColor),
          (context.t('stats:barAllUnits'), _well),
        ]),
        for (final (i, place) in _placesOrNone([for (final s in sorted) s.armyStrength]).indexed)
          _militaryRow(place, sorted[i], most),
      ],
      if (mine != null) ..._ownUnits(mine),
    ];
  }

  Widget _militaryRow(int place, PlayerStats s, int most) {
    return _card(
      own: _own(s.playerId),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: _who(place, s.playerId, second: context.t('stats:civMil', args: {'civilians': s.civilians, 'military': s.militaryUnits}))),
          _value(_fmt(s.armyStrength), context.t('stats:strength'), width: 76),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: _bar(
                most == 0 ? 0 : s.units / most, [(s.civilians, _civilianColor), (s.militaryUnits, _militaryColor)],
                height: 8),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Tooltip(
              message: context.t('stats:killsTip', args: {'kills': s.kills, 'losses': s.losses}),
              child: Text(context.t('stats:killsLossesLine', args: {'kills': s.kills, 'losses': s.losses}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _soft, fontSize: 12, fontFeatures: _tabular)),
            ),
          ),
        ]),
      ]),
    );
  }

  List<Widget> _ownUnits(PlayerStats s) {
    final types = s.unitsByType.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    if (types.isEmpty) return const [];
    return [
      _heading(context.t('stats:yourUnitsByType')),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in types) _countChip(e.key.nameIn(context), e.value),
      ]),
    ];
  }

  Widget _countChip(String label, int count) => Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x1FFFFFFF)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(color: HudStyle.text, fontSize: 13)),
          const SizedBox(width: 6),
          Text('$count',
              style: const TextStyle(
                  color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w800, fontFeatures: _tabular)),
        ]),
      );

  // Buildings ----------------------------------------------------------------

  static const Map<BuildingGroup, Color> _groupColors = {
    BuildingGroup.production: Color(0xFFE3C27E),
    BuildingGroup.military: Color(0xFFFF8A7A),
    BuildingGroup.civic: Color(0xFFB99CF0),
  };

  String _groupLabel(BuildingGroup g) => switch (g) {
        BuildingGroup.production => context.t('stats:groupProduction'),
        BuildingGroup.military => context.t('stats:groupMilitary'),
        BuildingGroup.civic => context.t('stats:groupCivic'),
      };

  List<Widget> _buildings() {
    if (_ranking.isEmpty) return _empty(context.t('stats:nobody'));
    final sorted = [..._ranking]..sort((a, b) {
        final d = b.cities.compareTo(a.cities);
        return d != 0 ? d : b.buildings.compareTo(a.buildings);
      });
    final most = sorted.fold(0, (m, s) => s.buildings > m ? s.buildings : m);
    final mine = sorted.where((s) => _own(s.playerId)).firstOrNull;
    return [
      _heading(context.t('stats:citiesAndBuildings'), trailing: context.t('stats:cities')),
      _legend([for (final g in BuildingGroup.values) (_groupLabel(g), _groupColors[g]!)]),
      for (final (i, place) in placesOf([for (final s in sorted) s.cities * 1000 + s.buildings]).indexed)
        _buildingRow(place, sorted[i], most),
      if (mine != null) ..._ownBuildings(mine),
    ];
  }

  Widget _buildingRow(int place, PlayerStats s, int most) {
    return _card(
      own: _own(s.playerId),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: _who(place, s.playerId,
                second: s.buildings == 0
                    ? context.t('stats:noBuildingsYet')
                    : context.t('stats:buildingsAvg', args: {'count': s.buildings, 'level': s.averageLevel.toStringAsFixed(1)})),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < s.cities.clamp(0, 4); i++)
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Icon(Icons.fort, size: 16, color: _own(s.playerId) ? HudStyle.own : const Color(0xFF6FD0D8)),
              ),
            const SizedBox(width: 4),
            Text('${s.cities}',
                style: const TextStyle(
                    color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w800, fontFeatures: _tabular)),
          ]),
        ]),
        const SizedBox(height: 8),
        _bar(
            most == 0 ? 0 : s.buildings / most,
            [
              for (final g in BuildingGroup.values) (s.buildingsIn(g), _groupColors[g]!),
            ],
            height: 8),
      ]),
    );
  }

  List<Widget> _ownBuildings(PlayerStats s) {
    if (s.buildingsByType.isEmpty) return const [];
    return [
      _heading(context.t('stats:yourBuildingsByType', args: {'count': s.buildings})),
      for (final g in BuildingGroup.values)
        if (s.buildingsIn(g) > 0) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
            child: Text(_groupLabel(g),
                style: TextStyle(color: _groupColors[g], fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e
                  in (s.buildingsByType.entries.where((e) => buildingGroupOf(e.key) == g).toList()
                    ..sort((a, b) => b.value.compareTo(a.value))))
                _countChip(e.key.nameIn(context), e.value),
            ]),
          ),
        ],
    ];
  }

  // Research -----------------------------------------------------------------

  static const _eraNames = ['I', 'II', 'III', 'IV', 'V', 'VI'];

  List<Widget> _research() {
    if (_ranking.isEmpty) return _empty(context.t('stats:nobody'));
    final sorted = [..._ranking]..sort((a, b) {
        final d = b.era.compareTo(a.era);
        return d != 0 ? d : b.technologies.compareTo(a.technologies);
      });
    final all = TechTree.standard.technologies.length;
    return [
      _heading(context.t('stats:researchHeading'), trailing: context.t('stats:eraTechs')),
      for (final (i, place) in placesOf([for (final s in sorted) s.era * 1000 + s.technologies]).indexed)
        _card(
          own: _own(sorted[i].playerId),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: _who(place, sorted[i].playerId, second: context.t('stats:ofTechs', args: {'done': sorted[i].technologies, 'total': all})),
              ),
              Tooltip(
                message: context.t('stats:eraMark', args: {'mark': '${sorted[i].era}'}),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: HudStyle.rim),
                  ),
                  child: Text(_eraNames[(sorted[i].era - 1).clamp(0, _eraNames.length - 1)],
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: HudStyle.gold, fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            _bar(all == 0 ? 0 : sorted[i].technologies / all,
                [(1, _own(sorted[i].playerId) ? HudStyle.own : Stats3D.categoryColors[ScoreCategory.research]!)],
                height: 8),
          ]),
        ),
    ];
  }

  // Timeline -----------------------------------------------------------------

  String _metricLabel(TimelineMetric m) => switch (m) {
        TimelineMetric.score => context.t('stats:metricScore'),
        TimelineMetric.production => context.t('stats:metricProduction'),
        TimelineMetric.army => context.t('stats:metricArmy'),
        TimelineMetric.cities => context.t('stats:metricCities'),
      };

  static int _metricOf(PlayerRoundStats p, TimelineMetric m) => switch (m) {
        TimelineMetric.score => p.score,
        TimelineMetric.production => p.production,
        TimelineMetric.army => p.army,
        TimelineMetric.cities => p.cities,
      };

  List<Widget> _timeline() {
    // With fog of war the others' armies are not known: no army timeline.
    final shown = _metric == TimelineMetric.army && _armiesHidden ? TimelineMetric.score : _metric;
    // The recorded rounds plus where everyone stands right now, so the chart
    // has a line as soon as one round has been recorded.
    final recorded = _state.history;
    final now = TurnService.withRoundStats(_state.copyWith(history: const []), _state.turn).history.single;
    final history = [...recorded, now];
    final switcher = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final m in TimelineMetric.values)
          if (m != TimelineMetric.army || !_armiesHidden)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _pill(
              key: ValueKey('stats-metric-${m.name}'),
              label: _metricLabel(m),
              selected: m == shown,
              onTap: () => setState(() => _metric = m),
            ),
          ),
      ]),
    );
    if (recorded.isEmpty) {
      return [
        switcher,
        ..._empty(_state.turn > 2
            ? context.t('stats:timelineOlder')
            : context.t('stats:timelineFills')),
      ];
    }
    // Everyone who played, best now first (players who are out at the end).
    final ids = [
      for (final s in _ranking) s.playerId,
      for (final r in history)
        for (final id in r.players.keys)
          if (!_ranking.any((s) => s.playerId == id)) id,
    ].toSet().toList();
    final last = history.last;
    final back = history[(history.length - 1 - 20).clamp(0, history.length - 1)];
    double share(RoundStats r, String id) {
      final total = r.players.values.fold(0, (a, p) => a + _metricOf(p, shown));
      final p = r.players[id];
      return total == 0 || p == null ? 0 : _metricOf(p, shown) / total;
    }

    // The list below reads top to bottom by the share it shows.
    int permille(String id) => (share(last, id) * 1000).round();
    final listed = [...ids]..sort((a, b) {
        final d = permille(b).compareTo(permille(a));
        return d != 0 ? d : ids.indexOf(a).compareTo(ids.indexOf(b));
      });

    return [
      switcher,
      _heading(context.t('stats:shareOf', args: {'metric': _metricLabel(shown).toLowerCase()}),
          trailing: context.t('stats:roundsRange', args: {'from': history.first.round, 'to': last.round})),
      SizedBox(
        height: 220,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // The share at each line, beside the chart (not on its colours).
          SizedBox(
            width: 34,
            child: LayoutBuilder(builder: (context, c) {
              final h = c.maxHeight - 12;
              return Stack(children: [
                for (var q = 1; q < 4; q++)
                  Positioned(
                    top: 8 + h * q / 4 - 7,
                    right: 4,
                    child: Text('${(4 - q) * 25}%',
                        key: ValueKey('shareMark-${(4 - q) * 25}'),
                        style: const TextStyle(color: _soft, fontSize: 11, fontFeatures: _tabular)),
                  ),
              ]);
            }),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              decoration: BoxDecoration(color: _well, borderRadius: BorderRadius.circular(HudStyle.radius)),
              child: Stack(fit: StackFit.expand, children: [
                Semantics(
                  label: context.t('stats:shareSemantic', args: {'metric': _metricLabel(shown).toLowerCase()}),
                  child: CustomPaint(
                    painter: _SharePainter(
                      history: history,
                      ids: ids,
                      colors: {for (final id in ids) id: _color(id)},
                      metric: shown,
                      own: _me,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                // Two rounds draw one flat block: say that the lines come.
                if (history.length < 3)
                  Center(
                    child: Container(
                      key: const ValueKey('timelineSoon'),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(color: HudStyle.panelSolid, borderRadius: BorderRadius.circular(16)),
                      child: Text(context.t('stats:moreSoon'),
                          style: TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(38, 4, 4, 6),
        child: Row(children: [
          Expanded(child: Text(context.t('common:round', args: {'number': history.first.round}), style: const TextStyle(color: _soft, fontSize: 11))),
          Expanded(
            child: Text(context.t('stats:nowRound', args: {'round': last.round}),
                textAlign: TextAlign.end, style: const TextStyle(color: _soft, fontSize: 11)),
          ),
        ]),
      ),
      _heading(context.t('stats:shareNow'), trailing: context.t('stats:changeSinceRound', args: {'round': back.round})),
      for (final (i, place) in placesOf([for (final id in listed) permille(id)]).indexed)
        _card(
          own: _own(listed[i]),
          child: Row(children: [
            Expanded(
                child: _who(place, listed[i],
                    second: _ranking.any((s) => s.playerId == listed[i]) ? null : context.t('stats:outOfGame'))),
            Text('${(share(last, listed[i]) * 100).toStringAsFixed(1)}%',
                style: const TextStyle(
                    color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: _tabular)),
            const SizedBox(width: 10),
            SizedBox(width: 64, child: _shareChange((share(last, listed[i]) - share(back, listed[i])) * 100)),
          ]),
        ),
    ];
  }

  Widget _shareChange(double points) {
    final rounded = (points * 10).round() / 10;
    if (rounded == 0) {
      return const Text('±0.0',
          textAlign: TextAlign.right, style: TextStyle(color: HudStyle.muted, fontFeatures: _tabular));
    }
    final good = rounded > 0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(good ? Icons.arrow_drop_up : Icons.arrow_drop_down, size: 18, color: good ? HudStyle.good : HudStyle.bad),
        Text(rounded.abs().toStringAsFixed(1),
            style: TextStyle(color: good ? HudStyle.good : HudStyle.bad, fontSize: 13, fontFeatures: _tabular)),
      ]),
    );
  }
}

/// Stacked shares of every player over the rounds (each round adds up to
/// the full height); the own player is outlined.
class _SharePainter extends CustomPainter {
  _SharePainter({
    required this.history,
    required this.ids,
    required this.colors,
    required this.metric,
    required this.own,
  });

  final List<RoundStats> history;
  final List<String> ids;
  final Map<String, Color> colors;
  final TimelineMetric metric;
  final String own;

  int value(PlayerRoundStats p) => _Stats3DState._metricOf(p, metric);

  @override
  void paint(Canvas canvas, Size size) {
    final n = history.length;
    if (n < 2 || size.width <= 0) return;
    // Bottom edge of each player's band per round, from the top player down.
    final tops = List.generate(ids.length + 1, (_) => List<double>.filled(n, 0));
    for (var r = 0; r < n; r++) {
      final players = history[r].players;
      final total = players.values.fold(0, (a, p) => a + value(p));
      var acc = 0.0;
      for (var i = 0; i < ids.length; i++) {
        tops[i][r] = acc;
        final p = players[ids[i]];
        if (total > 0 && p != null) acc += value(p) / total;
      }
      tops[ids.length][r] = total > 0 ? acc : 1;
    }
    double x(int r) => size.width * r / (n - 1);
    for (var i = 0; i < ids.length; i++) {
      final path = Path()..moveTo(x(0), tops[i][0] * size.height);
      for (var r = 1; r < n; r++) {
        path.lineTo(x(r), tops[i][r] * size.height);
      }
      for (var r = n - 1; r >= 0; r--) {
        path.lineTo(x(r), tops[i + 1][r] * size.height);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = colors[ids[i]]!.withValues(alpha: ids[i] == own ? 0.95 : 0.78));
      if (ids[i] == own) {
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = const Color(0xFFEFE8DA));
      }
    }
    // Faint lines every quarter.
    final grid = Paint()
      ..color = const Color(0x33EFE8DA)
      ..strokeWidth = 1;
    for (var q = 1; q < 4; q++) {
      final y = size.height * q / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(_SharePainter old) =>
      !identical(old.history, history) || old.metric != metric || old.own != own || old.ids.length != ids.length;
}
