// Mock widgets for the pictures of docs/concept/map_editor (concept only, never part of the app).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/start_backdrop.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';

const mapSize = 48;

/// "Two valleys": two plains split by a mountain range with two passes.
List<String> twoValleys({int w = mapSize, int h = mapSize}) {
  final r = math.Random(3);
  final g = [for (var y = 0; y < h; y++) List.filled(w, '.')];
  void blob(String c, int cx, int cy, int rad, {double fill = .8}) {
    for (var y = cy - rad; y <= cy + rad; y++) {
      for (var x = cx - rad; x <= cx + rad; x++) {
        if (x < 0 || y < 0 || x >= w || y >= h) continue;
        final d = math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy));
        if (d <= rad && r.nextDouble() < fill) g[y][x] = c;
      }
    }
  }

  // Sea round a rough coast.
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final edge = math.min(math.min(x, y), math.min(w - 1 - x, h - 1 - y));
      if (edge < 2 + (math.sin(x * .6) + math.cos(y * .5)).abs()) g[y][x] = '~';
    }
  }
  // The range across the middle, with two passes.
  for (var x = 3; x < w - 3; x++) {
    final y = h ~/ 2 + (math.sin(x * .35) * 3).round();
    final pass = (x > 10 && x < 15) || (x > 33 && x < 38);
    if (pass) continue;
    for (var d = -1; d <= 1; d++) {
      g[y + d][x] = d == 0 && x % 7 == 0 ? 'I' : '^';
    }
  }
  for (final (cx, cy) in [(8, 9), (38, 12), (10, 36), (39, 39), (25, 8), (24, 40)]) {
    blob('f', cx, cy, 4);
  }
  blob('~', 24, 16, 3, fill: 1);
  blob('~', 25, 33, 3, fill: 1);
  g[16][24] = 'h';
  g[33][25] = 'h';
  for (final (x, y) in [(18, 8), (19, 8), (30, 39), (31, 39), (41, 18), (6, 30)]) {
    g[y][x] = 's';
  }
  for (final (x, y) in [(13, 14), (14, 14), (13, 15), (32, 32), (33, 32), (32, 33)]) {
    g[y][x] = 'w';
  }
  for (final (x, y) in [(5, 15), (42, 31)]) {
    g[y][x] = 'I';
  }
  for (final (x, y) in starts) {
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        g[y + dy][x + dx] = '.';
      }
    }
  }
  return [for (final row in g) row.join()];
}

const starts = [(13, 11), (34, 36)];
const islandStarts = [(14, 14), (32, 33)];

const kinds = <(String, String, Color)>[
  ('.', 'Grass', Color(0xFF6FA34C)),
  ('~', 'Water', Color(0xFF2F6F9E)),
  ('^', 'Mountain', Color(0xFF8B8580)),
  ('I', 'Iron', Color(0xFF7A6560)),
  ('f', 'Forest', Color(0xFF2F6B3A)),
  ('s', 'Stone', Color(0xFFA8A08C)),
  ('w', 'Wheat', Color(0xFFD9B44A)),
  ('h', 'Fish', Color(0xFF3B86B5)),
];

