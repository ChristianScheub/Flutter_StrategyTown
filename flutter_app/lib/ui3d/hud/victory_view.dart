import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import 'hud_window.dart';
import '../../l10n/player_names.dart';
import 'allies.dart';

/// The ways to win a game that is not a mission.
enum VictoryPath { conquest, alliance, research }

/// Whose rows the conquest list shows.
enum RivalFilter { all, war, allies }

/// The "Victory" tab of the Empire: how this game is won, where I stand on each way and who is ahead. A mission shows its
/// goals instead. It only shows what the other tabs or the map already tell: scores and city counts of everybody, the research
/// race as the badge on the map has it, and alliances.
class VictoryView extends StatefulWidget {
  const VictoryView({
    super.key,
    required this.state,
    required this.color,
    this.onDiplomacy,
    this.onResearch,
  });

  final GameState state;

  /// The colour of a player, as the rest of the Empire shows it.
  final Color Function(String id) color;

  /// Opens the diplomacy window; null: no button.
  final VoidCallback? onDiplomacy;

  /// Opens the research tree; null: no button.
  final VoidCallback? onResearch;

  @override
  State<VictoryView> createState() => _VictoryViewState();
}

class _VictoryViewState extends State<VictoryView> {
  VictoryPath _path = VictoryPath.conquest;
  RivalFilter _filter = RivalFilter.all;
  bool _everyone = false;

  GameState get _state => widget.state;
  String get _me => _state.currentPlayerId;

  String _name(String id) {
    final name = playerNameIn(_state, id);
    return id == _me ? context.t('stats:you', args: {'name': name}) : name;
  }

