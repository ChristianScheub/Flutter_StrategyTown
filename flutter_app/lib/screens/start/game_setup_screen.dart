import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../services/settings_service.dart';
import '../../services/setup_choice.dart';
import 'game_options_panel.dart';
import 'playstyles.dart';
import 'rival_sheet.dart';
import 'start_backdrop.dart';

/// The one set-up screen, for the free game and for every scenario: your world on the left, who plays in the middle
/// (the rivals, each with a level and a playstyle, or the factions of a scenario to choose from), and what you are about
/// to play on the right. On a phone the three stack. Pops with the chosen [SetupChoice] when the player presses Start.
///
/// The scenario decides what is offered: a start at sites has no rivals, no start distance and no generated world, and what
/// its policy fixes is shown but cannot be changed (see `Scenario.hiddenOptions`, `SetupPolicy`).
class GameSetupScreen extends StatefulWidget {
  /// What is played: [Scenario.free] for the free game.
  final Scenario scenario;
  final GameSetup initial;

  /// The faction played in the last game of the scenario (null: the scenario's default).
  final String? initialFaction;

  /// The round of the game that is running (opened from the game's menu):
  /// the screen says it ends. Null from the start screen.
  final int? runningRound;

  /// False when nothing was remembered yet: there is no "Last setup" to take, and the free game starts on "First game".
  final bool hasLast;

  /// False when the player has no game yet and must answer: no Back, and the system's back does nothing.
  final bool cancellable;

  const GameSetupScreen(
      {super.key, this.scenario = Scenario.free, required this.initial, this.initialFaction, this.runningRound, this.cancellable = true, this.hasLast = true});

  /// The set-up of the last visit made fit for [scenario]: what it fixes has the preset's value, and a scenario with
  /// sites has one level that can be played (Easy when the one chosen earlier cannot).
  static GameSetup normalize(Scenario scenario, GameSetup s) {
    final policy = scenario.enforce(s);
    final enforced = scenario == Scenario.free ? policy : policy.copyWith(researchVictory: true);
    if (scenario.start is! SiteStart) return enforced;
    final level = enforced.levels.firstOrNull;
    final playable = LevelInfo.available.any((l) => l.level.name == level);
    return enforced.copyWith(levels: [playable ? level! : 'easy']);
  }

  /// [faction] if it is one of [factions], else the scenario's default faction.
  static String? normalizeFaction(Scenario scenario, List<Faction> factions, String? faction) =>
      factions.any((f) => f.id == faction) ? faction : scenario.defaultFaction;

  /// Asks how [scenario] should be played on this screen: what was chosen last time is the start, and what is chosen is
  /// remembered. Null when the player went back (or the context is gone).
  static Future<SetupChoice?> ask(BuildContext context, Scenario scenario, {int? runningRound, bool cancellable = true}) async {
    final remembered = await SettingsService.savedSetup(scenario);
    final saved = remembered ?? await SettingsService.loadSetup(scenario);
    if (!context.mounted) return null;
    final choice = await Navigator.of(context).push<SetupChoice>(MaterialPageRoute(
        builder: (_) => GameSetupScreen(
            scenario: scenario,
            initial: saved.setup,
            initialFaction: saved.faction,
            runningRound: runningRound,
            cancellable: cancellable,
            hasLast: remembered != null)));
    if (choice == null) return null;
    await SettingsService.saveSetup(scenario, choice);
    return choice;
  }

  @override
  State<GameSetupScreen> createState() => _GameSetupScreenState();
}

const _rivalColors = [
  Color(0xFFE08A6F), Color(0xFF8FD48A), Color(0xFFC9A0E8), Color(0xFFF0D36A),
  Color(0xFF7FD1D6), Color(0xFFF2A6C8), Color(0xFFB0C4DE), Color(0xFFD9B38C),
];

class _GameSetupScreenState extends State<GameSetupScreen> {
  late GameSetup _setup = GameSetupScreen.normalize(widget.scenario, widget.initial);
  String _preset = 'last';