/// One tile drawn: a colour and a shape, so kinds differ without colour too.
void paintKind(Canvas c, Rect r, String k) {
  final base = kinds.firstWhere((e) => e.$1 == k).$3;
  c.drawRect(r, Paint()..color = base);
  final s = r.width;
  if (s < 5) return;
  final p = Paint()..style = PaintingStyle.fill;
  Path tri(double cx, double cy, double w, double h) => Path()
    ..moveTo(cx, cy - h / 2)
    ..lineTo(cx - w / 2, cy + h / 2)
    ..lineTo(cx + w / 2, cy + h / 2)
    ..close();
  switch (k) {
    case '~':
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * .07)
        ..color = const Color(0x66FFFFFF);
      c.drawArc(Rect.fromLTWH(r.left + s * .15, r.top + s * .4, s * .35, s * .25), math.pi, math.pi, false, p);
    case '^':
      // two peaks with white caps
      for (final (dx, h, w) in [(-.18, .6, .55), (.16, .8, .62)]) {
        final cx = r.center.dx + s * dx, top = r.bottom - s * .1 - s * h;
        c.drawPath(tri(cx, top + s * h / 2, s * w, s * h), p..color = const Color(0xFF4E4A46));
        c.drawPath(tri(cx, top + s * h * .17, s * w * .34, s * h * .34), p..color = Colors.white);
      }
    case 'I':
      // an ingot bar on rock
      c.drawRect(Rect.fromLTWH(r.left + s * .12, r.top + s * .55, s * .76, s * .3), p..color = const Color(0xFFE8762F));
      c.drawRect(Rect.fromLTWH(r.left + s * .28, r.top + s * .2, s * .44, s * .3), p);
    case 'f':
      c.drawPath(tri(r.center.dx, r.center.dy, s * .65, s * .8), p..color = const Color(0xFF86C276));
    case 's':
      // round boulders
      c.drawCircle(r.center + Offset(-s * .18, s * .12), s * .22, p..color = const Color(0xFF55504A));
      c.drawCircle(r.center + Offset(s * .2, s * .14), s * .18, p);
      c.drawCircle(r.center + Offset(s * .03, -s * .18), s * .17, p);
    case 'w':
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * .1)
        ..color = const Color(0xFF6B5216);
      for (final dx in [-.2, .02, .24]) {
        c.drawLine(r.center + Offset(s * dx, s * .25), r.center + Offset(s * (dx + .06), -s * .25), p);
      }
    case 'h':
      c.drawOval(Rect.fromCenter(center: r.center, width: s * .5, height: s * .3), p..color = const Color(0xFFF3E6B3));
      c.drawPath(
          Path()
            ..moveTo(r.center.dx + s * .2, r.center.dy)
            ..lineTo(r.center.dx + s * .42, r.center.dy - s * .18)
            ..lineTo(r.center.dx + s * .42, r.center.dy + s * .18)
            ..close(),
          p);
  }
}

const startColors = [Color(0xFF5B9BE6), Color(0xFFE08A6F), Color(0xFF8FD48A), Color(0xFFC9A0E8)];

class MapPainter extends CustomPainter {
  MapPainter(this.rows, this.starts, {this.cell, this.offset = Offset.zero, this.grid = true, this.highlight, this.badStart, this.brush, this.selected});
  final int? selected;

  final List<String> rows;
  final List<(int, int)> starts;
  final double? cell;
  final Offset offset; // in tiles
  final bool grid;
  final (int, int)? highlight;
  final int? badStart;
  final (int, int, int)? brush;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF15344F));
    final w = rows.first.length, h = rows.length;
    final s = cell ?? math.min(size.width / w, size.height / h);
    final ox = cell == null ? (size.width - s * w) / 2 : -offset.dx * s;
    final oy = cell == null ? (size.height - s * h) / 2 : -offset.dy * s;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final r = Rect.fromLTWH(ox + x * s, oy + y * s, s + .5, s + .5);
        if (!r.overlaps(Offset.zero & size)) continue;
        paintKind(canvas, r, rows[y][x]);
        if (grid && s >= 16) {
          canvas.drawRect(
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..color = const Color(0x22000000));
        }
      }
    }
    if (brush case (final bx, final by, final n)) {
      canvas.drawRect(
          Rect.fromLTWH(ox + bx * s, oy + by * s, n * s, n * s),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Colors.white);
    }
    for (var i = 0; i < starts.length; i++) {
      final (x, y) = starts[i];
      final c = Offset(ox + (x + .5) * s, oy + (y + .5) * s);
      final rad = math.max(s * .9, 11.0);
      canvas.drawCircle(c, rad + 2, Paint()..color = badStart == i ? HudStyle.bad : Colors.black87);
      canvas.drawCircle(c, rad - (badStart == i ? 2 : 0), Paint()..color = startColors[i]);
      final t = TextPainter(
          text: TextSpan(text: '${i + 1}', style: TextStyle(fontFamily: 'Roboto', color: Colors.black, fontWeight: FontWeight.w800, fontSize: rad * 1.1)),
          textDirection: TextDirection.ltr)
        ..layout();
      t.paint(canvas, c - Offset(t.width / 2, t.height / 2));
      if (i == 0) {
        final you = TextPainter(
            text: const TextSpan(text: ' You ', style: TextStyle(fontFamily: 'Roboto', color: Colors.white, backgroundColor: Colors.black87, fontWeight: FontWeight.w700, fontSize: 12)),
            textDirection: TextDirection.ltr)
          ..layout();
        you.paint(canvas, c + Offset(-you.width / 2, rad + 3));
      }
      if (selected == i) {
        canvas.drawCircle(c, rad + 7, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(MapPainter old) => true;
}

Widget themed(Widget child) => Builder(builder: (context) => Theme(data: HudStyle.theme(Theme.of(context)), child: child));

Widget frame(Widget child) => themed(Scaffold(backgroundColor: const Color(0xFF101826), body: child));

Widget backdrop(Widget child) => frame(Stack(fit: StackFit.expand, children: [
      const Positioned.fill(child: StartBackdrop()),
      Positioned.fill(child: Container(color: const Color(0x99080C13))),
      SafeArea(child: child),
    ]));

Widget head(String title, {List<Widget> actions = const [], String? sub}) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Row(children: [
        OutlinedButton(onPressed: () {}, style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 10)), child: const Icon(Icons.arrow_back)),
        const SizedBox(width: 8),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: HudStyle.gold)),
          if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
        ])),
        ...actions,
      ]),
    );

