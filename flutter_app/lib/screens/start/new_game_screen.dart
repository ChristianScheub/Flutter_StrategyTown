import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../ui3d/hud/hud_style.dart';
import 'playstyles.dart';
import 'rival_sheet.dart';
import 'start_backdrop.dart';

/// The new game screen: your world on the left, the rivals in the middle (each with a level and a
/// playstyle), and what you are about to play on the right. On a phone the three stack. Pops
/// with the chosen [GameSetup] when the player presses Start.
class NewGameScreen extends StatefulWidget {
  final GameSetup initial;

  /// The round of the game that is running (opened from the game's menu):
  /// the screen says it ends. Null from the start screen.
  final int? runningRound;
  const NewGameScreen({super.key, required this.initial, this.runningRound});

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

const _rivalColors = [
  Color(0xFFE08A6F), Color(0xFF8FD48A), Color(0xFFC9A0E8), Color(0xFFF0D36A),
  Color(0xFF7FD1D6), Color(0xFFF2A6C8), Color(0xFFB0C4DE), Color(0xFFD9B38C),
];

class _NewGameScreenState extends State<NewGameScreen> {
  late GameSetup _setup = widget.initial;
  String _preset = 'last';

  static const _first = GameSetup(levels: ['easy', 'easy', 'easy']);
  static const _mixed = GameSetup(
    levels: ['hardRules', 'hardRules', 'mediumEnhanced', 'medium', 'easy', 'hard'],
    styles: [null, 'turtle', 'rusher', 'boomer', null, null],
  );

  void _apply(String key, GameSetup rivals) => setState(() {
        _preset = key;
        _setup = _setup.copyWith(levels: rivals.levels, styles: rivals.styles);
      });

