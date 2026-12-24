// Three design drafts for the unit controls on a phone (docs/design/unit-controls/). The new controls are mock
// widgets; the map and HUD behind them are pictures of the real game (docs/design/unit-controls/plates/).
// Any layout overflow fails the test, at both text sizes.
@Tags(['screenshots'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart' show CombatPreview;
import 'package:flutter_city_frontend/ui3d/hud/combat_verdict.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'shot_tools.dart';
import 'unit_controls_common.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _plates = String.fromEnvironment('PLATE_DIR', defaultValue: '../docs/design/unit-controls/plates');
const _amber = Color(0xFFE8C25A);
const _attackRed = Color(0xFFB8454F);

/// What a picture shows.
enum Step { select, preview, attacked, pick, waits, closed, extra, tile, troop, civil, building, targets }

late CombatVerdict _verdict;

// Small building blocks ------------------------------------------------------

Widget _portrait(double size) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    border: Border.all(color: HudStyle.own, width: 1.5),
  ),
  clipBehavior: Clip.antiAlias,
  child: ModelIcon.unit(UnitType.legionary, size: size),
);

Widget _text(
  String s, {
  double size = 13.5,
  Color color = HudStyle.text,
  FontWeight weight = FontWeight.w500,
  int? lines,
}) => Text(
  s,
  maxLines: lines,
  overflow: lines == null ? null : TextOverflow.ellipsis,
  style: TextStyle(fontSize: size, color: color, fontWeight: weight, height: 1.25),
);

/// Health bar, figure and the actions left (dots).
Widget _health({bool used = false, double width = 70}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Container(
      width: width,
      height: 6,
      decoration: BoxDecoration(color: HudStyle.good, borderRadius: BorderRadius.circular(3)),
    ),
    const SizedBox(width: 6),
    _text('100', size: 12, color: HudStyle.muted),
    const SizedBox(width: 6),
    for (var i = 0; i < 2; i++)
      Padding(
        padding: const EdgeInsets.only(right: 3),
        child: Icon(Icons.circle, size: 8, color: used ? HudStyle.rim : HudStyle.gold),
      ),
  ],
);

Widget _iconButton(IconData icon, {String? tip, double size = 44, Color color = HudStyle.text}) => SizedBox(
  width: size,
  height: size,
  child: Icon(icon, size: 22, color: color, semanticLabel: tip),
);

enum Kind { attack, gold, plain }

Widget _button(String label, {IconData? icon, Kind kind = Kind.plain, double height = 44}) {
  final fg = kind == Kind.gold ? const Color(0xFF241A08) : (kind == Kind.attack ? Colors.white : HudStyle.text);
  return Container(
    constraints: BoxConstraints(minHeight: height),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: kind == Kind.attack ? _attackRed : (kind == Kind.gold ? HudStyle.gold : const Color(0x14FFFFFF)),
      borderRadius: BorderRadius.circular(height / 2),
      border: kind == Kind.plain ? Border.all(color: HudStyle.rim) : null,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 6)],
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Verdict word with its sign.
Widget _headline({double size = 16}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(_verdict.icon, color: _verdict.color, size: size + 4),
    const SizedBox(width: 6),
    _text(_verdict.headline, size: size, color: _verdict.color, weight: FontWeight.w800),
  ],
);

Widget _verdictLines() => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    _text(_verdict.result, size: 13),
    _text('It hits back for 6 (you have 100)', size: 13, color: _verdict.color, weight: FontWeight.w600),
  ],
);

/// Under way: what, how long, stop; and why it waits.
Widget _travel() => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  mainAxisSize: MainAxisSize.min,
  children: [
    Row(
      children: [
        const Icon(Icons.flag, size: 18, color: HudStyle.gold),
        const SizedBox(width: 6),
        Expanded(child: _text('On the way · ~4 turns', weight: FontWeight.w700)),
        _button('Stop', icon: Icons.stop_rounded, height: 40),
      ],
    ),
    const SizedBox(height: 6),
    Row(
      children: [
        const Icon(Icons.warning_amber_rounded, size: 18, color: _amber),
        const SizedBox(width: 6),
        Expanded(child: _text('Waits: enemy Soldier Troop in reach', size: 12.5, color: _amber)),
      ],
    ),
    const SizedBox(height: 4),
    Align(alignment: Alignment.centerRight, child: _button('Go anyway', height: 40)),
  ],
);

