import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../services/autopilot/city_template.dart';
import '../../widgets/map_controller.dart';
import '../camera/iso_camera.dart';
import '../render/building_eras.dart';
import '../render/city_zones.dart';
import '../widgets/game_map_3d.dart';
import '../widgets/map_still.dart';
import 'hud_style.dart';

/// The colour a template line is marked with, on the map and in the list.
Color templateColor(TemplateStatus status) => switch (status) {
      TemplateStatus.stands => HudStyle.good,
      TemplateStatus.next => HudStyle.gold,
      TemplateStatus.inPlan => HudStyle.own,
      TemplateStatus.waits => const Color(0xFFFF9F5A),
    };

IconData templateIcon(TemplateStatus status) => switch (status) {
      TemplateStatus.stands => Icons.check,
      TemplateStatus.next => Icons.add,
      TemplateStatus.inPlan => Icons.person,
      TemplateStatus.waits => Icons.hourglass_bottom,
    };

/// The city as it would look with the lines of a template, on the real map of
/// the game. A picture: it takes no taps. Own buildings only, so nothing of
/// what the fog hides shows.
class CityTemplateMap extends StatefulWidget {
  final GameState state;
  final String cityId;
  final List<TemplateLine> lines;

  const CityTemplateMap({super.key, required this.state, required this.cityId, required this.lines});

  @override
  State<CityTemplateMap> createState() => _CityTemplateMapState();
}

class _CityTemplateMapState extends State<CityTemplateMap> {
  final GameMapController _controller = GameMapController();
  final GlobalKey _box = GlobalKey();

  /// Tile to the middle of the tile on this widget, once the map is laid out.
  Map<Position, Offset> _places = const {};

  /// The screen vectors of one step in x and in y (for the tile outlines).
  Offset _stepX = Offset.zero, _stepY = Offset.zero;

  CityCenter? get _city => CityArea.of(widget.state).cities.where((c) => c.id == widget.cityId).firstOrNull;

  /// The tiles the picture must show.
  List<Position> get _shown => [
        if (_city != null) _city!.position,
        for (final l in widget.lines)
          if (l.site != null) l.site!,
      ];

  (double, double, double, double) get _bounds {
    var left = double.infinity, top = double.infinity, right = -double.infinity, bottom = -double.infinity;
    for (final p in _shown) {
      final o = IsoProjection.toBase(p.x + 0.5, p.y + 0.5);
      left = math.min(left, o.dx);
      right = math.max(right, o.dx);
      top = math.min(top, o.dy);
      bottom = math.max(bottom, o.dy);
    }
    return (left, top, right, bottom);
  }

  Position get _middle {
    final (l, t, r, b) = _bounds;
    final (x, y) = IsoProjection.toWorld(Offset((l + r) / 2, (t + b) / 2));
    return Position(x: x.floor(), y: y.floor());
  }

  void _frame(Size size) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final (l, t, r, b) = _bounds;
      // Room for the outer tiles, the roofs and the badges.
      final zoom = math.min(size.width / (r - l + 150), size.height / (b - t + 110)).clamp(0.6, 2.2);
      _controller.setZoom?.call(zoom / IsoCamera.fromControllerZoomFactor);
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    });
  }

  void _measure() {
    final box = _box.currentContext?.findRenderObject();
    final screen = _controller.screenOf;
    if (!mounted || box is! RenderBox || screen == null) return;
    Offset? at(Position p) {
      final o = screen(p);
      return o == null ? null : box.globalToLocal(o);
    }

    final places = <Position, Offset>{
      for (final p in _shown)
        if (at(p) != null) p: at(p)!,
      for (final b in widget.state.buildings)
        if (b.ownerID == widget.state.currentPlayerId && at(b.position) != null) b.position: at(b.position)!,
    };
    final c = _city?.position;
    setState(() {
      _places = places;
      if (c != null) {
        final zero = at(c), x = at(Position(x: c.x + 1, y: c.y)), y = at(Position(x: c.x, y: c.y + 1));
        if (zero != null && x != null && y != null) {
          _stepX = x - zero;
          _stepY = y - zero;
        }
      }
    });
  }

  Size? _framed;

  @override
  void didUpdateWidget(CityTemplateMap old) {
    super.didUpdateWidget(old);
    _framed = null;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final me = state.currentPlayerId;
    final city = _city;
    if (city == null) return const SizedBox.shrink();
    final buildings = <Building>[
      for (final b in state.buildings)
        if (b.ownerID == me) b,
      for (final l in widget.lines)
        if (l.isNew) previewBuilding(l, me),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (_framed != size) {
        _framed = size;
        _frame(size);
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(HudStyle.radius),
        child: IgnorePointer(
          child: Stack(key: _box, fit: StackFit.expand, children: [
            // The map's own controls have no use in a picture.
            MapStill(
              still: true,
              child: GameMap3D(
                key: ValueKey('templateMap-${widget.cityId}-${_middle.x}-${_middle.y}'),
                controller: _controller,
                map: state.map,
                units: const [],
                buildings: buildings,
                cameraPosition: _middle,
                onTileTap: (_) {},
                onUnitTap: (_) {},
                onBuildingTap: (_) {},
                cityZones: CityZoneView(own: {...CityArea.of(state).coreOf(city.id)}),
                territoryOn: false,
                showPosition: false,
                controlsInsets: const EdgeInsets.all(4000),
                eras: BuildingEras.of(state),
              ),
            ),
            CustomPaint(painter: _MarkPainter(widget.lines, _places, _stepX, _stepY)),
          ]),
        ),
      );
    });
  }
}

