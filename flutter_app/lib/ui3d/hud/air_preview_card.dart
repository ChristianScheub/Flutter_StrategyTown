// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../l10n/engine_texts.dart';
import '../../services/air/air_draft.dart';
import '../../utils/unit_names.dart';
import 'hud_style.dart';
import 'scroll_hint.dart';

/// What a flight with a chosen target would do (concept air force 6.4): what it hits or uncovers, the known fire on the
/// way and what it costs, with the button that sends it. It stands where the bar of the order stood, and only ✕ closes
/// it. Every number comes from the rules, asked about the state as the player sees it.
class AirPreviewCard extends StatelessWidget {
  final GameState known;
  final AirDraft draft;
  final VoidCallback onConfirm;
  final VoidCallback onClose;
  final ValueChanged<int> onEscorts;

  const AirPreviewCard(
      {super.key,
      required this.known,
      required this.draft,
      required this.onConfirm,
      required this.onClose,
      required this.onEscorts});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final low = size.height < 500;
    final at = draft.target!;
    final squad = draft.flyers(known)!;
    final outcome = draft.preview(known, at)!;
    final result = outcome.$1, report = outcome.$2;
    final title = switch (draft.order) {
      AirOrder.attack => context.t('air:title.attack'),
      AirOrder.jump => context.t('air:title.jump', count: draft.jumpers(known).length),
      AirOrder.airlift => context.t('air:title.airlift', args: {'count': draft.passengers.length}),
      _ => context.t('air:title.${draft.order.name}', args: {
          'what': '${squad.length} ${nameOfUnits(context, known, squad.first.type, squad, count: squad.length)}'
        }),
    };
    final escorts = draft.escortChoice(known);
    final struck = result.ok && draft.order == AirOrder.attack ? _struck(context, result.state, at) : const <Widget>[];
    final fire = report == null ? const <Widget>[] : _fire(context, report);
    final lines = <Widget>[
      if (!result.ok && result.error != null) _line(actionErrorText(result.error!), bad: true),
      if (draft.order == AirOrder.jump || draft.order == AirOrder.airlift) _line(context.t('air:actNextRound')),
      // (on a flat screen what it costs comes first: the rest may need scrolling)
      if (low) ...fire,
      ...struck,
      if (draft.order == AirOrder.scout && result.ok)
        for (final r in result.state.reveals.skip(known.reveals.length))
          _line(context.t('air:reveals', args: {'radius': r.radius})),
      if (draft.order == AirOrder.patrol) ...[
        if (AirApproach.intercepts(squad.first)) ...[
          _line(context.t('air:area', args: {'radius': AirApproach.interceptRadius})),
          _line(context.t('air:intercepts')),
        ] else
          _line(context.t('air:watches')),
      ],
      if (!low) ...fire,
      // (without fog, in any war: the line must not hang on what an enemy has researched unseen)
      if (known.fogOfWar ||
          known.playerManager.allPlayers
              .any((p) => p.id != draft.playerId && DiplomacyRules.atWar(known, draft.playerId, p.id)))
        _line(context.t('air:unknown'), muted: true),
    ];
    final confirm = FilledButton(
      key: const ValueKey('airConfirm'),
      style: FilledButton.styleFrom(
          minimumSize: const Size(96, 48),
          backgroundColor: draft.order == AirOrder.attack ? const Color(0xFFB8454F) : null,
          foregroundColor: draft.order == AirOrder.attack ? Colors.white : null),
      onPressed: result.ok ? onConfirm : null,
      child: Text(context.t('air:confirm.${draft.order.name}')),
    );
    // (flat with large text: the number beside a plane, so that the button under it stays whole)
    final terse = low && MediaQuery.textScalerOf(context).scale(13) > 17;
    final label = escorts.isEmpty ? '' : context.t('air:escorts', args: {'count': draft.escorts});
    final stepper = escorts.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (terse)
              Semantics(
                  label: label,
                  excludeSemantics: true,
                  child: Row(key: const ValueKey('escorts'), mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.flight, size: 18, color: HudStyle.muted),
                    Text(' ${draft.escorts}', style: const TextStyle(color: HudStyle.text, fontSize: 13)),
                  ]))
            else
              Flexible(
                  child: Text(label,
                      key: const ValueKey('escorts'), style: const TextStyle(color: HudStyle.text, fontSize: 13))),
            _step(context, Icons.remove, draft.escorts > 0 ? () => onEscorts(draft.escorts - 1) : null, 'air:fewer'),
            _step(context, Icons.add, draft.escorts < escorts.length ? () => onEscorts(draft.escorts + 1) : null,
                'air:more'),
          ]);
    final body = ScrollHint(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [...lines, if (!low) ?stepper]));
    return HudPanel(
      key: const ValueKey('airPreview'),
      color: HudStyle.panelSolid,
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 6),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: low ? 560 : 420, maxHeight: size.height * (low ? 0.55 : 0.45)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.flight, size: 18, color: HudStyle.gold),
            const SizedBox(width: 8),
            Expanded(
                child: Text(title,
                    style: const TextStyle(color: HudStyle.gold, fontSize: 15, fontWeight: FontWeight.w800))),
            IconButton(
                key: const ValueKey('airClose'),
                tooltip: context.t('air:close'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onClose,
                icon: const Icon(Icons.close, color: HudStyle.text)),
          ]),
          if (low)
            Flexible(
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: body),
              const SizedBox(width: 8),
              // (flat: the escorts stand over the button, so both are in view whatever the lines do)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  ?stepper,
                  confirm,
                ]),
              ),
              const SizedBox(width: 4),
            ]))
          else ...[
            Flexible(child: body),
            const SizedBox(height: 6),
            Padding(padding: const EdgeInsets.only(right: 8), child: confirm),
          ],
        ]),
      ),
    );
  }

  static Widget _line(String text, {bool bad = false, bool muted = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(text,
            style: TextStyle(
                color: bad ? HudStyle.bad : (muted ? HudStyle.muted : HudStyle.text),
                fontSize: 13,
                fontWeight: bad ? FontWeight.w700 : FontWeight.w400)),
      );

  Widget _step(BuildContext context, IconData icon, VoidCallback? onTap, String label) => IconButton(
      tooltip: context.t(label),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onTap,
      icon: Icon(icon, color: onTap == null ? HudStyle.muted : HudStyle.gold));

  /// What the strike does to what stands on [at]: what is destroyed (by kind) and what is left of the rest.
  List<Widget> _struck(BuildContext context, GameState after, Position at) {
    final gone = <UnitType, int>{};
    final out = <Widget>[];
    final left = {for (final u in after.units) u.id: u};
    for (final u in AirPatrols.deployed(known).units) {
      if (u.ownerID == draft.playerId || u.position != at) continue;
      final now = left[u.id];
      if (now == null) {
        gone[u.type] = (gone[u.type] ?? 0) + 1;
      } else if (now.currentHealth < u.currentHealth) {
        out.add(_line(context.t('air:left',
            args: {'name': u.type.nameIn(context), 'after': now.currentHealth, 'max': u.maxHealth})));
      }
    }
    for (final e in gone.entries) {
      out.insert(0, _line(context.t('air:falls', args: {'name': e.key.nameIn(context, count: e.value), 'count': e.value})));
    }
    for (final b in known.buildings) {
      if (b.ownerID == draft.playerId || b.position != at) continue;
      final now = after.buildings.where((x) => x.id == b.id).firstOrNull;
      if (now == null) {
        out.add(_line(context.t('air:falls', args: {'name': b.type.nameIn(context), 'count': 1})));
      } else if (now.currentHealth < b.currentHealth) {
        out.add(_line(context.t('air:left',
            args: {'name': b.type.nameIn(context), 'after': now.currentHealth, 'max': b.maxHealth})));
      }
    }
    return out;
  }

  /// The known fire on the way, and the aircraft it brings down.
  List<Widget> _fire(BuildContext context, AirReport report) {
    var flak = 0, flakDamage = 0, fighters = 0, fighterDamage = 0;
    final mine = <String>{};
    for (final hit in report.hits) {
      if (hit.targetOwner != draft.playerId) continue;
      mine.add(hit.targetId);
      final shooter = UnitType.values.asNameMap()[hit.shooterType];
      if (shooter != null && known.units.any((u) => u.id == hit.shooterId && AirApproach.intercepts(u))) {
        fighters++;
        fighterDamage += hit.damage;
      } else {
        flak++;
        flakDamage += hit.damage;
      }
    }
    return [
      if (flak > 0) _line(context.t('air:flak', count: flak, args: {'damage': flakDamage}), bad: true),
      if (fighters > 0)
        _line(context.t('air:fighters', count: fighters, args: {'damage': fighterDamage}), bad: true),
      _line(context.t('air:lost', args: {'count': report.shotDown.intersection(mine).length})),
    ];
  }
}