Widget _stats() => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    _text('Attack 10 · Defence 8 · Range 1', size: 13),
    _text('Footman · later Musketeer', size: 13, color: HudStyle.muted),
    _text('Strong: Anti-armour x1.3, Siege x1.3', size: 13, color: HudStyle.good),
    _text('Weak: Machine gun x0.7, Armour x0.8', size: 13, color: HudStyle.bad),
    _text('Recruit · XP 0, Veteran at 8', size: 13, color: HudStyle.muted),
  ],
);

/// The one hint bar of every "tap the map" mode. It takes the place of the bottom bar.
Widget pickBar(String text) => HudPanel(
  padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
  child: Row(
    children: [
      const Icon(Icons.touch_app, color: HudStyle.gold),
      const SizedBox(width: 10),
      Expanded(child: _text(text, size: 14, weight: FontWeight.w700, lines: 2)),
      const SizedBox(width: 8),
      _button('Cancel', icon: Icons.close),
    ],
  ),
);

// Flow A: side column (landscape) / compact sheet (portrait) ------------------

Widget _sectionPreview() => Container(
  padding: const EdgeInsets.fromLTRB(10, 2, 2, 10),
  decoration: BoxDecoration(
    color: const Color(0x0DFFFFFF),
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: HudStyle.rim),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: _headline()),
          ),
          _iconButton(Icons.close, tip: 'Hide preview', size: 36, color: HudStyle.muted),
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _verdictLines(),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: _button('Attack', icon: Icons.gps_fixed, kind: Kind.attack),
                ),
                const SizedBox(width: 6),
                Expanded(flex: 2, child: _button('Why?')),
              ],
            ),
          ],
        ),
      ),
    ],
  ),
);

Widget _headerA(Step step, {required bool column}) => Row(
  children: [
    _portrait(36),
    const SizedBox(width: 8),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _text('Legionary', size: 15, weight: FontWeight.w800, lines: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: _health(used: step == Step.attacked, width: column ? 44 : 90),
          ),
        ],
      ),
    ),
    _iconButton(column ? Icons.chevron_right : Icons.expand_more, tip: 'Fold away', size: 40),
    _iconButton(Icons.close, tip: 'Deselect', size: 40),
  ],
);

List<Widget> _bodyA(Step step) => [
  if (step == Step.waits) ...[_travel(), const SizedBox(height: 8)],
  if (step == Step.select) _sectionPreview(),
  if (step == Step.preview || step == Step.waits) _button('Show preview: ${_verdict.headline}', icon: _verdict.icon),
  if (step == Step.attacked)
    _text('Attacked: Soldier Troop has 71 of 80. No actions left.', size: 13, color: HudStyle.muted),
  if (step == Step.extra) _stats(),
];

Widget _footerA(Step step) => Row(
  children: [
    if (step != Step.waits) ...[
      Expanded(child: _button('Send to…', icon: Icons.flag_outlined)),
      const SizedBox(width: 6),
    ],
    Expanded(child: _button(step == Step.extra ? 'Hide stats' : 'Stats', icon: Icons.bar_chart)),
  ],
);

List<Widget> flowA(Step step, bool land) {
  if (step == Step.closed) return const [];
  if (step == Step.pick) {
    return [
      Positioned(
        left: land ? 120 : 8,
        right: land ? 120 : 8,
        bottom: 8,
        child: pickBar('Tap where the Legionary should go'),
      ),
    ];
  }
  if (land) {
    if (step == Step.extra) {
      // Folded away: a tab at the edge.
      return [
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          width: 48,
          child: ColoredBox(
            color: HudStyle.panelSolid,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _iconButton(Icons.chevron_left, tip: 'Open unit column'),
                _portrait(36),
                const SizedBox(height: 8),
                Icon(_verdict.icon, color: _verdict.color, semanticLabel: _verdict.headline),
                const SizedBox(height: 8),
                _iconButton(Icons.close, tip: 'Deselect'),
              ],
            ),
          ),
        ),
      ];
    }
    return [
      Positioned(
        right: 0,
        top: 0,
        bottom: 0,
        width: 248,
        child: Container(
          decoration: const BoxDecoration(
            color: HudStyle.panelSolid,
            border: Border(left: BorderSide(color: HudStyle.rim)),
          ),
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _headerA(step, column: true),
              const SizedBox(height: 4),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _bodyA(step)),
                ),
              ),
              const SizedBox(height: 4),
              _footerA(step),
            ],
          ),
        ),
      ),
    ];
  }
  return [
    Positioned(
      left: 8,
      right: 8,
      bottom: 84,
      child: HudPanel(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _headerA(step, column: false),
            const SizedBox(height: 6),
            ..._bodyA(step),
            const SizedBox(height: 8),
            _footerA(step),
          ],
        ),
      ),
    ),
  ];
}