/// A building of a template line as the map draws it. Made with an id of its
/// own, never through [Building.create]: a preview must not draw ids from the
/// game's random stream.
Building previewBuilding(TemplateLine line, String owner) {
  final id = 'template-${line.number}';
  final at = line.site!;
  return switch (line.type) {
    BuildingType.library => Library(id: id, position: at, ownerID: owner),
    BuildingType.university => University(id: id, position: at, ownerID: owner),
    BuildingType.mill => Mill(id: id, position: at, ownerID: owner),
    BuildingType.sawmill => Sawmill(id: id, position: at, ownerID: owner),
    BuildingType.masonsLodge => MasonsLodge(id: id, position: at, ownerID: owner),
    BuildingType.market => Market(id: id, position: at, ownerID: owner),
    BuildingType.barracks => Barracks(id: id, position: at, ownerID: owner),
    BuildingType.defensiveTower =>
      DefensiveTower(id: id, position: at, ownerID: owner, baseAttackValue: TowerBalance.baseAttack),
    BuildingType.flakTower => FlakTower(id: id, position: at, ownerID: owner),
    BuildingType.fortress => Fortress(id: id, position: at, ownerID: owner),
    BuildingType.harbour => Harbour(id: id, position: at, ownerID: owner),
    _ => CityBuilding(id: id, type: line.type, position: at, ownerID: owner),
  };
}

/// The marks over the map: the tile of every line in the colour of its state
/// with its number, and a line between the buildings that give a bonus.
class _MarkPainter extends CustomPainter {
  final List<TemplateLine> lines;
  final Map<Position, Offset> places;
  final Offset stepX, stepY;

  const _MarkPainter(this.lines, this.places, this.stepX, this.stepY);

  static const _bonusColor = Color(0xFF6FE3FF);

  @override
  void paint(Canvas canvas, Size size) {
    for (final l in lines) {
      final at = places[l.site];
      if (at == null) continue;
      final path = Path()
        ..addPolygon([
          at - stepX / 2 - stepY / 2,
          at + stepX / 2 - stepY / 2,
          at + stepX / 2 + stepY / 2,
          at - stepX / 2 + stepY / 2,
        ], true);
      final color = templateColor(l.status);
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.12));
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = l.status == TemplateStatus.stands ? 1.5 : 2.5);
    }
    // Bonuses: from the building that gets one to the neighbours that give it.
    for (final l in lines) {
      final from = places[l.site];
      if (from == null) continue;
      for (final bonus in l.bonuses) {
        final partners = switch (bonus) {
          TemplateBonus.researchRound => const [BuildingType.library, BuildingType.housing],
          TemplateBonus.cheaperTraining => const [BuildingType.housing],
          TemplateBonus.tradeExtra => const [BuildingType.housing, BuildingType.harbour],
          TemplateBonus.neighbourPeople => const [BuildingType.housing],
          TemplateBonus.workshopEdge => const <BuildingType>[],
        };
        for (final other in lines) {
          final to = places[other.site];
          if (to == null || !partners.contains(other.type) || other.site!.manhattanDistance(l.site!) != 1) continue;
          canvas.drawLine(
              from,
              to,
              Paint()
                ..color = const Color(0xCC000000)
                ..strokeWidth = 6
                ..strokeCap = StrokeCap.round);
          canvas.drawLine(
              from,
              to,
              Paint()
                ..color = _bonusColor
                ..strokeWidth = 3
                ..strokeCap = StrokeCap.round);
        }
      }
    }
    for (final l in lines) {
      final at = places[l.site];
      if (at == null) continue;
      final centre = at + Offset(0, stepX.dy.abs() * 0.55 + 6);
      final color = templateColor(l.status);
      canvas.drawCircle(centre, 10, Paint()..color = const Color(0xF2131A24));
      canvas.drawCircle(
          centre,
          10,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      _text(canvas, '${l.number}', centre, color, 12);
      if (l.bonuses.isNotEmpty) {
        final star = centre + const Offset(11, -8);
        canvas.drawCircle(star, 7, Paint()..color = _bonusColor);
        _text(canvas, '+', star, const Color(0xFF08141C), 12);
      }
    }
  }

  void _text(Canvas canvas, String text, Offset centre, Color color, double size) {
    final p = TextPainter(
      text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w900, fontFamily: 'Roboto', height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(canvas, centre - Offset(p.width / 2, p.height / 2));
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.places != places || old.lines != lines || old.stepX != stepX || old.stepY != stepY;
}
