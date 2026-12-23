import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/auto_harvest/send_build.dart';
import '../render/claim_preview.dart';
import '../render/scene_painter.dart' show PlacementGhost;
import 'action_panel_3d.dart';
import 'game_hud_3d.dart' show ScrollsItself;
import 'hud_style.dart';
import 'model_icon.dart';
import '../../utils/amounts.dart';
import '../../l10n/engine_texts.dart';

/// The amber of "waiting for resources".
const Color _amber = Color(0xFFE3A84E);

/// "Send to…" for a builder unit, once the destination is tapped: what it
/// builds there on arrival (or nothing), then send. Takes the place of the
/// action panel and leaves the map free: a tap on another tile moves the
/// destination. The chosen building stands see-through on the destination.
class SendBuildSheet extends StatefulWidget with ScrollsItself {
  final GameState state;
  final SendBuildDraft draft;

  /// Turns until arrival (null: no route found).
  final int? turns;
  final void Function(BuildingType? build) onChoose;
  final VoidCallback onSend;
  final VoidCallback onCancel;

  /// Where the see-through building is shown on the map.
  final ValueNotifier<PlacementGhost?>? preview;

  /// The game as the player knows it (null: [state]), for what the preview tells about the land.
  final GameState? known;

  const SendBuildSheet({
    super.key,
    required this.state,
    this.known,
    required this.draft,
    required this.turns,
    required this.onChoose,
    required this.onSend,
    required this.onCancel,
    this.preview,
  });

  /// The name of a kind of tile.
  static String terrainName(TileType type) => switch (type) {
        TileType.grass => tr('sendBuildText:grassland'),
        TileType.forest => tr('sendBuildText:forest'),
        TileType.mountain => tr('sendBuildText:mountains'),
        TileType.water => tr('sendBuildText:water'),
      };

  /// "about 3 turns", or a word when there is no route.
  static String turnsText(int? turns) => turns == null
      ? tr('sendBuildText:noKnownRoute')
      : turns <= 1
          ? tr('sendBuildText:thisTurn')
          : tr('sendBuildText:aboutTurns', args: {'count': turns});

  @override
  State<SendBuildSheet> createState() => _SendBuildSheetState();
}

class _SendBuildSheetState extends State<SendBuildSheet> {
  PlacementGhost? _shown;

  @override
  void initState() {
    super.initState();
    _syncGhost();
  }

  @override
  void didUpdateWidget(SendBuildSheet old) {
    super.didUpdateWidget(old);
    _syncGhost();
  }