// Flow B: map first -----------------------------------------------------------

const _cardKey = ValueKey('targetCard');
const _barKey = ValueKey('actionBar');

Widget _barAction(IconData icon, String label, {bool lit = false}) => Container(
  width: 48,
  constraints: const BoxConstraints(minHeight: 48),
  decoration: BoxDecoration(color: lit ? const Color(0x33E3C27E) : null, borderRadius: BorderRadius.circular(10)),
  padding: const EdgeInsets.symmetric(horizontal: 2),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 20, color: lit ? HudStyle.gold : HudStyle.text),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(fontSize: 11.5, color: lit ? HudStyle.gold : HudStyle.text, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  ),
);

/// The verdict in the bar: it opens the card with the one red Attack button.
Widget _barVerdict({bool short = false, bool open = false}) {
  final icon = Icon(_verdict.icon, size: short ? 20 : 18, color: _verdict.color);
  final chevron = Icon(Icons.chevron_right, size: 16, color: _verdict.color);
  final word = _text(_verdict.headline, size: short ? 11.5 : 13.5, color: _verdict.color, weight: FontWeight.w800);
  return Container(
    constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
    padding: EdgeInsets.symmetric(horizontal: short ? 4 : 8),
    margin: const EdgeInsets.only(right: 2),
    decoration: BoxDecoration(
      color: _verdict.color.withValues(alpha: open ? 0.3 : 0.14),
      borderRadius: BorderRadius.circular(short ? 12 : 24),
      border: Border.all(color: _verdict.color.withValues(alpha: 0.7)),
    ),
    child: short
        ? Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [icon, chevron]),
              word,
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [icon, const SizedBox(width: 4), word, chevron],
          ),
  );
}

/// The one line: who, then what it can do, then close.
Widget _actionBar({Widget? picture, required String name, Widget? under, List<Widget> actions = const []}) => HudPanel(
  key: _barKey,
  padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
  child: Row(
    children: [
      if (picture != null) ...[picture, const SizedBox(width: 8)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _text(name, size: 14, weight: FontWeight.w800, lines: 1),
            if (under != null) FittedBox(fit: BoxFit.scaleDown, child: under),
          ],
        ),
      ),
      ...actions,
      _iconButton(Icons.close, tip: 'Deselect', size: 40),
    ],
  ),
);

Widget _legionaryBar(Step step, bool land, bool big, {bool cardOpen = false, bool infoOpen = false}) {
  final waits = step == Step.waits;
  return _actionBar(
    picture: land || !big ? _portrait(34) : null,
    name: 'Legionary',
    under: _health(used: step == Step.attacked, width: land ? 70 : 34),
    actions: [
      if (step != Step.attacked) _barVerdict(short: !land && (waits || big), open: cardOpen),
      if (waits) _barAction(Icons.stop_rounded, 'Stop'),
      _barAction(Icons.flag_outlined, 'Send to'),
      _barAction(Icons.info_outline, 'Info', lit: infoOpen),
    ],
  );
}

/// A line over the bar: a result, or why the unit waits (with its own button).
Widget _noteLine(String text, {Color color = HudStyle.text, IconData? icon, Widget? button}) => HudPanel(
  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
  child: Row(
    children: [
      if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 8)],
      Expanded(
        child: _text(text, size: 13, color: color, weight: FontWeight.w600),
      ),
      if (button != null) ...[const SizedBox(width: 8), button] else const SizedBox(height: 30),
    ],
  ),
);