  void _change(GameSetup next) => setState(() {
        _setup = next;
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
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Your world'),
      _label('Rivals'),
      Row(children: [
        _RoundButton(key: const ValueKey('fewer'), icon: Icons.remove, onTap: n > GameSetup.minOpponents ? () => _change(_setup.withOpponents(n - 1)) : null),
        SizedBox(width: 44, child: Text('$n', key: const ValueKey('rival-count'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22))),
        _RoundButton(key: const ValueKey('more'), icon: Icons.add, onTap: n < GameSetup.maxOpponents ? () => _change(_setup.withOpponents(n + 1)) : null),
        const SizedBox(width: 8),
        Text('of ${GameSetup.maxOpponents}', style: const TextStyle(color: HudStyle.muted)),
      ]),
      _label('Start distance'),
      _Seg<StartDistance>(
        keyPrefix: 'distance',
        values: StartDistance.values,
        label: (d) => d.label,
        value: _setup.distance,
        onChanged: (d) => setState(() => _setup = _setup.copyWith(distance: d)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('Rivals start about ${_setup.distance.radius} tiles from the middle. Far and Huge mean a longer, calmer start: it takes many rounds to reach a rival.',
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      _label('City spacing'),
      _Seg<CitySpacing>(
        keyPrefix: 'spacing',
        values: CitySpacing.values,
        label: (c) => c.label,
        value: _setup.citySpacing,
        onChanged: (c) => setState(() => _setup = _setup.copyWith(citySpacing: c)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            _setup.citySpacing == CitySpacing.close
                ? 'Cities may stand close together, as long as they do not share land.'
                : 'Two cities need at least ${_setup.citySpacing.gap} tiles between them, for you and for every rival. '
                    'Each city gets more land of its own, and you will settle fewer.',
            key: const ValueKey('spacing-help'),
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      _label('Starting zoom'),
      _Seg<MapSize>(
        keyPrefix: 'zoom',
        values: MapSize.values,
        label: (m) => const {MapSize.small: 'Close', MapSize.medium: 'Medium', MapSize.large: 'Wide'}[m]!,
        value: _setup.mapSize,
        onChanged: (m) => setState(() => _setup = _setup.copyWith(mapSize: m)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('You see a ${const {MapSize.small: 'small', MapSize.medium: 'medium', MapSize.large: 'large'}[_setup.mapSize]} area at first.',
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      _label('Fog of war'),
      _Seg<bool>(
        keyPrefix: 'fog',
        values: const [false, true],
        label: (on) => on ? 'On' : 'Off',
        value: _setup.fogOfWar,
        onChanged: (on) => setState(() => _setup = _setup.copyWith(fogOfWar: on)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            _setup.fogOfWar
                ? 'You see rivals only where your units and buildings see. The computer players see you the same way.'
                : 'Off: you see every rival, and the computer players know where your cities are.',
            key: const ValueKey('fog-help'),
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      _label('World'),
      _Seg<WorldStyle>(
        keyPrefix: 'world',
        values: WorldStyle.values,
        label: (m) => m.label,
        value: _setup.worldStyle,
        onChanged: (m) => setState(() => _setup = _setup.copyWith(worldStyle: m)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            _setup.worldStyle == WorldStyle.realistic
                ? 'Seas with coasts, bays and islands, and long rivers with fords. Mountains and forests lie in clusters.'
                : 'Classic: many small lakes and ponds, no seas and no rivers. Mountains and forests lie in clusters.',
            key: const ValueKey('world-help'),
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      _label('Diplomacy'),
      _Seg<DiplomacyMode>(
        keyPrefix: 'diplomacy',
        values: DiplomacyMode.values,
        label: (m) => m.label,
        value: _setup.diplomacy,
        onChanged: (m) => setState(() => _setup = _setup.copyWith(diplomacy: m)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            _setup.diplomacy == DiplomacyMode.deep
                ? 'Conquests, declared wars, broken treaties and troops on foreign land are remembered and fade over time. '
                    'Every computer player holds an opinion of every other player, and a reputation follows those who break their word.'
                : 'Classic: the computer players answer by the strength of the armies; only a left alliance is remembered.',
            key: const ValueKey('diplomacy-help'),
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      _label('Random events'),
      _Seg<EventFrequency>(
        keyPrefix: 'events',
        values: EventFrequency.values,
        label: (f) => f.label,
        value: _setup.events,
        onChanged: (f) => setState(() => _setup = _setup.copyWith(events: f)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            _setup.events.isOn
                ? '${_setup.events.description} Drought, rich harvest, plague, flood, fog, ruins with a find and a magic sword. '
                    'Every player gets the same lot, and a weather report warns you three rounds ahead. '
                    'Floods and the receding water of a drought begin at round 60 or in era 2.'
                : 'Off: no random events. The game plays as it always did.',
            key: const ValueKey('events-help'),
            style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      ),
      if (_setup.events.isOn) ...[
        _label('Sky events'),
        _Seg<EventFrequency>(
          keyPrefix: 'sky',
          values: EventFrequency.values,
          label: (f) => f.label,
          value: _setup.sky,
          onChanged: (f) => setState(() => _setup = _setup.copyWith(sky: f)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              _setup.sky.isOn
                  ? 'Meteorites: four rings are marked on the map two rounds ahead; units in a ring lose most of their health, '
                      'buildings half, and each crater holds iron. Never the capital. From round 60 or era 2.'
                  : 'Off: nothing falls from the sky (the default).',
              key: const ValueKey('sky-help'),
              style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
        ),
      ],
      const SizedBox(height: 14),
      Center(child: _Ring(rivals: n)),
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
      _title('Rivals', '${_setup.opponents} of ${GameSetup.maxOpponents}'),
      const SizedBox(height: 10),
      const Text('Start from a setup', style: TextStyle(fontSize: 14, color: HudStyle.muted)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 4, children: [
        _presetChip('first', 'First game', _first),
        _presetChip('mixed', 'Mixed table', _mixed),
        _presetChip('last', 'Last setup', widget.initial),
        ChoiceChip(key: const ValueKey('preset-custom'), label: const Text('Custom'), selected: _preset == 'custom', onSelected: null),
      ]),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: const Color(0x1AE3C27E), borderRadius: BorderRadius.circular(10)),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('Set all to', style: TextStyle(fontSize: 14, color: HudStyle.muted)),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            key: const ValueKey('set-all-level'),
            tooltip: 'Set every rival to a difficulty',
            onSelected: (l) => _setAll(level: l),
            itemBuilder: (_) => [for (final i in LevelInfo.available) PopupMenuItem(value: i.level.name, child: Text(i.level.label))],
            child: const Padding(padding: EdgeInsets.all(10), child: Text('Difficulty ▾')),
          ),
          PopupMenuButton<String>(
            key: const ValueKey('set-all-style'),
            tooltip: 'Set every rival to a playstyle',
            onSelected: (s) => _setAll(style: true, styleValue: s == 'adaptive' ? null : s),
            itemBuilder: (_) => [for (final s in PlayStyle.all) PopupMenuItem(value: s.doctrine ?? 'adaptive', child: Text(s.label))],
            child: const Padding(padding: EdgeInsets.all(10), child: Text('Playstyle ▾', style: TextStyle(color: HudStyle.muted))),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      if (scrollList)
        Expanded(child: ListView(key: const ValueKey('rival-list'), children: rows))
      else
        Column(children: rows),
      const SizedBox(height: 6),
      const Text(
        'Tap a rival to change both. Playstyles are for Medium, Hard and Very hard; easier levels and the Adaptive AI choose for themselves.',
        style: TextStyle(fontSize: 13, color: HudStyle.muted),
      ),
    ]));
  }

  String _counts() {
    final counts = <String, int>{};
    for (final l in _setup.levels) {
      final label = AiDifficulty.byName(l)?.label ?? l;
      counts[label] = (counts[label] ?? 0) + 1;
    }
    final order = [for (final i in LevelInfo.ladder.reversed) i.level.label];
    final keys = counts.keys.toList()..sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    // One rival: just its level ("Easy"); several: how many of each.
    if (_setup.opponents == 1) return keys.single;
    return keys.map((k) => '$k ×${counts[k]}').join(' · ');
  }

  bool get _tough => _setup.levels.any((l) => const {'mediumEnhanced', 'hardRules', 'hard'}.contains(l));

  Widget _summary({required bool withStart}) {
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Your game'),
      const SizedBox(height: 8),
      // Who you play against in one line; the rivals one by one only when
      // there are several (one rival would just repeat the line).
      Text.rich(
        TextSpan(children: [
          TextSpan(text: 'You vs ${_setup.opponents} ${_setup.opponents == 1 ? 'rival' : 'rivals'} · '),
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
            Expanded(child: Text(AiDifficulty.byName(_setup.levels[i])?.label ?? '', style: const TextStyle(fontSize: 14))),
            Text(_styleText(i), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
          ]),
        ),
      if (_setup.opponents > 1) const SizedBox(height: 4),
      Text.rich(
          TextSpan(children: [
            TextSpan(
                text:
                    '${_setup.distance.label} distance · ${const {MapSize.small: 'Close', MapSize.medium: 'Medium', MapSize.large: 'Wide'}[_setup.mapSize]} zoom · random world'),
            if (_setup.citySpacing != CitySpacing.close)
              TextSpan(text: ' · ${_setup.citySpacing.label.toLowerCase()} city spacing', style: const TextStyle(color: HudStyle.gold)),
            if (_setup.fogOfWar) const TextSpan(text: ' · fog of war', style: TextStyle(color: HudStyle.gold)),
            if (_setup.diplomacy == DiplomacyMode.deep)
              const TextSpan(text: ' · deep diplomacy', style: TextStyle(color: HudStyle.gold)),
            if (_setup.worldStyle == WorldStyle.classic)
              const TextSpan(text: ' · classic world', style: TextStyle(color: HudStyle.gold)),
            if (_setup.events.isOn)
              TextSpan(text: ' · ${_setup.events.label.toLowerCase()} events', style: const TextStyle(color: HudStyle.gold)),
            if (_setup.events.isOn && _setup.sky.isOn)
              TextSpan(text: ' · ${_setup.sky.label.toLowerCase()} sky events', style: const TextStyle(color: HudStyle.gold)),
          ]),
          key: const ValueKey('world-summary'),
          style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
      if (_tough)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(HudStyle.radius), border: Border.all(color: HudStyle.rim)),
          child: const Text('A tough table. Easy is a good first game.', style: TextStyle(fontSize: 14)),
        ),
    ]);
    if (!withStart) return _panel(content);
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: SingleChildScrollView(child: content)),
      const SizedBox(height: 10),
      _startButton(),
      const SizedBox(height: 8),
      const Center(child: Text('Settings are remembered', style: TextStyle(fontSize: 14, color: HudStyle.muted))),
    ]));
  }

  String _styleText(int i) {
    final level = AiDifficulty.byName(_setup.levels[i]);
    if (level == null || !level.allowsPlaystyle) return level?.available == true && level == AiDifficulty.hard ? 'Adapts' : '';
    return PlayStyle.of(_setup.styleOf(i)).label;
  }

  Widget _startButton() {
    final running = widget.runningRound;
    final button = SizedBox(
      height: 56,
      child: FilledButton(
        key: const ValueKey('start-game'),
        onPressed: () => Navigator.pop(context, _setup),
        child: Text(running != null ? 'Start new game' : 'Start game', style: const TextStyle(fontSize: 18)),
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
            child: Text('Your current game (round $running) will end.',
                style: const TextStyle(fontSize: 13, color: HudStyle.bad)),
          ),
        ]),
      ),
      button,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: LayoutBuilder(builder: (context, c) {
        // Three columns need height too: on a low window the rival list would be squeezed away.
        final wide = c.maxWidth >= 900 && c.maxHeight >= 660;
        final header = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(children: [
            OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: const Text('‹ Back')),
            const SizedBox(width: 12),
            const Expanded(child: Text('New game', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
          ]),
        );
        final body = wide
            ? Padding(
                padding: const EdgeInsets.fromLTRB(36, 8, 36, 36),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(width: 330, child: SingleChildScrollView(child: _world())),
                  const SizedBox(width: 20),
                  Expanded(child: _rivals(scrollList: true)),
                  const SizedBox(width: 20),
                  SizedBox(width: 290, child: _summary(withStart: true)),
                ]),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(children: [_rivals(scrollList: false), const SizedBox(height: 10), _world(), const SizedBox(height: 10), _summary(withStart: false)]),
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
    );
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
    final lockedText = info.different ? 'Adapts' : 'Standard';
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
            if (!narrow) ...[const SizedBox(width: 10), SizedBox(width: 66, child: Text('Rival ${index + 1}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)))],
            SizedBox(width: narrow ? 6 : 8),
            Container(
              height: 40,
              padding: EdgeInsets.symmetric(horizontal: narrow ? 6 : 8),
              decoration: BoxDecoration(color: const Color(0xFF1D2736), borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.rim)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ChallengeMeter(info: info, small: true),
                const SizedBox(width: 6),
                Text(level?.label ?? '', style: TextStyle(fontWeight: FontWeight.w600, fontSize: narrow ? 13 : 14)),
              ]),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Row(children: [
                Icon(allows ? style.icon : Icons.lock_outline, size: 20, color: allows ? HudStyle.gold : HudStyle.muted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    allows ? style.label : lockedText,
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

class _Seg<T> extends StatelessWidget {
  final String keyPrefix;
  final List<T> values;
  final String Function(T) label;
  final T value;
  final ValueChanged<T> onChanged;
  const _Seg({required this.keyPrefix, required this.values, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(HudStyle.radius),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: HudStyle.rim), borderRadius: BorderRadius.circular(HudStyle.radius)),
          child: Row(children: [
            for (final v in values)
              Expanded(
                child: InkWell(
                  key: ValueKey('$keyPrefix-${label(v)}'),
                  onTap: () => onChanged(v),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    color: v == value ? const Color(0x33E3C27E) : const Color(0xFF1D2736),
                    child: Text(label(v), style: TextStyle(color: v == value ? HudStyle.gold : HudStyle.text)),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// You and the rivals on the start ring, a picture of "start distance".
class _Ring extends StatelessWidget {
  final int rivals;
  const _Ring({required this.rivals});
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Start positions on a ring: you and $rivals rivals',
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