  /// A scenario with sites: the factions of its region layer (empty for the free game).
  late final StartKind _kind = widget.scenario.start;
  late final RegionLayer? _layer = switch (_kind) {
    SiteStart(:final regions) => Maps.layerOf(regions),
    CircleStart() || PlacedStart() => null,
  };
  late final List<Faction> _factions = switch (_kind) {
    SiteStart s => s.factionsOn(_layer!),
    CircleStart() || PlacedStart() => const [],
  };
  late String? _faction = GameSetupScreen.normalizeFaction(widget.scenario, _factions, widget.initialFaction);
  bool get _sites => _kind is SiteStart;
  Faction? get _played => _factions.where((f) => f.id == _faction).firstOrNull;

  static const _first = GameSetup(levels: ['easy', 'easy', 'easy']);
  static const _mixed = GameSetup(
    levels: ['hardRules', 'hardRules', 'mediumEnhanced', 'medium', 'easy', 'hard'],
    styles: [null, 'turtle', 'rusher', 'boomer', null, null],
  );

  @override
  void initState() {
    super.initState();
    if (!widget.hasLast && widget.scenario == Scenario.free) {
      _preset = 'first';
      _draft(_setup.copyWith(levels: _first.levels, styles: _first.styles));
    }
  }

  /// The draft as the start will take it: what the scenario fixes has the preset's value, whatever the controls say.
  void _draft(GameSetup next) => _setup = GameSetupScreen.normalize(widget.scenario, next);

  void _apply(String key, GameSetup rivals) => setState(() {
        _preset = key;
        _draft(_setup.copyWith(levels: rivals.levels, styles: rivals.styles));
      });

  void _change(GameSetup next) => setState(() {
        _draft(next);
        _preset = 'custom';
      });

  Future<void> _edit(int i) async {
    final r = await showRivalSheet(context, number: i + 1, level: _setup.levels[i], style: _setup.styleOf(i));
    if (r == null || !mounted) return;
    final levels = [..._setup.levels]..[i] = r.level;
    final styles = [for (var k = 0; k < _setup.opponents; k++) k == i ? r.style : _setup.styleOf(k)];
    _change(_setup.copyWith(levels: levels, styles: styles));
  }

  void _setAll({String? level, bool style = false, String? styleValue}) {
    final levels = [for (final l in _setup.levels) level ?? l];
    final styles = [
      for (var k = 0; k < levels.length; k++)
        (AiDifficulty.byName(levels[k])?.allowsPlaystyle ?? false) ? (style ? styleValue : _setup.styleOf(k)) : null,
    ];
    _change(_setup.copyWith(levels: levels, styles: styles));
  }

  Widget _panel(Widget child, {EdgeInsets? padding}) => Container(
      decoration: HudStyle.box(),
      padding: padding ?? EdgeInsets.all(MediaQuery.of(context).size.width < 520 ? 12 : 20),
      child: child);