  @override
  void dispose() {
    final preview = widget.preview, shown = _shown;
    if (preview != null && shown != null) {
      // Not while the tree is being torn down: after this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (preview.value == shown) preview.value = null;
      });
    }
    super.dispose();
  }

  void _syncGhost() {
    final preview = widget.preview;
    if (preview == null) return;
    final type = widget.draft.build;
    // The land the player knows, not the whole game: what hides in the fog is not told by the preview.
    final known = widget.known ?? widget.state;
    final ghost = type == null
        ? null
        : PlacementGhost(type, widget.draft.destination,
            ok: true,
            claimOf: ClaimPreview.claims(type)
                ? () => ClaimPreview.cached(known, type, widget.draft.destination, known.currentPlayerId)
                : null,
            basis: known);
    if (ghost == _shown) return;
    final before = _shown;
    _shown = ghost;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ghost != null) {
        preview.value = ghost;
      } else if (preview.value == before) {
        preview.value = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final big = ActionPanel3D.touch(context);
    final state = widget.state;
    final draft = widget.draft;
    final unit = GameState.unitById(state.units, draft.unitId);
    if (unit == null) return const SizedBox.shrink();
    final at = draft.destination;
    final options = SendBuild.options(state, unit, at);
    final chosen = draft.build;
    SendBuildOption? picked;
    for (final o in options) {
      if (o.type == chosen) picked = o;
    }
    final name = unit.type.nameIn(context);
    final what = chosen?.nameIn(context);
    final tile = state.map.getTile(at);
    final double gap = big ? 8 : 10;
    return Container(
      key: const ValueKey('sendBuildSheet'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: EdgeInsets.fromLTRB(14, 10, 8, big ? 14 : 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(colors: [Color(0xFF324055), Color(0xFF1A2230)]),
                border: Border.all(color: HudStyle.own, width: 2),
              ),
              child: ModelIcon.unit(unit.type, owner: HudStyle.own, size: 36),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(context.t('sendBuildSheet:sendName', args: {'name': name}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: HudStyle.text)),
                const SizedBox(height: 2),
                Text(
                  context.t('sendBuildSheet:where', args: {
                    'x': at.x,
                    'y': at.y,
                    'terrain': SendBuildSheet.terrainName(tile.type),
                    'turns': SendBuildSheet.turnsText(widget.turns),
                  }),
                  key: const ValueKey('sendBuildWhere'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: HudStyle.muted),
                ),
              ]),
            ),
            IconButton(
              tooltip: context.t('common:cancel'),
              onPressed: widget.onCancel,
              icon: const Icon(Icons.close),
              style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
            ),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            const Icon(Icons.touch_app_outlined, size: 15, color: HudStyle.muted),
            const SizedBox(width: 5),
            Expanded(
              child: Text(context.t('sendBuildSheet:tapAnother'),
                  style: const TextStyle(fontSize: 12, color: HudStyle.muted)),
            ),
          ]),
          SizedBox(height: gap + 2),
          Text(context.t('sendBuildSheet:onArrival'),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: HudStyle.gold.withValues(alpha: 0.8))),
          const SizedBox(height: 6),
          SizedBox(
            height: big ? 104 : 100,
            // The right edge fades out: more choices lie beyond it.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.93, 1],
              ).createShader(rect),
              child: ListView(
                key: const ValueKey('sendBuildOptions'),
                scrollDirection: Axis.horizontal,
                children: [
                  _ChoiceTile(
                    key: const ValueKey('sendBuild:none'),
                    big: big,
                    art: const Icon(Icons.flag_rounded, color: HudStyle.gold, size: 28),
                    label: context.t('sendBuildSheet:justGo'),
                    footer: Text(context.t('sendBuildSheet:noBuilding'), style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
                    selected: chosen == null,
                    onTap: () => widget.onChoose(null),
                  ),
                  for (final o in options) ...[
                    const SizedBox(width: 8),
                    _ChoiceTile(
                      key: ValueKey('sendBuild:${o.type.name}'),
                      big: big,
                      art: ModelIcon.building(o.type, size: 34),
                      label: o.type.nameIn(context),
                      footer: _footer(o),
                      selected: chosen == o.type,
                      tooltip: SendBuild.blockedText(o) ??
                          (o.waits
                              ? context.t('sendBuildSheet:waitsTooltip',
                                  args: {'missing': SendBuild.missingText(state, unit.ownerID, o.type)})
                              : null),
                      onTap: o.enabled ? () => widget.onChoose(o.type) : null,
                    ),
                  ],
                  const SizedBox(width: 24),
                ],
              ),
            ),
          ),
          SizedBox(height: gap),
          _info(state, unit, picked, what),
          SizedBox(height: gap),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(children: [
              OutlinedButton(
                key: const ValueKey('sendBuildCancel'),
                onPressed: widget.onCancel,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                child: Text(context.t('common:cancel')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('sendBuildGo'),
                  onPressed: widget.onSend,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  icon: Icon(chosen == null ? Icons.flag_rounded : Icons.construction_rounded, size: 20),
                  // On a phone the info line above names the building.
                  label: Text(
                    what == null
                        ? context.t('sendBuildSheet:send')
                        : MediaQuery.sizeOf(context).width < 420
                            ? context.t('sendBuildSheet:sendAndBuild')
                            : context.t('sendBuildSheet:sendAndBuildWhat', args: {'what': what}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  /// The cost of [o], the reason it cannot be built there, or the clock of
  /// "it will wait for the resources".
  Widget _footer(SendBuildOption o) {
    final blocked = SendBuild.blockedText(o);
    if (blocked != null) {
      return Text(blocked,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.bad, fontSize: 10));
    }
    final parts = [
      for (final e in o.cost.entries)
        if (e.value > 0) e
    ];
    final style = TextStyle(color: o.waits ? _amber : const Color(0xFFC9D0DC), fontSize: 12);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (o.waits) ...[
          const Icon(Icons.schedule_rounded, key: ValueKey('sendBuildWaits'), size: 13, color: _amber),
          const SizedBox(width: 3),
        ],
        if (parts.isEmpty) Text(context.t('sendBuildSheet:free'), style: const TextStyle(color: HudStyle.good, fontSize: 12)),
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Text(shortCost(parts[i].value), style: style),
          const SizedBox(width: 1),
          ResourceIcon(parts[i].key, size: 13),
        ],
      ]),
    );
  }

  /// One line on what happens there.
  Widget _info(GameState state, Unit unit, SendBuildOption? picked, String? what) {
    final name = unit.type.nameIn(context);
    final (IconData icon, Color color, String text) = switch (picked) {
      null => (Icons.info_outline_rounded, HudStyle.muted, context.t('sendBuildSheet:walks', args: {'name': name})),
      final o when o.waits => (
          Icons.schedule_rounded,
          _amber,
          context.t('sendBuildSheet:waitsInfo', args: {
            'resources': SendBuild.missing(state, unit.ownerID, o.type).keys.map((r) => r.wordIn(context)).join(context.t('common:and')),
            'name': name,
            'missing': SendBuild.missingText(state, unit.ownerID, o.type),
          }),
        ),
      _ => (Icons.construction_rounded, HudStyle.good, context.t('sendBuildSheet:builds', args: {'name': name, 'what': what ?? ''})),
    };
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              key: const ValueKey('sendBuildInfo'),
              style: TextStyle(
                  fontSize: 12.5, color: color == HudStyle.muted ? HudStyle.muted : HudStyle.text, height: 1.3)),
        ),
      ]),
    );
  }
}