Widget iconBtn(IconData i, {bool on = true}) => IconButton(
    onPressed: on ? () {} : null,
    style: IconButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: HudStyle.text),
    icon: Icon(i));

Widget primary(String label, {IconData? icon, bool on = true}) => FilledButton(
    onPressed: on ? () {} : null,
    style: FilledButton.styleFrom(minimumSize: const Size(72, 48), padding: const EdgeInsets.symmetric(horizontal: 16)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 6)],
      Text(label, style: const TextStyle(fontSize: 16)),
    ]));

Widget secondary(String label, {IconData? icon}) => ElevatedButton(
    onPressed: () {},
    style: ElevatedButton.styleFrom(minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 6)],
      Text(label, style: const TextStyle(fontSize: 14)),
    ]));

/// A tool of the palette: a tile picture (or an icon) with its word.
Widget tool(String label, {String? kind, IconData? icon, bool selected = false}) => Builder(builder: (context) => Container(
      width: 62,
      height: MediaQuery.sizeOf(context).height < 360 ? 54 : 62,
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: selected ? const Color(0x55E3C27E) : const Color(0x22FFFFFF),
        border: Border.all(color: selected ? HudStyle.gold : HudStyle.rim, width: selected ? 2 : 1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (kind != null) SizedBox(width: 28, height: 28, child: CustomPaint(painter: _Swatch(kind))) else Icon(icon, size: 26, color: HudStyle.text),
        const SizedBox(height: 3),
        Text(label, maxLines: 1, style: const TextStyle(fontSize: 12, color: HudStyle.text)),
      ]),
    ));

class _Swatch extends CustomPainter {
  _Swatch(this.k);
  final String k;
  @override
  void paint(Canvas c, Size s) => paintKind(c, Offset.zero & s, k);
  @override
  bool shouldRepaint(_Swatch old) => false;
}

List<Widget> paletteTools(String selected) => [
      for (final k in kinds) tool(k.$2, kind: k.$1, selected: selected == k.$2),
      tool('Fill', icon: Icons.format_color_fill),
      tool('Mirror', icon: Icons.flip),
    ];

Widget segment(List<String> labels, int on, {double h = 48}) => Container(
      height: h,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(border: Border.all(color: HudStyle.rim), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < labels.length; i++)
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: i == on ? HudStyle.gold : null, borderRadius: BorderRadius.circular(7)),
            child: Text(labels[i], style: TextStyle(fontSize: 14, color: i == on ? const Color(0xFF241A08) : HudStyle.text)),
          ),
      ]),
    );

Widget toolOptions({bool paint = true, int brush = 1}) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        segment(['Paint', 'Move'], paint ? 0 : 1),
        const SizedBox(width: 8),
        segment(['1', '3', '5'], brush),
      ]),
    );

Widget issue(bool error, String text) => Container(
      constraints: const BoxConstraints(minHeight: 48),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(border: Border.all(color: error ? HudStyle.bad : HudStyle.gold), borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Icon(error ? Icons.cancel : Icons.warning_amber, color: error ? HudStyle.bad : HudStyle.gold),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        const Icon(Icons.chevron_right, color: HudStyle.muted),
      ]),
    );

Widget sheet(List<Widget> children) => Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(color: HudStyle.panelSolid, borderRadius: BorderRadius.vertical(top: Radius.circular(16)), border: Border(top: BorderSide(color: HudStyle.rim))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );

/// ---------------- Flow 1: paint ----------------

class PaintEditor extends StatelessWidget {
  const PaintEditor({super.key, required this.rows, this.error = false, this.selected = 'Forest'});
  final List<String> rows;
  final bool error;
  final String selected;