  @override
  Widget build(BuildContext context) {
    final objectives = _state.scenario?.objectives;
    final mission = objectives != null && objectives.side == _me;
    final paths = [
      VictoryPath.conquest,
      VictoryPath.alliance,
      if (_state.researchVictory) VictoryPath.research,
    ];
    final path = paths.contains(_path) ? _path : VictoryPath.conquest;
    final ways = mission
        ? null
        : HudSegments<VictoryPath>(
            values: paths,
            selected: path,
            label: (p) => context.t('victoryView:${p.name}'),
            keyOf: (p) => ValueKey('victory-path-${p.name}'),
            onChanged: (p) => setState(() => _path = p),
          );
    final filter = !mission && path == VictoryPath.conquest ? _filterBar() : null;
    return LayoutBuilder(builder: (context, box) {
      // A phone held sideways: fixed rows would leave the list a slit, so they scroll with it.
      final low = box.maxHeight < 360;
      return Column(children: [
        if (ways != null && !low) Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 0), child: ways),
        Expanded(
          child: ListView(
            key: PageStorageKey('victory-${mission ? 'mission' : path.name}'),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
            children: [
              if (ways != null && low) Padding(padding: const EdgeInsets.only(bottom: 8), child: ways),
              if (filter != null && low) Padding(padding: const EdgeInsets.only(bottom: 8), child: filter),
              ...mission
                  ? _mission()
                  : switch (path) {
                      VictoryPath.conquest => _conquest(),
                      VictoryPath.alliance => _alliance(),
                      VictoryPath.research => _research(),
                    },
            ],
          ),
        ),
        if (filter != null && !low) Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 10), child: filter),
      ]);
    });
  }

  // Conquest -----------------------------------------------------------------

  Set<String> get _atWar => {
        for (final id in _state.activePlayerIds)
          if (id != _me && DiplomacyRules.atWar(_state, _me, id)) id,
      };

  Set<String> get _allies => {
        for (final id in _state.diplomacy.alliesOf(_me))
          if (!_state.isEliminated(id)) id,
      };

  Widget _filterBar() {
    final rivals = _state.activePlayerIds.where((id) => id != _me).length;
    final counts = {RivalFilter.all: rivals, RivalFilter.war: _atWar.length, RivalFilter.allies: _allies.length};
    return HudSegments<RivalFilter>(
      values: RivalFilter.values,
      selected: _filter,
      label: (f) => context.t('victoryView:filter_${f.name}', args: {'number': counts[f]!}),
      keyOf: (f) => ValueKey('victory-filter-${f.name}'),
      onChanged: (f) => setState(() => _filter = f),
    );
  }

  List<Widget> _conquest() {
    final all = _state.playerManager.playerIds.where((id) => id != _me).length;
    final left = _state.activePlayerIds.where((id) => id != _me).length;
    final ranking = StatsService.ranking(_state);
    final places = placesOf([for (final s in ranking) s.total]);
    final keep = switch (_filter) {
      RivalFilter.all => null,
      RivalFilter.war => {..._atWar, _me},
      RivalFilter.allies => {..._allies, _me},
    };
    final rows = [
      for (final (i, s) in ranking.indexed)
        if (keep == null || keep.contains(s.playerId)) (place: places[i], stats: s),
    ];
    // The first three, and the places around my own; the rest behind one row that unfolds it.
    final mine = rows.indexWhere((r) => r.stats.playerId == _me);
    bool shown(int i) => _everyone || rows.length <= 8 || i < 3 || (mine >= 0 && (i - mine).abs() <= 1);
    final list = <Widget>[];
    var hidden = 0;
    void gap() {
      if (hidden == 0) return;
      list.add(_more(hidden));
      hidden = 0;
    }

    for (var i = 0; i < rows.length; i++) {
      if (!shown(i)) {
        hidden++;
        continue;
      }
      gap();
      final r = rows[i];
      list.add(_row(r.stats.playerId,
          place: '${r.place}',
          second: _standingOf(r.stats.playerId, r.stats.cities),
          value: _amount(r.stats.total)));
    }
    gap();
    return [
      _box(
        context.t('victoryView:rivalsLeft', count: left, args: {'out': all - left}),
        context.t('victoryView:conquestRule',
            args: {'rounds': GameState.homelessLimit, 'capital': CapitalRules.claimRounds}),
      ),
      ..._capitals(),
      if (_state.roundsToTakeCity(_me) case final rounds?)
        _box(context.t('victoryView:noHome'), context.t('victoryView:noHomeRounds', count: rounds), color: HudStyle.bad),
      ...list,
    ];
  }

  /// The cities of [id], and the countdown that runs against it where I may know it.
  String _standingOf(String id, int cities) {
    final claim = CapitalRules.claimOf(_state, id);
    return [
      context.t('stats:cityCount', count: cities),
      if (claim != null && _knows(claim)) context.t('capital:standing', count: CapitalRules.roundsLeft(_state, claim)),
    ].join(' · ');
  }

  /// A countdown of mine is known to me; one between others only without fog of war, as the round report has it.
  bool _knows(CapitalClaim claim) => claim.loser == _me || claim.holder == _me || !_state.fogOfWar;

  /// The running countdowns: my lost capital first, then the capitals I hold, then those between others.
  List<Widget> _capitals() {
    final area = CityArea.of(_state);
    int rank(CapitalClaim c) => c.loser == _me ? 0 : (c.holder == _me ? 1 : 2);
    final claims = _state.capitalClaims.where(_knows).toList()..sort((a, b) => rank(a).compareTo(rank(b)));
    return [
      for (final c in claims)
        _box(
          context.t(const ['victoryView:capitalMine', 'victoryView:capitalHeld', 'victoryView:capitalOther'][rank(c)],
              args: {'holder': _name(c.holder), 'loser': _name(c.loser)}),
          context.t(const ['capital:lost', 'capital:holding', 'victoryView:capitalOtherRounds'][rank(c)],
              args: {'holder': _name(c.holder), 'loser': _name(c.loser), 'city': area.nameOf(c.cityId)},
              count: CapitalRules.roundsLeft(_state, c)),
          color: const [HudStyle.bad, HudStyle.gold, null][rank(c)],
        ),
    ];
  }

  Widget _more(int count) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: OutlinedButton(
          key: const ValueKey('victory-more'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(HudStyle.touch)),
          onPressed: () => setState(() => _everyone = true),
          child: Text(context.t('victoryView:more', args: {'number': count})),
        ),
      );

  // Alliance -----------------------------------------------------------------

  List<Widget> _alliance() {
    final limit = DiplomacyRules.allianceLimit(_state);
    final allies = _allies;
    final outside = _state.activePlayerIds.where((id) => id != _me && !allies.contains(id)).length;
    // An alliance of everybody left cannot be made (it would end the game), so one rival always stays outside.
    final rivals = _state.activePlayerIds.where((id) => id != _me).length;
    final possible = math.max(allies.length, math.max(0, math.min(limit - 1, rivals - 1)));
    return [
      _box(
          possible == 0
              ? context.t('victoryView:noAlliance')
              : context.t('victoryView:allies', args: {'number': allies.length, 'max': possible}),
          possible == 0
              ? context.t('victoryView:noAllianceWhy')
              : context.t('victoryView:allianceRule', args: {'max': limit})),
      _heading(context.t('victoryView:yourAlliance')),
      for (final s in StatsService.ofEach(_state, [_me, ...allies]))
        _row(s.playerId, second: context.t('stats:cityCount', count: s.cities), value: _amount(s.total)),
      _heading(context.t('victoryView:stillToBeOut')),
      _box(context.t('victoryView:countries', count: outside), context.t('victoryView:outside')),
      if (widget.onDiplomacy != null)
        OutlinedButton.icon(
          key: const ValueKey('victory-diplomacy'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(HudStyle.touch)),
          onPressed: widget.onDiplomacy,
          icon: const Icon(Icons.handshake_outlined),
          label: Text(context.t('victoryView:openDiplomacy')),
        ),
    ];
  }

  // Research -----------------------------------------------------------------

  /// Where [id] is with [techId]: done, running with rounds left, or nothing yet.
  ({bool done, int? left}) _tech(String id, String techId) {
    final research = _state.researchOf(id);
    if (research.completed.contains(techId)) return (done: true, left: null);
    int? left;
    for (final a in research.active.values) {
      if (a.techId == techId && (left == null || a.turnsLeft < left)) left = a.turnsLeft;
    }
    return (done: false, left: left);
  }

  List<Widget> _research() {
    const first = 'agi_1';
    final era = EraRules.eraOf(_state, _me);
    final one = _tech(_me, first);
    final two = _tech(_me, ResearchRules.victoryTech);
    Widget step(String name, ({bool done, int? left}) t) => _step(
        t.done,
        t.done
            ? context.t('victoryView:stepDone', args: {'tech': name})
            : t.left != null
                ? context.t('victoryView:stepRunning', count: t.left!, args: {'tech': name})
                : context.t('victoryView:stepOpen', args: {'tech': name}),
        running: t.left != null);
    // The same rivals as the "Research race" badge on the map: who finished AGI I or is at AGI II.
    final race = ResearchRules.raceOf(_state);
    int rank(MapEntry<String, ({int stage, ActiveResearch? running})> e) =>
        e.value.stage * 1000 +
        (e.value.running?.techId == ResearchRules.victoryTech ? 500 - e.value.running!.turnsLeft : 0);
    final ahead = [
      for (final e in race.entries)
        if (e.key == _me || e.value.stage > 0 || e.value.running?.techId == ResearchRules.victoryTech) e,
    ]..sort((a, b) => rank(b).compareTo(rank(a)));
    final lastEra = TechTree.standard.byId(first)!.era;
    return [
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t('victoryView:pathToAgi'),
            style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        _step(era >= lastEra, context.t('victoryView:eraReached', args: {'era': lastEra, 'mine': era})),
        step('AGI I', one),
        step('AGI II', two),
      ])),
      _heading(context.t('victoryView:whoIsAhead')),
      for (final e in ahead)
        _row(e.key,
            second: e.value.running != null
                ? context.t('victoryView:roundsLeft', count: e.value.running!.turnsLeft)
                : e.value.stage > 0
                    ? context.t('victoryView:finished')
                    : context.t('victoryView:notStarted'),
            value: e.value.running?.techId == ResearchRules.victoryTech || e.value.stage == 2
                ? 'AGI II'
                : e.value.stage == 1 || e.value.running != null
                    ? 'AGI I'
                    : '–'),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 2, 2, 10),
        child: Text(context.t('victoryView:raceRule'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      ),
      if (widget.onResearch != null)
        OutlinedButton.icon(
          key: const ValueKey('victory-research'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(HudStyle.touch)),
          onPressed: widget.onResearch,
          icon: const Icon(Icons.science_outlined),
          label: Text(context.t('victoryView:openResearch')),
        ),
    ];
  }

  Widget _step(bool done, String text, {bool running = false}) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Icon(done ? Icons.check_circle : (running ? Icons.science_outlined : Icons.radio_button_unchecked),
              size: 18, color: done ? HudStyle.good : (running ? HudStyle.gold : HudStyle.muted)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 13.5))),
        ]),
      );

  // Mission ------------------------------------------------------------------

  List<Widget> _mission() {
    final id = _state.scenario!.id;
    final progress = _state.scenario!.objectives!;
    final objectives = ObjectiveLibrary.of(id);
    final view = ObjectiveView(_state, progress, _state.turn);
    final stage = objectives.stages.firstWhere((s) => s.id == progress.stage);
    final hint = objectives.hints.where((h) => h.when.holds(view)).firstOrNull;
    final limit = objectives.roundLimit;
    // Whoever I am at war with: a mission does not say who its enemies are, and its allies-to-be are none.
    final others = _atWar.toList();
    return [
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t('campaign:$id.title'),
            style: const TextStyle(color: HudStyle.gold, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        if (objectives.battle == null && objectives.stages.length > 1)
          Text(
              context.t('campaign:part',
                  args: {'number': objectives.stages.indexOf(stage) + 1, 'total': objectives.stages.length}),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
        for (final g in stage.goals) _step(g.when.holds(view), context.t('campaign:$id.goal.${g.id}')),
        for (final g in objectives.stars)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              const Icon(Icons.star_border, size: 18, color: HudStyle.muted),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(context.t('campaign:$id.goal.${g.id}'),
                      style: const TextStyle(color: HudStyle.muted, fontSize: 13.5))),
            ]),
          ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(context.t('campaign:$id.${hint.done?.holds(view) ?? false ? 'hintDone' : 'hint'}.${hint.id}'),
                style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontStyle: FontStyle.italic)),
          ),
      ])),
      if (limit != null)
        _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.t('campaign:roundLimit', args: {'round': _state.turn, 'limit': limit}),
              style: const TextStyle(color: HudStyle.text, fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: (_state.turn / limit).clamp(0.0, 1.0),
              color: HudStyle.gold,
              backgroundColor: const Color(0x47000000)),
        ])),
      if (others.isNotEmpty) _heading(context.t('victoryView:againstYou')),
      for (final other in others) _row(other),
    ];
  }

  // Pieces -------------------------------------------------------------------

  /// Scores as the overview writes them: with a comma below 10,000, short above.
  static String _amount(int v) => v >= 10000
      ? shortAmount(v)
      : v >= 1000 ? '${v ~/ 1000},${(v % 1000).toString().padLeft(3, '0')}' : '$v';

  Widget _card(Widget child, {Color? border}) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(HudStyle.radius),
          border: Border.all(color: border ?? const Color(0x1FFFFFFF)),
        ),
        child: child,
      );

  Widget _box(String title, String text, {Color? color}) => _card(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(color: color ?? HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
        ]),
        border: color,
      );

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
        child: Text(text.toUpperCase(),
            style: const TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
      );

  Widget _row(String id, {String? place, String? second, String? value}) {
    final own = id == _me;
    final war = !own && DiplomacyRules.atWar(_state, _me, id);
    return Container(
      key: ValueKey('victory-row-$id'),
      constraints: const BoxConstraints(minHeight: HudStyle.touch),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: own ? const Color(0x2E5B9BE6) : const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(HudStyle.radius),
        border: Border.all(color: own ? const Color(0xB35B9BE6) : const Color(0x1FFFFFFF)),
      ),
      child: Row(children: [
        if (place != null)
          SizedBox(
              width: 30,
              child: Text(place,
                  style: const TextStyle(color: HudStyle.gold, fontSize: 15, fontWeight: FontWeight.w800))),
        Container(width: 12, height: 12, decoration: BoxDecoration(color: widget.color(id), shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(Allies.named(_state, _me, id, _name(id)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: HudStyle.text, fontSize: 14.5, fontWeight: FontWeight.w700)),
              ),
              if (war) ...[
                const SizedBox(width: 6),
                Text(context.t('stats:relWar'),
                    style: const TextStyle(color: HudStyle.bad, fontSize: 11.5, fontWeight: FontWeight.w800)),
              ],
            ]),
            if (second != null) Text(second, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        ),
        if (value != null)
          Text(value, style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}