/// A square choice in the style of the action panel's buttons: picture,
/// name, cost; a gold frame and check when chosen, dimmed when it cannot be.
class _ChoiceTile extends StatelessWidget {
  final bool big;
  final Widget art;
  final String label;
  final Widget footer;
  final bool selected;
  final String? tooltip;
  final VoidCallback? onTap;

  const _ChoiceTile({
    super.key,
    required this.big,
    required this.art,
    required this.label,
    required this.footer,
    required this.selected,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final width = big ? 96.0 : 86.0;
    final tile = Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            width: width,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: selected
                    ? const [Color(0xFF4A4A3E), Color(0xFF2E2E28)]
                    : const [Color(0xFF34425A), Color(0xFF222C3B)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? HudStyle.gold
                    : enabled
                        ? HudStyle.gold.withValues(alpha: 0.35)
                        : HudStyle.rim,
                width: selected ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 5),
            child: Stack(clipBehavior: Clip.none, children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(height: big ? 34 : 30, child: Center(child: art)),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: HudStyle.text, fontSize: big ? 12 : 11.5, fontWeight: FontWeight.w600, height: 1.1),
                    ),
                  ),
                  footer,
                ],
              ),
              if (selected)
                Positioned(
                  top: -2,
                  right: -1,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: HudStyle.gold),
                    child: const Icon(Icons.check_rounded, size: 12, color: Color(0xFF241A08)),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: tooltip == null || HudStyle.isTouch(context) ? tile : Tooltip(message: tooltip!, child: tile),
    );
  }
}