  @override
  Widget build(BuildContext context) {
    final land = MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    // The error picture also has no iron within 15 tiles of start 1.
    final rowsShown = error ? _noIronNear(_cutOff(rows), starts[0]) : rows;
    final badStarts = error ? [starts[0], (34, 36)] : starts;
    final canvas = CustomPaint(
      painter: MapPainter(rowsShown, badStarts, cell: error ? null : 17, offset: land ? const Offset(0, 6) : const Offset(8, 4), badStart: error ? 1 : null, brush: error ? null : (20, 20, 3)),
      size: Size.infinite,
    );
    final title = head('Two valleys ✎', sub: '48 × 48 · saved', actions: [iconBtn(Icons.undo), iconBtn(Icons.redo, on: false), primary('Done')]);
    final checkSheet = sheet([
      const Text('2 problems', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      issue(true, 'Start 2 cannot be reached from Start 1.'),
      issue(false, 'No iron near Start 1.'),
      const SizedBox(height: 10),
      Row(children: [Expanded(child: secondary('Keep as draft')), const SizedBox(width: 8), Expanded(child: primary('Use map', on: false))]),
    ]);
    if (land) {
      return frame(SafeArea(
          child: Row(children: [
        Expanded(
            child: Stack(children: [
          Positioned.fill(child: canvas),
          Positioned(left: 8, top: 8, child: Container(decoration: HudStyle.box(), padding: const EdgeInsets.all(4), child: segment(['Paint', 'Move'], 0))),
          Positioned(left: 8, bottom: 8, child: Container(decoration: HudStyle.box(), padding: const EdgeInsets.all(4), child: segment(['1', '3', '5'], 1))),
        ])),
        Container(
            width: 272,
            color: HudStyle.panelSolid,
            child: Column(children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
                  child: Row(children: [iconBtn(Icons.arrow_back), iconBtn(Icons.undo), iconBtn(Icons.redo, on: false), const Spacer(), primary('Done')])),
              const Text('Two valleys ✎', style: TextStyle(color: HudStyle.gold, fontSize: 15)),
              Expanded(
                  child: error
                      ? SingleChildScrollView(
                          child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(children: [issue(true, 'Start 2 cannot be reached from Start 1.'), issue(false, 'No iron near Start 1.')]),
                        ))
                      : SingleChildScrollView(child: Wrap(alignment: WrapAlignment.center, children: [tool('Start', icon: Icons.flag), ...paletteTools(selected)]))),
            ])),
      ])));
    }
    return frame(SafeArea(
        child: Column(children: [
      title,
      Expanded(child: canvas),
      if (error)
        checkSheet
      else
        sheet([
          toolOptions(),
          const SizedBox(height: 6),
          pinnedPalette(selected),
        ]),
    ])));
  }
}

List<String> _noIronNear(List<String> rows, (int, int) at) => [
      for (var y = 0; y < rows.length; y++)
        [for (var x = 0; x < rows[y].length; x++) rows[y][x] == 'I' && (x - at.$1).abs() + (y - at.$2).abs() <= 15 ? '^' : rows[y][x]].join()
    ];

/// The range closed: no way from start 1 to start 2.
List<String> _cutOff(List<String> rows) {
  final g = [for (final r in rows) r.split('')];
  for (var x = 0; x < mapSize; x++) {
    final y = mapSize ~/ 2 + (math.sin(x * .35) * 3).round();
    for (var d = -1; d <= 1; d++) {
      if (g[y + d][x] == '.' || g[y + d][x] == 'I') g[y + d][x] = '^';
    }
  }
  return [for (final r in g) r.join()];
}

Widget thumb(List<String> rows, List<(int, int)> s, double size) =>
    ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: size, height: size, child: CustomPaint(painter: MapPainter(rows, s, grid: false))));

class MyMaps extends StatelessWidget {
  const MyMaps({super.key, required this.rows});
  final List<String> rows;

  Widget card(String name, String info, List<String> r, {bool draft = false}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: HudStyle.box(),
        child: Column(children: [
          Row(children: [
            thumb(r, starts, 76),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontSize: 18, color: HudStyle.gold, fontWeight: FontWeight.w600)),
              Text(info, style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
              if (draft) const Text('Draft: 1 problem', style: TextStyle(fontSize: 13, color: HudStyle.bad)),
            ])),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: primary('Choose', on: !draft)),
            const SizedBox(width: 8),
            secondary('Edit', icon: Icons.edit),
            const SizedBox(width: 8),
            secondary('More', icon: Icons.more_horiz),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) => backdrop(Column(children: [
        head('My maps'),
        Expanded(
            child: ListView(padding: const EdgeInsets.all(12), children: [
          SizedBox(width: double.infinity, child: primary('New map', icon: Icons.add)),
          const SizedBox(height: 12),
          card('Two valleys', '48 × 48 · 2 starts · today', rows),
          card('Lake duel', '64 × 64 · 2 starts · yesterday', lakes()),
          card('Pass fort', '48 × 48 · 3 starts · Monday', _cutOff(rows), draft: true),
        ])),
      ]));
}