/// The card of the chosen target: the only red Attack button. Flat beside the unit when held sideways.
Widget _targetCard(bool land) {
  final words = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      _headline(),
      _text(land ? '71 of 80 left' : 'Soldier Troop: 71 of 80 left', size: 13),
      _text('Hits back for 6', size: 13, color: _verdict.color, weight: FontWeight.w600),
    ],
  );
  final attack = _button('Attack', kind: Kind.attack, height: 44);
  final why = _button('Why?', height: 44);
  final close = _iconButton(Icons.close, tip: 'Close preview', size: 36, color: HudStyle.muted);
  return HudPanel(
    key: _cardKey,
    padding: const EdgeInsets.fromLTRB(10, 4, 4, 6),
    child: land
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: words),
                  close,
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: attack),
                  const SizedBox(width: 6),
                  why,
                ],
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: words),
                  close,
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: attack),
                  const SizedBox(width: 6),
                  why,
                ],
              ),
            ],
          ),
  );
}

/// The figures, over the bar; the Info button in the bar folds them away again.
Widget _infoPanel(bool land) {
  Widget line(String s, [Color color = HudStyle.text]) => _text(s, size: 13, color: color);
  final first = [
    line('Attack 10 · Defence 8 · Range 1'),
    line('Footman · later Musketeer', HudStyle.muted),
    line('Recruit · XP 0, Veteran at 8', HudStyle.muted),
  ];
  final second = [
    line('Strong: Anti-armour x1.3, Siege x1.3', HudStyle.good),
    line('Weak: Machine gun x0.7, Armour x0.8', HudStyle.bad),
  ];
  Widget column(List<Widget> c) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: c);
  return HudPanel(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    child: land
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: column(first)),
              const SizedBox(width: 12),
              Expanded(child: column(second)),
            ],
          )
        : SizedBox(width: double.infinity, child: column([...first, ...second])),
  );
}

/// My things on the tile, over the bar.
Widget _chips(int selected) {
  Widget chip(int n, Widget icon, String label) => Container(
    constraints: const BoxConstraints(minHeight: 44),
    padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),

    decoration: BoxDecoration(
      color: n == selected ? const Color(0xF0352E1C) : HudStyle.panelSolid,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: n == selected ? HudStyle.gold : HudStyle.rim, width: n == selected ? 1.5 : 1),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 30, height: 30, child: icon),
        const SizedBox(width: 6),
        _text(label, weight: FontWeight.w700),
      ],
    ),
  );
  return Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      chip(0, ModelIcon.building(BuildingType.barracks, size: 30), 'Barracks'),
      chip(1, ModelIcon.unit(UnitType.legionary, size: 30), 'Legionary'),
      chip(2, ModelIcon.unit(UnitType.soldierTroop, size: 30), '3 Soldier Troops'),
    ],
  );
}

/// How many of the troop: two buttons of 44 px and the number between them.
Widget _stepper() => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    _iconButton(Icons.remove_circle_outline, tip: 'One less'),
    _text('3 of 3', weight: FontWeight.w700),
    _iconButton(Icons.add_circle_outline, tip: 'One more', color: HudStyle.muted),
    const SizedBox(width: 6),
  ],
);

/// A build or training tile: picture, name, cost or why not.
Widget _tile(Widget art, String name, {Map<ResourceType, int> cost = const {}, String? note, bool off = false}) =>
    Opacity(
      opacity: off ? 0.55 : 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64, minWidth: 92),
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: HudStyle.rim),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 26, height: 26, child: art),
            _text(name, size: 12.5, weight: FontWeight.w700),
            if (note != null) _text(note, size: 12.5, color: HudStyle.muted),
            if (cost.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final c in cost.entries) ...[
                    ResourceIcon(c.key, size: 14),
                    const SizedBox(width: 1),
                    _text('${c.value}', size: 12.5, color: HudStyle.muted),
                    const SizedBox(width: 4),
                  ],
                ],
              ),
          ],
        ),
      ),
    );

List<Widget> get _buildTiles => [
  _tile(
    ModelIcon.building(BuildingType.defensiveTower, size: 26),
    'Tower',
    cost: const {ResourceType.stone: 60, ResourceType.wood: 30, ResourceType.iron: 20},
  ),
  _tile(
    ModelIcon.building(BuildingType.wall, size: 26),
    'Wall',
    cost: const {ResourceType.stone: 40, ResourceType.wood: 10},
  ),
  _tile(ModelIcon.building(BuildingType.library, size: 26), 'Library', note: 'pick a spot'),
  _tile(ModelIcon.building(BuildingType.university, size: 26), 'University', note: 'pick a spot'),
];