  Widget _title(String t, [String? trailing]) => Row(children: [
        Text(t, style: const TextStyle(color: HudStyle.gold, fontSize: 17, fontWeight: FontWeight.w600)),
        if (trailing != null) ...[const SizedBox(width: 8), Text(trailing, style: const TextStyle(color: HudStyle.muted, fontSize: 14))],
      ]);

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 13, color: HudStyle.muted, letterSpacing: .8)),
      );

  Widget _world() {
    final n = _setup.opponents;
    final options = GameOptionsPanel(
      setup: _setup,
      onChanged: (next) => setState(() => _draft(next)),
      hidden: {...widget.scenario.hiddenOptions, if (widget.scenario != Scenario.free) SetupOption.researchVictory},
      fixed: widget.scenario.setup.fixed,
      noun: _sites ? widget.scenario.factionNoun : 'rival',
    );
    if (_sites) return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [_title(context.t('setup:computerPlayers')), _difficulty(), options]));
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title(context.t('setup:yourWorld')),
      _label(context.t('setup:rivals')),
      Row(children: [
        _RoundButton(key: const ValueKey('fewer'), icon: Icons.remove, onTap: n > GameSetup.minOpponents ? () => _change(_setup.withOpponents(n - 1)) : null),
        SizedBox(width: 44, child: Text('$n', key: const ValueKey('rival-count'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22))),
        _RoundButton(key: const ValueKey('more'), icon: Icons.add, onTap: n < GameSetup.maxOpponents ? () => _change(_setup.withOpponents(n + 1)) : null),
        const SizedBox(width: 8),
        Text(context.t('setup:maxRivals', args: {'max': GameSetup.maxOpponents}), style: const TextStyle(color: HudStyle.muted)),
      ]),
      _label(context.t('setup:startDistance')),
      OptionSeg<StartDistance>(
        keyPrefix: 'distance',
        values: StartDistance.values,
        id: (d) => d.label,
        label: (d) => d.nameIn(context),
        value: _setup.distance,
        onChanged: (d) => setState(() => _draft(_setup.copyWith(distance: d))),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(context.t('setup:startDistanceHelp', args: {'radius': _setup.distance.radius}),
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      options,
      const SizedBox(height: 14),
      Center(child: _Ring(rivals: n)),
    ]));
  }

  /// One level for all the computer players of a scenario.
  Widget _difficulty() {
    final level = _setup.levels.first;
    final info = LevelInfo.of(level);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(context.t('setup:difficulty')),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final l in LevelInfo.available)
          ChoiceChip(
            key: ValueKey('level-${l.level.name}'),
            label: Text(l.level.nameIn(context)),
            selected: l.level.name == level,
            onSelected: widget.scenario.setup.fixed.contains(SetupOption.rivals)
                ? null
                : (_) => setState(() => _draft(_setup.copyWith(levels: [l.level.name]))),
          ),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(context.t('setup:allOnThisLevel', args: {'blurb': info.blurbIn(context)}), key: const ValueKey('level-help'), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
    ]);
  }

  /// The factions of a scenario to choose from; the one played is marked.
  Widget _factionList({required bool scroll}) {
    final layer = _layer!;
    final start = _kind as SiteStart;
    final rows = [
      for (final f in _factions)
        InkWell(
          key: ValueKey('faction-${f.id}'),
          onTap: () => setState(() => _faction = f.id),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: f.id == _faction ? const Color(0x33E3C27E) : Colors.transparent,
            child: Row(children: [
              Icon(f.id == _faction ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  size: 18, color: f.id == _faction ? HudStyle.gold : HudStyle.muted),
              const SizedBox(width: 10),
              Expanded(child: Text(widget.scenario.factionNameIn(context, f), overflow: TextOverflow.ellipsis, style: TextStyle(color: f.id == _faction ? HudStyle.gold : HudStyle.text, fontSize: 16))),
              Text(context.t('setup:cities', count: 1 + start.citiesBesideCapital(f, layer)), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
            ]),
          ),
        ),
    ];
    final list = scroll
        ? ListView(key: const ValueKey('faction-list'), children: rows)
        : SizedBox(height: 300, child: ListView(key: const ValueKey('faction-list'), children: rows));
    final noun = widget.scenario.factionNoun;
    final others = _factions.length - 1;
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.t('setup:yourFaction', context: noun, args: {'noun': widget.scenario.factionNounIn(context, 1)}), style: const TextStyle(color: HudStyle.gold, fontSize: 17, fontWeight: FontWeight.w600)),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            context.t('setup:otherFactions', count: others, context: noun, args: {'nouns': widget.scenario.factionNounIn(context, others)}),
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      const SizedBox(height: 8),
      if (scroll) Expanded(child: list) else list,
    ]));
  }

  Widget _presetChip(String key, String label, GameSetup? rivals) => ChoiceChip(
        key: ValueKey('preset-$key'),
        label: Text(label),
        selected: _preset == key,
        onSelected: rivals == null ? null : (_) => _apply(key, rivals),
      );

  Widget _rivals({required bool scrollList}) {
    final rows = [for (var i = 0; i < _setup.opponents; i++) _RivalRow(index: i, setup: _setup, onTap: () => _edit(i))];
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title(context.t('setup:rivals'), context.t('setup:rivalCount', args: {'number': _setup.opponents, 'max': GameSetup.maxOpponents})),
      const SizedBox(height: 10),
      Text(context.t('setup:startFromSetup'), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 4, children: [
        _presetChip('first', context.t('setup:presetFirst'), _first),
        _presetChip('mixed', context.t('setup:presetMixed'), _mixed),
        _presetChip('last', context.t('setup:presetLast'), widget.hasLast ? widget.initial : null),
        ChoiceChip(key: const ValueKey('preset-custom'), label: Text(context.t('setup:presetCustom')), selected: _preset == 'custom', onSelected: null),
      ]),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: const Color(0x1AE3C27E), borderRadius: BorderRadius.circular(10)),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(context.t('setup:setAllTo'), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            key: const ValueKey('set-all-level'),
            tooltip: context.t('setup:setAllDifficulty'),
            onSelected: (l) => _setAll(level: l),
            itemBuilder: (_) => [for (final i in LevelInfo.available) PopupMenuItem(value: i.level.name, child: Text(i.level.nameIn(context)))],
            child: Padding(padding: const EdgeInsets.all(10), child: Text(context.t('setup:difficultyMenu'))),
          ),
          PopupMenuButton<String>(
            key: const ValueKey('set-all-style'),
            tooltip: context.t('setup:setAllPlaystyle'),
            onSelected: (s) => _setAll(style: true, styleValue: s == 'adaptive' ? null : s),
            itemBuilder: (_) => [for (final s in PlayStyle.all) PopupMenuItem(value: s.doctrine ?? 'adaptive', child: Text(s.nameIn(context)))],
            child: Padding(padding: const EdgeInsets.all(10), child: Text(context.t('setup:playstyleMenu'), style: const TextStyle(color: HudStyle.muted))),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      if (scrollList)
        Expanded(child: ListView(key: const ValueKey('rival-list'), children: rows))
      else
        Column(children: rows),
      const SizedBox(height: 6),
      Text(
        context.t('setup:rivalsHelp'),
        style: const TextStyle(fontSize: 13, color: HudStyle.muted),
      ),
    ]));
  }

  String _levelName(String level) => AiDifficulty.byName(level)?.nameIn(context) ?? level;

  String _counts() {
    final counts = <String, int>{};
    for (final l in _setup.levels) {
      counts[l] = (counts[l] ?? 0) + 1;
    }
    final order = [for (final i in LevelInfo.ladder.reversed) i.level.name];
    final keys = counts.keys.toList()..sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    // One rival: just its level ("Easy"); several: how many of each.
    if (_setup.opponents == 1) return _levelName(keys.single);
    return keys.map((k) => '${_levelName(k)} ×${counts[k]}').join(' · ');
  }

  /// The settings that differ from the usual, as parts of the summary line. A language may have its own wording per value
  /// (context), where the value's name cannot just be put into the phrase.
  String _spacingPart() => context.t('setup:summaryCitySpacing',
      context: _setup.citySpacing.name, args: {'spacing': _setup.citySpacing.nameIn(context).toLowerCase()});

  String _eventsPart(String key, EventFrequency f) =>
      context.t(key, context: f.name, args: {'frequency': f.nameIn(context).toLowerCase()});

  List<InlineSpan> _worldParts() {
    const gold = TextStyle(color: HudStyle.gold);
    return [
      if (_setup.citySpacing != CitySpacing.close) TextSpan(text: ' · ${_spacingPart()}', style: gold),
      if (_setup.fogOfWar) TextSpan(text: ' · ${context.t('setup:summaryFog')}', style: gold),
      if (_setup.events.isOn) TextSpan(text: ' · ${_eventsPart('setup:summaryEvents', _setup.events)}', style: gold),
      if (_setup.events.isOn && _setup.sky.isOn) TextSpan(text: ' · ${_eventsPart('setup:summarySkyEvents', _setup.sky)}', style: gold),
    ];
  }

  bool get _tough => _setup.levels.any((l) => const {'mediumEnhanced', 'hardRules', 'hard'}.contains(l));

  /// What a scenario game is: the faction played and what is set, in a few lines.
  Widget _siteSummary({required bool withStart}) {
    final played = _played;
    final extra = played == null ? 0 : (_kind as SiteStart).citiesBesideCapital(played, _layer!);
    final level = _levelName(_setup.levels.first);
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title(context.t('setup:yourGame')),
      const SizedBox(height: 8),
      if (played != null)
        Text(context.t('setup:youPlay', count: extra, args: {'faction': widget.scenario.factionNameIn(context, played)}),
            key: const ValueKey('you-play'), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      const SizedBox(height: 10),
      Text.rich(
          TextSpan(children: [
            TextSpan(text: '${widget.scenario.titleIn(context)} · '),
            TextSpan(text: level, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
            ..._worldParts(),
          ]),
          key: const ValueKey('world-summary'),
          style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
    ]);
    if (!withStart) return _panel(content);
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: SingleChildScrollView(child: content)),
      const SizedBox(height: 10),
      _startButton(),
      const SizedBox(height: 8),
      Center(child: Text(context.t('setup:remembered'), style: const TextStyle(fontSize: 14, color: HudStyle.muted))),
    ]));
  }

  Widget _summary({required bool withStart}) {
    if (_sites) return _siteSummary(withStart: withStart);
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title(context.t('setup:yourGame')),
      const SizedBox(height: 8),
      // Who you play against in one line; the rivals one by one only when
      // there are several (one rival would just repeat the line).
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${context.t('setup:youVs', count: _setup.opponents)} · '),
          TextSpan(text: _counts(), style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
          if (_setup.opponents == 1 && _styleText(0).isNotEmpty) TextSpan(text: ' · ${_styleText(0)}'),
        ]),
        key: const ValueKey('counts'),
        style: const TextStyle(fontSize: 14, color: HudStyle.muted),
      ),
      const SizedBox(height: 10),
      if (_setup.opponents > 1)
      for (var i = 0; i < _setup.opponents; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            _Dot(i + 1, size: 24),
            const SizedBox(width: 8),
            Expanded(child: Text(AiDifficulty.byName(_setup.levels[i])?.nameIn(context) ?? '', style: const TextStyle(fontSize: 14))),
            Text(_styleText(i), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
          ]),
        ),
      if (_setup.opponents > 1) const SizedBox(height: 4),
      Text.rich(
          TextSpan(children: [
            TextSpan(text: context.t('setup:distanceWorld', args: {'distance': _setup.distance.nameIn(context)})),
            ..._worldParts(),
          ]),
          key: const ValueKey('world-summary'),
          style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      if (_tough)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(HudStyle.radius), border: Border.all(color: HudStyle.rim)),
          child: Text(context.t('setup:toughTable'), style: const TextStyle(fontSize: 14)),
        ),
    ]);
    if (!withStart) return _panel(content);
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: SingleChildScrollView(child: content)),
      const SizedBox(height: 10),
      _startButton(),
      const SizedBox(height: 8),
      Center(child: Text(context.t('setup:remembered'), style: const TextStyle(fontSize: 14, color: HudStyle.muted))),
    ]));
  }

  String _styleText(int i) {
    final level = AiDifficulty.byName(_setup.levels[i]);
    if (level == null || !level.allowsPlaystyle) {
      return level?.available == true && level == AiDifficulty.hard ? context.t('rivalSheet:adapts') : '';
    }
    return PlayStyle.of(_setup.styleOf(i)).nameIn(context);
  }

  Widget _startButton() {
    final running = widget.runningRound;
    final button = SizedBox(
      height: 56,
      child: FilledButton(
        key: const ValueKey('start-game'),
        onPressed: () => Navigator.pop(context, SetupChoice(_setup, _faction)),
        child: Text(context.t(running != null ? 'setup:startNewGame' : 'setup:startGame'), style: const TextStyle(fontSize: 18)),
      ),
    );
    if (running == null) return button;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        key: const ValueKey('new-game-warning'),
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, size: 16, color: HudStyle.bad),
          const SizedBox(width: 6),
          Expanded(
            child: Text(context.t('setup:currentGameEnds', args: {'round': running}),
                style: const TextStyle(fontSize: 13, color: HudStyle.bad)),
          ),
        ]),
      ),
      button,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: widget.cancellable,
      child: Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: LayoutBuilder(builder: (context, c) {
        // Three columns need height too: on a low window the rival list would be squeezed away.
        final wide = c.maxWidth >= 900 && c.maxHeight >= 660;
        final header = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(children: [
            if (widget.cancellable) ...[
              OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: Text(context.t('common:back'))),
              const SizedBox(width: 12),
            ],
            Expanded(child: Text(_sites ? widget.scenario.titleIn(context) : context.t('setup:newGame'), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
          ]),
        );
        final body = wide
            ? Padding(
                padding: const EdgeInsets.fromLTRB(36, 8, 36, 36),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(width: 330, child: SingleChildScrollView(child: _world())),
                  const SizedBox(width: 20),
                  Expanded(child: _sites ? _factionList(scroll: true) : _rivals(scrollList: true)),
                  const SizedBox(width: 20),
                  SizedBox(width: 290, child: _summary(withStart: true)),
                ]),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(children: [_sites ? _factionList(scroll: false) : _rivals(scrollList: false), const SizedBox(height: 10), _world(), const SizedBox(height: 10), _summary(withStart: false)]),
                  ),
                ),
              );
        return Scaffold(
          backgroundColor: const Color(0xFF101826),
          bottomNavigationBar: wide ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 10), child: _startButton())),
          body: Stack(children: [
            const Positioned.fill(child: StartBackdrop()),
            Positioned.fill(child: Container(color: const Color(0x80080C13))),
            SafeArea(child: Column(children: [header, Expanded(child: body)])),
          ]),
        );
      }),
    ));
  }
}