List<String> lakes() {
  final g = [for (var y = 0; y < mapSize; y++) List.filled(mapSize, '.')];
  for (var y = 0; y < mapSize; y++) {
    for (var x = 0; x < mapSize; x++) {
      final v = math.sin(x * .28) * math.cos(y * .23) + math.sin((x + y) * .11);
      if (v > 1.05) g[y][x] = '~';
      if (v < -1.1) g[y][x] = 'f';
      if (math.min(math.min(x, y), math.min(mapSize - 1 - x, mapSize - 1 - y)) < 2) g[y][x] = '~';
    }
  }
  return [for (final r in g) r.join()];
}

List<String> island({double water = 0}) {
  final g = [for (var y = 0; y < mapSize; y++) List.filled(mapSize, '~')];
  for (var y = 0; y < mapSize; y++) {
    for (var x = 0; x < mapSize; x++) {
      final d = math.sqrt(math.pow(x - 23.5, 2) + math.pow(y - 23.5, 2)) + math.sin(x * .5) * 2 + math.cos(y * .4) * 2.5;
      if (d < 22) g[y][x] = '.';
      if (d < 22 && math.sin(x * .5 + 1) * math.cos(y * .42) > .55) g[y][x] = 'f';
      if (d < 7 && math.sin(x * .9) * math.cos(y * .9) > .2) g[y][x] = '^';
      if (d < 7 && (x * 7 + y * 3) % 23 == 0) g[y][x] = 'I';
      if (d < 18 && (x * 5 + y * 11) % 61 == 0) g[y][x] = 's';
      if (d < 18 && (x * 13 + y * 7) % 53 == 0) g[y][x] = 'w';
    }
  }
  // What the generator does for every start: free grass round it, and wood, stone, wheat and iron near by.
  for (final (x, y) in islandStarts) {
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        g[y + dy][x + dx] = '.';
      }
    }
    g[y - 2][x - 3] = 'f';
    g[y - 3][x + 1] = 's';
    g[y + 3][x - 1] = 'w';
    g[y + 2][x + 3] = 'I';
  }
  return [for (final r in g) r.join()];
}

class NewMapDialog extends StatelessWidget {
  const NewMapDialog({super.key, required this.rows});
  final List<String> rows;

  Widget tpl(String name, Widget pic, bool on) => Container(
        width: 100,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(border: Border.all(color: on ? HudStyle.gold : HudStyle.rim, width: on ? 2 : 1), borderRadius: BorderRadius.circular(10)),
        child: Column(children: [pic, const SizedBox(height: 4), Text(name, style: const TextStyle(fontSize: 13))]),
      );

  @override
  Widget build(BuildContext context) => backdrop(Column(children: [
        head('New map'),
        Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('SIZE', style: TextStyle(fontSize: 13, color: HudStyle.muted)),
          const SizedBox(height: 6),
          Align(alignment: Alignment.centerLeft, child: segment(['Small 48', 'Medium 64', 'Large 96'], 0)),
          const SizedBox(height: 18),
          const Text('START FROM', style: TextStyle(fontSize: 13, color: HudStyle.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 10, runSpacing: 10, children: [
            tpl('Two valleys', thumb(rows, starts, 84), true),
            tpl('Lakes', thumb(lakes(), starts, 84), false),
            tpl('Island', thumb(island(), starts, 84), false),
            tpl('Empty grass', thumb([for (var i = 0; i < mapSize; i++) '.' * mapSize], starts, 84), false),
          ]),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, child: primary('Create map')),
        ])),
      ]));
}

/// ---------------- Flow 2: shape ----------------

class ShapeScreen extends StatelessWidget {
  const ShapeScreen({super.key});