List<Widget> get _trainTiles => [
  _tile(
    ModelIcon.unit(UnitType.archer, size: 26),
    'Archer',
    cost: const {ResourceType.food: 120, ResourceType.iron: 20},
  ),
  _tile(
    ModelIcon.unit(UnitType.soldierTroop, size: 26),
    'Soldier Troop',
    cost: const {ResourceType.food: 100, ResourceType.iron: 30},
  ),
  _tile(ModelIcon.unit(UnitType.rider, size: 26), 'Rider', note: 'needs research', off: true),
];

/// Something that builds or trains. Sideways its tiles and its bar are one line; upright the tiles stand over the bar.
Widget _maker({
  required bool land,
  required Widget picture,
  required String name,
  required List<Widget> tiles,
  required List<Widget> actions,
}) {
  final scroller = SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(children: tiles),
  );
  if (!land) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HudPanel(padding: const EdgeInsets.fromLTRB(8, 6, 2, 6), child: scroller),
        const SizedBox(height: 4),
        _actionBar(picture: picture, name: name, actions: actions),
      ],
    );
  }
  return HudPanel(
    key: _barKey,
    padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
    child: Row(
      children: [
        picture,
        const SizedBox(width: 6),
        SizedBox(width: 74, child: _text(name, size: 13, weight: FontWeight.w800, lines: 1)),
        Expanded(child: scroller),
        ...actions,
        _iconButton(Icons.close, tip: 'Deselect', size: 40),
      ],
    ),
  );
}

List<Widget> flowB(Step step, bool land, bool big) {
  if (step == Step.closed) return const [];
  if (step == Step.pick || step == Step.targets) {
    return [
      Positioned(
        left: land ? 120 : 8,
        right: land ? 120 : 8,
        bottom: 8,
        child: pickBar(step == Step.targets ? 'Tap the enemy to attack' : 'Tap where the Legionary should go'),
      ),
    ];
  }
  Widget picture(Widget icon) => SizedBox(width: 34, height: 34, child: icon);
  final Widget content = switch (step) {
    Step.tile || Step.troop => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _chips(step == Step.tile ? 1 : 2),
        const SizedBox(height: 4),
        if (step == Step.troop && !land) ...[
          HudPanel(
            padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
            child: Row(
              children: [
                Expanded(child: _text('Units', weight: FontWeight.w700)),
                _stepper(),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
        step == Step.tile
            ? _legionaryBar(Step.select, land, big)
            : _actionBar(
                picture: land ? picture(ModelIcon.unit(UnitType.soldierTroop, size: 34)) : null,
                name: 'Soldier Troop',
                actions: [
                  if (land) _stepper(),
                  _barVerdict(short: !land),
                  _barAction(Icons.open_with, 'Move'),
                  _barAction(Icons.flag_outlined, 'Send to'),
                  _barAction(Icons.info_outline, 'Info'),
                ],
              ),
      ],
    ),
    Step.civil => _maker(
      land: land,
      picture: picture(ModelIcon.unit(UnitType.architect, size: 34)),
      name: 'Architect',
      tiles: _buildTiles,
      actions: [
        _barAction(Icons.fort, 'Walls'),
        _barAction(Icons.flag_outlined, 'Send to'),
        _barAction(Icons.expand_more, 'Fold'),
      ],
    ),
    Step.building => _maker(
      land: land,
      picture: picture(ModelIcon.building(BuildingType.barracks, size: 34)),
      name: 'Barracks',
      tiles: _trainTiles,
      actions: [_barAction(Icons.info_outline, 'Info'), _barAction(Icons.expand_more, 'Fold')],
    ),
    _ => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (step == Step.preview) ...[
          Align(
            alignment: land ? Alignment.centerLeft : Alignment.centerRight,
            child: SizedBox(width: land ? 264 : 236, child: _targetCard(land)),
          ),
          const SizedBox(height: 6),
        ],
        if (step == Step.extra) ...[
          // Sideways it ends left of the "Manual" pill.
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(width: land ? 420 : null, child: _infoPanel(land)),
          ),
          const SizedBox(height: 4),
        ],
        if (step == Step.attacked) ...[
          _noteLine('Attacked: 71 of 80 left. No actions left.', icon: Icons.check),
          const SizedBox(height: 4),
        ],
        if (step == Step.waits) ...[
          _noteLine(
            'Waits: enemy Soldier Troop in reach · ~4 turns',
            color: _amber,
            icon: Icons.warning_amber_rounded,
            button: _button('Go anyway', height: 44),
          ),
          const SizedBox(height: 4),
        ],
        _legionaryBar(step, land, big, cardOpen: step == Step.preview, infoOpen: step == Step.extra),
      ],
    ),
  };
  // Sideways the wide lines of builders keep clear of the round buttons at the left and of a phone's notch.
  final side = !land ? 6.0 : (step == Step.civil || step == Step.building ? 104.0 : 120.0);
  return [Positioned(left: side, right: side, bottom: 80, child: content)];
}