class _Dot extends StatelessWidget {
  final int number;
  final double size;
  const _Dot(this.number, {this.size = 34});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: _rivalColors[(number - 1) % _rivalColors.length]),
        child: Text('$number', style: TextStyle(color: const Color(0xFF10151D), fontWeight: FontWeight.w600, fontSize: size * .4)),
      );
}

class _RivalRow extends StatelessWidget {
  final int index;
  final GameSetup setup;
  final VoidCallback onTap;
  const _RivalRow({required this.index, required this.setup, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final level = AiDifficulty.byName(setup.levels[index]);
    final info = LevelInfo.of(setup.levels[index]);
    final allows = level?.allowsPlaystyle ?? false;
    final style = PlayStyle.of(setup.styleOf(index));
    final lockedText = context.t(info.different ? 'rivalSheet:adapts' : 'rivalSheet:standard');
    final narrow = MediaQuery.of(context).size.width < 520;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: ValueKey('rival-$index'),
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: EdgeInsets.symmetric(horizontal: narrow ? 6 : 10, vertical: 4),
          decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            _Dot(index + 1, size: 30),
            if (!narrow) ...[const SizedBox(width: 10), SizedBox(width: 66, child: Text(context.t('setup:rivalNumber', args: {'number': index + 1}), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)))],
            SizedBox(width: narrow ? 6 : 8),
            Container(
              height: 40,
              padding: EdgeInsets.symmetric(horizontal: narrow ? 6 : 8),
              decoration: BoxDecoration(color: const Color(0xFF1D2736), borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.rim)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ChallengeMeter(info: info, small: true),
                const SizedBox(width: 6),
                Text(level?.nameIn(context) ?? '', style: TextStyle(fontWeight: FontWeight.w600, fontSize: narrow ? 13 : 14)),
              ]),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Row(children: [
                Icon(allows ? style.icon : Icons.lock_outline, size: 20, color: allows ? HudStyle.gold : HudStyle.muted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    allows ? style.nameIn(context) : lockedText,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontStyle: allows ? FontStyle.normal : FontStyle.italic, color: allows ? HudStyle.text : HudStyle.muted),
                  ),
                ),
              ]),
            ),
            if (!narrow) const Icon(Icons.chevron_right, color: HudStyle.muted),
          ]),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _RoundButton({super.key, required this.icon, this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        height: 44,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(shape: const CircleBorder(), padding: EdgeInsets.zero),
          onPressed: onTap,
          child: Icon(icon, size: 20),
        ),
      );
}

/// You and the rivals on the start ring, a picture of "start distance".
class _Ring extends StatelessWidget {
  final int rivals;
  const _Ring({required this.rivals});
  @override
  Widget build(BuildContext context) => Semantics(
        label: context.t('setup:startRing', count: rivals),
        child: SizedBox(
          width: 112,
          height: 112,
          child: CustomPaint(painter: _RingPainter(rivals)),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final int rivals;
  _RingPainter(this.rivals);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * .34;
    canvas.drawCircle(c, r, Paint()..color = const Color(0x73E3C27E)..style = PaintingStyle.stroke..strokeWidth = 1.5);
    final n = rivals + 1;
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / n;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r, 6, Paint()..color = i == 0 ? HudStyle.own : _rivalColors[(i - 1) % _rivalColors.length]);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.rivals != rivals;
}