  Widget slider(String name, String value, double v) => Row(children: [
        SizedBox(width: 82, child: Text(name, style: const TextStyle(fontSize: 14))),
        Expanded(child: SliderTheme(data: const SliderThemeData(trackHeight: 4), child: Slider(value: v, onChanged: (_) {}))),
        SizedBox(width: 56, child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, color: HudStyle.muted))),
      ]);

  @override
  Widget build(BuildContext context) {
    final land = MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final shapes = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (n, r) in [('Island', island()), ('Lakes', lakes()), ('Two valleys', twoValleys()), ('Plains', [for (var i = 0; i < mapSize; i++) '.' * mapSize])])
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(border: Border.all(color: n == 'Island' ? HudStyle.gold : HudStyle.rim, width: n == 'Island' ? 2 : 1), borderRadius: BorderRadius.circular(10)),
              child: Column(children: [thumb(r, const [], 58), const SizedBox(height: 3), Text(n, style: const TextStyle(fontSize: 12))]),
            ),
        ]));
    final controls = <Widget>[
      segment(['Small 48', 'Medium 64', 'Large 96'], 0),
      const SizedBox(height: 8),
      shapes,
      const SizedBox(height: 6),
      slider('Water', 'some', .35),
      slider('Forest', 'much', .7),
      slider('Mountains', 'few', .2),
      const SizedBox(height: 6),
      Row(children: [Expanded(child: secondary('Shuffle', icon: Icons.casino)), const SizedBox(width: 8), Expanded(child: primary('Next: starts'))]),
    ];
    final preview = CustomPaint(painter: MapPainter(island(), const [], grid: false), size: Size.infinite);
    if (land) {
      return frame(SafeArea(
          child: Row(children: [
        Expanded(child: preview),
        Container(width: 360, color: HudStyle.panelSolid, child: Column(children: [head('Shape'), Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(8), child: Column(children: controls)))])),
      ])));
    }
    return frame(SafeArea(
        child: Column(children: [
      head('Shape your map', sub: 'Step 1 of 2 · 48 × 48', actions: [iconBtn(Icons.undo)]),
      Expanded(child: preview),
      sheet(controls),
    ])));
  }
}

class PlaceStarts extends StatelessWidget {
  const PlaceStarts({super.key, this.error = false});
  final bool error;

  @override
  Widget build(BuildContext context) {
    final s = error ? const [(16, 14), (20, 16)] : islandStarts;
    final land = MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final preview = CustomPaint(painter: MapPainter(island(), s, grid: false, badStart: error ? 1 : null, selected: 1), size: Size.infinite);
    final controls = <Widget>[
      if (error) issue(true, 'Start 2 is too close to Start 1. Keep at least 10 tiles between starts.') else const Text('Start 2 selected. Tap its new place.', style: TextStyle(fontSize: 14)),
      const SizedBox(height: 8),
      Row(children: [
        const Text('Start places', style: TextStyle(fontSize: 15)),
        const Spacer(),
        iconBtn(Icons.remove, on: false),
        const Text('2', style: TextStyle(fontSize: 22)),
        iconBtn(Icons.add),
      ]),
      Row(children: [Expanded(child: secondary('Touch up', icon: Icons.brush)), const SizedBox(width: 8), Expanded(child: primary('Use map', on: !error))]),
    ];
    if (land) {
      return frame(SafeArea(
          child: Row(children: [
        Expanded(child: preview),
        Container(width: 340, color: HudStyle.panelSolid, child: Column(children: [head('Starts'), Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(8), child: Column(children: controls)))])),
      ])));
    }
    return frame(SafeArea(
        child: Column(children: [
      head('Set the starts', sub: 'Step 2 of 2 · Island', actions: [iconBtn(Icons.undo), iconBtn(Icons.redo, on: false)]),
      Expanded(child: preview),
      sheet(controls),
    ])));
  }
}

class TouchUp extends StatelessWidget {
  const TouchUp({super.key});
  @override
  Widget build(BuildContext context) {
    final rows = island();
    return frame(SafeArea(
        child: Column(children: [
      head('Touch up', sub: 'Optional · stamps', actions: [iconBtn(Icons.undo), iconBtn(Icons.redo, on: false), primary('Done')]),
      Expanded(child: CustomPaint(painter: MapPainter(rows, islandStarts, cell: 17, offset: const Offset(12, 10), brush: (21, 24, 3)), size: Size.infinite)),
      sheet([
        const Text('Tap the map to set a stamp', style: TextStyle(fontSize: 14, color: HudStyle.muted)),
        const SizedBox(height: 6),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              tool('Forest', kind: 'f', selected: true),
              tool('Lake', kind: '~'),
              tool('Range', kind: '^'),
              tool('Iron', kind: 'I'),
              tool('Stone', kind: 's'),
              tool('Wheat', kind: 'w'),
              tool('Fish', kind: 'h'),
              tool('Erase', icon: Icons.cleaning_services),
            ])),
      ]),
    ])));
  }
}

/// ---------------- Flow 3: in the 3D view ----------------

class WorldEditor extends StatelessWidget {
  const WorldEditor({super.key, required this.state, this.error = false, this.selected = 'Forest', this.controller});
  final GameMapController? controller;
  final GameState state;
  final bool error;
  final String selected;