// Flow C: one sheet with three stages -----------------------------------------

Widget _verdictChip({required bool open}) => Container(
  constraints: const BoxConstraints(minHeight: 40),
  padding: const EdgeInsets.symmetric(horizontal: 10),
  decoration: BoxDecoration(
    color: _verdict.color.withValues(alpha: 0.14),
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: _verdict.color.withValues(alpha: 0.6)),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(_verdict.icon, size: 18, color: _verdict.color),
      const SizedBox(width: 4),
      _text(_verdict.headline, color: _verdict.color, weight: FontWeight.w800),
      Icon(open ? Icons.expand_more : Icons.expand_less, size: 18, color: _verdict.color),
    ],
  ),
);

/// [stage] 0 small, 1 middle, 2 large.
Widget _sheetC(Step step, int stage, bool land) {
  final waits = step == Step.waits;
  final head = Row(
    children: [
      _portrait(34),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _text('Legionary', size: 14, weight: FontWeight.w800, lines: 1),
            if (waits && stage == 0)
              _text('Waits: enemy near', size: 12, color: _amber, lines: 2)
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: _health(used: step == Step.attacked, width: land ? 70 : 40),
              ),
          ],
        ),
      ),
      if (stage == 0 && !waits && step != Step.attacked) ...[_verdictChip(open: false), const SizedBox(width: 6)],
      if (stage == 0 && waits) ...[_button('Go anyway', height: 40), const SizedBox(width: 4)],
      if (stage == 0 && !waits) _iconButton(Icons.flag_outlined, tip: 'Send to', size: 40),
      _iconButton(stage == 2 ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up, tip: 'Sheet size', size: 40),
      _iconButton(Icons.close, tip: 'Deselect', size: 40),
    ],
  );
  return HudPanel(
    padding: const EdgeInsets.fromLTRB(10, 2, 4, 6),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 3, bottom: 3),
            decoration: BoxDecoration(color: HudStyle.muted, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        head,
        if (stage > 0)
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(right: 6, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (waits) ...[_travel(), const SizedBox(height: 8)],
                  if (step == Step.attacked)
                    _text('Attacked: Soldier Troop has 71 of 80. No actions left.', size: 13, color: HudStyle.muted)
                  else if (land)
                    Row(
                      children: [
                        _headline(),
                        const SizedBox(width: 10),
                        Expanded(child: _verdictLines()),
                      ],
                    )
                  else ...[
                    _headline(),
                    const SizedBox(height: 2),
                    _verdictLines(),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (step != Step.attacked) ...[
                        Expanded(
                          child: _button('Attack', icon: Icons.gps_fixed, kind: Kind.attack),
                        ),
                        const SizedBox(width: 6),
                        _button('Why?'),
                        const SizedBox(width: 6),
                      ],
                      if (!waits) Expanded(child: _button('Send to…', icon: Icons.flag_outlined)),
                    ],
                  ),
                  if (stage == 2) ...[const SizedBox(height: 10), _stats()],
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

List<Widget> flowC(Step step, bool land) {
  if (step == Step.closed) return const [];
  if (step == Step.pick) {
    return [
      Positioned(
        left: land ? 120 : 8,
        right: land ? 120 : 8,
        bottom: 8,
        child: pickBar('Tap where the Legionary should go'),
      ),
    ];
  }
  final stage = switch (step) {
    Step.preview => 1,
    Step.extra => 2,
    _ => 0,
  };
  final left = land ? 120.0 : 6.0;
  return [
    Positioned(
      left: left,
      right: left,
      top: stage == 2 ? (land ? 56 : 150) : null,
      bottom: 80,
      child: Align(alignment: Alignment.bottomCenter, child: _sheetC(step, stage, land)),
    ),
  ];
}

// The pictures ----------------------------------------------------------------

void main() {
  late VideoScene scene;
  setUpAll(() async {
    await loadFonts();
    scene = videoScene();
  });

  const orientations = [('land', true, 1.0), ('port', false, 1.0), ('land13', true, 1.3), ('port13', false, 1.3)];
  const steps = {
    Step.select: '1-select',
    Step.preview: '2-preview',
    Step.attacked: '3-attacked',
    Step.pick: '4-send-to',
    Step.waits: '5-waits',
    Step.closed: '6-closed',
    Step.extra: '7-extra',
    // Only flow B: more kinds of selection.
    Step.tile: '8-tile',
    Step.troop: '9-troop',
    Step.civil: '10-architect',
    Step.building: '11-barracks',
    Step.targets: '12-targets',
  };

  for (final flow in ['a', 'b', 'c']) {
    for (final (name, land, scale) in orientations) {
      testWidgets('flow $flow $name', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;
        try {
          final size = land ? landscape : portrait;
          useSize(tester, size);
          final suffix = scale > 1 ? '13' : '';
          for (final step in steps.entries.where((e) => flow == 'b' || e.key.index <= Step.extra.index)) {
            // Which real picture is behind, and how wide it is.
            var prefix = land ? 'l' : 'p';
            var width = size.width;
            if (flow == 'a' && land && step.key != Step.closed && step.key != Step.pick) {
              prefix = step.key == Step.extra ? 'ltab' : 'lcol';
              width = step.key == Step.extra ? 752 : 552;
            }
            final kind = step.key == Step.pick || step.key == Step.targets ? 'nobar' : 'bar';
            final what = switch (step.key) {
              Step.pick => 'pick',
              Step.targets => 'targets',
              Step.tile || Step.troop => 'multi',
              Step.civil => 'civil',
              Step.building => 'building',
              Step.closed => 'map',
              Step.attacked => 'after',
              Step.waits => 'travel',
              Step.extra when flow == 'a' && !land => 'selected',
              _ => 'selected',
            };
            final file = File('$_plates/$prefix$suffix-$kind-$what.png');
            final places =
                jsonDecode(File('$_plates/$prefix$suffix-$kind.json').readAsStringSync()) as Map<String, dynamic>;
            final bytes = file.readAsBytesSync();
            final image = MemoryImage(bytes);
            GameRng.seed(5);
            _verdict = CombatVerdict.of(
              scene.state,
              GameState.unitById(scene.state.units, unitId)!,
              CombatPreview.of(scene.state, GameState.unitById(scene.state.units, unitId)!).first,
            );
            final children = switch (flow) {
              'a' => flowA(step.key, land),
              'b' => flowB(step.key, land, scale > 1),
              _ => flowC(step.key, land),
            };
            await tester.pumpWidget(
              shootable(
                MaterialApp(
                  key: UniqueKey(),
                  debugShowCheckedModeBanner: false,
                  theme: HudStyle.theme(shotTheme(), screen: size),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: Material(
                    color: const Color(0xFF0B1016),
                    child: DefaultTextStyle(
                      style: const TextStyle(fontFamily: 'Roboto', color: HudStyle.text),
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            width: width,
                            height: size.height,
                            child: Image(image: image, fit: BoxFit.fill),
                          ),
                          ...children,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.runAsync(() => precacheImage(image, tester.element(find.byType(Stack).first)));
            await settle(tester, frames: 4);
            if (flow == 'b' && step.key == Step.preview) {
              // The card never lies on the bar, on the unit or on its target.
              Offset tile(String who) {
                final p = (places['$what-$who'] as List).cast<num>();
                return Offset(p[0].toDouble(), p[1].toDouble());
              }

              final card = tester.getRect(find.byKey(_cardKey));
              expect(card.overlaps(tester.getRect(find.byKey(_barKey))), isFalse);
              for (final who in ['unit', 'enemy']) {
                expect(card.overlaps(Rect.fromCenter(center: tile(who), width: 30, height: 30)), isFalse, reason: who);
              }
              expect(card.top, greaterThanOrEqualTo(56), reason: 'under the top bar');
            }
            await shoot(tester, '$flow-$name-${step.value}', ratio: 2);
          }
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }, skip: !_enabled);
    }
  }
}