  @override
  Widget build(BuildContext context) {
    final land = MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final map = GameMap3D(
      controller: controller,
      showPosition: false,
      map: state.map,
      units: state.units,
      buildings: const [],
      cameraPosition: state.cameraPosition,
      validMovePositions: const [],
      mines: const [],
      onTileTap: (_) {},
      onUnitTap: (_) {},
      onBuildingTap: (_) {},
      selectedTilePosition: error ? null : Position(x: state.cameraPosition.x + 2, y: state.cameraPosition.y + 1),
      controlsInsets: EdgeInsets.only(top: land ? 8 : 130, bottom: land ? 8 : 190, right: land ? 300 : 0),
    );
    Widget title() => const Expanded(child: Text('My map ✎', overflow: TextOverflow.ellipsis, style: TextStyle(color: HudStyle.gold, fontSize: 17)));
    final done = primary('Done', on: !error);
    final history = [iconBtn(Icons.undo), iconBtn(Icons.redo, on: false), secondary('Test', icon: Icons.play_arrow)];
    final bar = Container(
      decoration: HudStyle.box(),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: land
          ? Row(children: [iconBtn(Icons.arrow_back), title(), ...history, const SizedBox(width: 6), done])
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [iconBtn(Icons.arrow_back), title(), done]),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: history),
            ]),
    );
    final bottom = error
        ? sheet([
            const Text('1 problem · cannot test or use yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            issue(true, 'Start 2 is on water. Tap to jump there.'),
          ])
        : sheet([
            SizedBox(width: double.infinity, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(children: [segment(['Paint', 'Move'], 0), const SizedBox(width: 8), segment(['1', '3', '5'], 0), const SizedBox(width: 8), secondary('Check', icon: Icons.checklist)]))),
            const SizedBox(height: 6),
            pinnedPalette(selected),
          ]);
    if (land) {
      return frame(Stack(children: [
        Positioned.fill(child: map),
        const Align(alignment: Alignment(0, -.25), child: _Badge('1')),
        Positioned(left: 47, top: 6, width: 440, child: bar),
        Positioned(
            right: 47,
            top: 6,
            bottom: 24,
            width: 274,
            child: Container(
                decoration: HudStyle.box(color: HudStyle.panelSolid),
                padding: const EdgeInsets.all(4),
                child: error
                    ? Column(children: [issue(true, 'Start 2 is on water.')])
                    : Column(children: [
                        segment(['Paint', 'Move'], 0, h: 40),
                        const SizedBox(height: 4),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [segment(['1', '3', '5'], 0, h: 40), secondary('Check')]),
                        Expanded(child: SingleChildScrollView(child: Wrap(alignment: WrapAlignment.center, children: [tool('Start', icon: Icons.flag), ...paletteTools(selected)]))),
                      ]))),
      ]));
    }
    return frame(Stack(children: [
      Positioned.fill(child: map),
      const Align(alignment: Alignment(0, -.13), child: _Badge('1')),
      Positioned(left: 8, right: 8, top: 52, child: bar),
      Positioned(left: 0, right: 0, bottom: 0, child: Padding(padding: const EdgeInsets.only(bottom: 34), child: bottom)),
    ]));
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.n);
  final String n;
  @override
  Widget build(BuildContext context) => Container(
      width: 28, height: 28, alignment: Alignment.center,
      decoration: BoxDecoration(color: startColors[0], shape: BoxShape.circle, border: Border.all(color: Colors.black87, width: 2)),
      child: Text(n, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 15)));
}

Widget pinnedPalette(String selected) => SizedBox(
    height: 70,
    child: Row(children: [
      tool('Start', icon: Icons.flag, selected: selected == 'Start'),
      const SizedBox(width: 4),
      Expanded(
          child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(colors: [Colors.white, Colors.white, Colors.transparent], stops: [0, .88, 1]).createShader(r),
              blendMode: BlendMode.dstIn,
              child: ListView(scrollDirection: Axis.horizontal, children: paletteTools(selected)))),
    ]));

class TouchUpBack extends StatelessWidget {
  const TouchUpBack({super.key});
  @override
  Widget build(BuildContext context) => Stack(children: [
        const TouchUp(),
        Positioned.fill(child: Container(color: const Color(0x99000000))),
        Center(
            child: themed(Material(
                color: Colors.transparent,
                child: Container(
                  width: 320,
                  padding: const EdgeInsets.all(16),
                  decoration: HudStyle.box(color: HudStyle.panelSolid),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Go back to Shape?', style: TextStyle(fontSize: 18, color: HudStyle.gold)),
                    const SizedBox(height: 8),
                    const Text('Your stamps are lost if the shape changes.', style: TextStyle(fontSize: 14, color: HudStyle.text)),
                    const SizedBox(height: 12),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [secondary('Stay'), const SizedBox(width: 8), primary('Go back')]),
                  ]),
                )))),
      ]);
}

/// ---- the owner's additions: endless world, export and import ----
Widget endlessRow(bool on) => Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      constraints: const BoxConstraints(minHeight: 56),
      decoration: HudStyle.box(),
      child: Row(children: [
        const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Endless world', style: TextStyle(fontSize: 15, color: HudStyle.text)),
          Text('The land goes on beyond your map.', style: TextStyle(fontSize: 13, color: HudStyle.muted)),
        ])),
        Switch(value: on, onChanged: (_) {}),
      ]),
    );

class MyMapsIo extends StatelessWidget {
  const MyMapsIo({super.key, required this.rows, this.menu = false});
  final List<String> rows;
  final bool menu;
  @override
  Widget build(BuildContext context) => Stack(children: [
        backdrop(Column(children: [
          head('My maps'),
          Expanded(
              child: ListView(padding: const EdgeInsets.all(12), children: [
            Row(children: [
              Expanded(child: primary('New map', icon: Icons.add)),
              const SizedBox(width: 8),
              secondary('Import', icon: Icons.download),
            ]),
            const SizedBox(height: 12),
            MyMaps(rows: rows).card('Two valleys', '48 × 48 · 2 starts · today', rows),
            MyMaps(rows: rows).card('Lake duel', '64 × 64 · 2 starts · yesterday', lakes()),
          ])),
        ])),
        if (menu) ...[
          Positioned.fill(child: Container(color: const Color(0x99000000))),
          Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: themed(Material(
                  color: Colors.transparent,
                  child: sheet([
                    const Text('Two valleys', style: TextStyle(fontSize: 17, color: HudStyle.gold)),
                    const SizedBox(height: 8),
                    secondary('Export', icon: Icons.upload),
                    const SizedBox(height: 8),
                    secondary('Rename', icon: Icons.edit),
                    const SizedBox(height: 8),
                    secondary('Copy', icon: Icons.copy),
                    const SizedBox(height: 16),
                    secondary('Delete', icon: Icons.delete_outline),
                    const SizedBox(height: 34),
                  ])))),
        ],
      ]);
}

Widget _codeBox(String text, {int lines = 8}) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: const Color(0x33000000), border: Border.all(color: HudStyle.rim), borderRadius: BorderRadius.circular(8)),
      child: Text(text, maxLines: lines, overflow: TextOverflow.fade, style: const TextStyle(fontSize: 12, color: HudStyle.muted, fontFamily: 'DejaVuSans')),
    );

const _sample = '{"v":1,"name":"Two valleys","w":48,"h":48,"rows":["~~~~~~~~~~~~~~~~","~~....ff....^^..","~.....ffI...^^..","~...w......s....","~..........^^...","~.....hh....ff.."],"starts":[[-11,-13],[10,12]]}';

class MapTextDialog extends StatelessWidget {
  const MapTextDialog({super.key, required this.rows, this.import = false, this.error = false});
  final List<String> rows;
  final bool import, error;
  @override
  Widget build(BuildContext context) => Stack(children: [
        MyMapsIo(rows: rows),
        Positioned.fill(child: Container(color: const Color(0xAA000000))),
        Center(
            child: themed(Material(
                color: Colors.transparent,
                child: Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(14),
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: HudStyle.box(color: HudStyle.panelSolid),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(import ? 'Import a map' : 'Export "Two valleys"', style: const TextStyle(fontSize: 18, color: HudStyle.gold)),
                    const SizedBox(height: 6),
                    Text(import ? 'Paste the text of a map.' : 'Send this text to a friend. They import it under My maps.', style: const TextStyle(fontSize: 14, color: HudStyle.text)),
                    const SizedBox(height: 8),
                    _codeBox(error ? 'Hello, this is my map: {"v":1,"name":"Two val' : (import ? 'Paste here' : _sample), lines: MediaQuery.sizeOf(context).height < 500 ? 3 : 8),
                    if (error) issue(true, 'This is not a complete map text. Copy all of it and paste again.'),
                    const SizedBox(height: 12),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      secondary(import ? 'Cancel' : 'Close'),
                      const SizedBox(width: 8),
                      if (import) ...[secondary('Paste', icon: Icons.paste), const SizedBox(width: 8), primary('Import', on: !error)] else primary('Copy text', icon: Icons.copy),
                    ]),
                  ]),
                )))),
      ]);
}
