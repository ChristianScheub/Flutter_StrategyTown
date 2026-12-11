// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../render/scene_painter.dart' show OwnerColors;
import '../../widgets/ai_level_label.dart';
import 'hud_style.dart';

/// Diplomacy over the 3D map: offers to you first, then a card for every
/// other player (their colour, strength, where you stand, what you can
/// offer or declare), then how the others stand with each other. Commands
/// go through the same game controller as the classic screen.
class Diplomacy3D extends ConsumerWidget {
  const Diplomacy3D({super.key});

  static Future<void> show(BuildContext context) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(data: theme, child: const Diplomacy3D()),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  static Color statusColor(DiplomaticStatus s) => switch (s) {
        DiplomaticStatus.peace => const Color(0xFF7D8DA1),
        DiplomaticStatus.war => const Color(0xFFD9534F),
        DiplomaticStatus.pact => const Color(0xFF3FA7A0),
        DiplomaticStatus.alliance => const Color(0xFF5DB65D),
      };

  static IconData statusIcon(DiplomaticStatus s) => switch (s) {
        DiplomaticStatus.peace => Icons.spa_outlined,
        DiplomaticStatus.war => Icons.gpp_maybe,
        DiplomaticStatus.pact => Icons.handshake_outlined,
        DiplomaticStatus.alliance => Icons.shield,
      };

  /// Asks before war is declared on [name], like tearing down a building:
  /// it cannot be taken back at once. [withdrawn]: my open offers to them end.
  static Future<bool> confirmWar(BuildContext context, String name, {bool withdrawn = false}) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('war-dialog'),
        title: Text('Declare war on $name?'),
        content: Text('Peace ends now.${withdrawn ? ' Your open offers to $name are withdrawn.' : ''}'),
        actions: [
          TextButton(
            key: const ValueKey('war-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            key: const ValueKey('war-confirm'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD9534F), foregroundColor: Colors.white),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.gpp_maybe),
            label: const Text('Declare war'),
          ),
        ],
      ),
    );
    return yes ?? false;
  }

  void _do(BuildContext context, WidgetRef ref, GameCommand command, [String? done]) {
    final result = ref.read(gameControllerProvider).dispatch(command);
    final text = result.ok ? done : 'Not possible: ${result.error?.name}';
    if (text != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final d = state.diplomacy;
    String name(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final others = [
      for (final id in state.playerManager.playerIds)
        if (id != me && !state.isEliminated(id)) id,
    ];
    final colors = OwnerColors.of({
      for (final u in state.units)
        if (u.ownerID != me) u.ownerID,
      for (final b in state.buildings)
        if (b.ownerID != me) b.ownerID,
    });
    final offers = d.proposals.where((p) => p.to == me).toList();
    final pairs = [
      for (var i = 0; i < others.length; i++)
        for (var j = i + 1; j < others.length; j++)
          if (d.status(others[i], others[j]) != DiplomaticStatus.peace) (others[i], others[j]),
    ];

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Container(
                  margin: const EdgeInsets.all(12),
                  decoration: HudStyle.box(color: HudStyle.panelSolid, radius: 16),
                  child: Column(children: [
                    _title(context),
                    const Divider(height: 1, color: HudStyle.rim),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                        children: [
                          if (state.roundsToTakeCity(me) != null)
                            _banner(
                              Icons.warning_amber,
                              HudStyle.bad,
                              'No city and no settler: ${state.roundsToTakeCity(me)} rounds left to take a city.',
                            ),
                          if (offers.isNotEmpty) ...[
                            _heading('Offers to you'),
                            for (final p in offers) _offer(context, ref, me, p, name, colors),
                          ],
                          _heading('You and the others'),
                          if (others.isEmpty)
                            const Text('Nobody else is left.', style: TextStyle(color: HudStyle.muted)),
                          for (final other in others) _player(context, ref, state, me, other, name, colors),
                          // How the others stand with each other: only with two or
                          // more rivals (with one there is nothing between them).
                          if (others.length >= 2) ...[
                            _heading('Between the others'),
                            if (pairs.isEmpty)
                              const Text('All the others are at peace with each other.',
                                  style: TextStyle(color: HudStyle.muted)),
                            Wrap(key: const ValueKey('betweenOthers'), spacing: 8, runSpacing: 8, children: [
                              for (final (a, b) in pairs)
                                _pair(name(a), name(b), d.status(a, b), colors.of(a, own: false),
                                    colors.of(b, own: false)),
                            ]),
                          ],
                          if (d.traitors.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _banner(Icons.report_outlined, HudStyle.bad,
                                'Remembered as traitors: ${d.traitors.map(name).join(', ')}'),
                          ],
                          const SizedBox(height: 18),
                          const Text(
                            'Peace is where everybody starts. War is declared by one side. Peace, a pact (10 rounds) '
                            'and an alliance (15 rounds, up to 3 players) need both sides to say yes. Leaving an '
                            'alliance means peace, not war, and the others remember it. Offers are answered at the '
                            'end of your round.',
                            style: TextStyle(fontSize: 12, color: HudStyle.muted, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
        child: Row(children: [
          const Icon(Icons.handshake, color: HudStyle.gold),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Diplomacy',
                style: TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
          ),
          IconButton(
            tooltip: HudStyle.withKey(context, 'Close', 'Esc'),
            icon: const Icon(Icons.close),
            style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ]),
      );

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(text.toUpperCase(),
            style:
                const TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
      );

  Widget _banner(IconData icon, Color color, String text) => Container(
        padding: const EdgeInsets.all(10),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Row(children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: HudStyle.text))),
        ]),
      );

  /// The relation as a status, not a button: a tinted pill without a
  /// frame, a dot in front of the word.
  static Widget statusPill(DiplomaticStatus s) => Container(
        key: ValueKey('status-${s.name}'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: statusColor(s).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: statusColor(s), shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(s.label, style: TextStyle(color: statusColor(s), fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      );

  Widget _avatar(String name, Color color) => Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.25),
          border: Border.all(color: color, width: 2.2),
        ),
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18)),
      );

  Widget _offer(
      BuildContext context, WidgetRef ref, String me, Proposal p, String Function(String) name, OwnerColors colors) {
    final d = ref.read(gameStateProvider).diplomacy;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HudStyle.gold.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HudStyle.gold),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _avatar(name(p.from), colors.of(p.from, own: false)),
          const SizedBox(width: 12),
          Expanded(
            child: Text('${name(p.from)} offers ${p.kind.label.toLowerCase()}',
                style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        ]),
        if (p.kind == ProposalKind.alliance)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Everybody in both groups must agree. Group: ${d.groupOf(p.from).map(name).join(', ')}',
                style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 8, children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(120, HudStyle.touch)),
            onPressed: () => _do(context, ref, Respond(me, p.from, true), 'Accepted'),
            icon: const Icon(Icons.check),
            label: const Text('Accept'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(120, HudStyle.touch),
                foregroundColor: HudStyle.text,
                side: const BorderSide(color: HudStyle.rim)),
            onPressed: () => _do(context, ref, Respond(me, p.from, false), 'Declined'),
            icon: const Icon(Icons.close),
            label: const Text('Decline'),
          ),
        ]),
      ]),
    );
  }

  Widget _player(BuildContext context, WidgetRef ref, GameState state, String me, String other,
      String Function(String) name, OwnerColors colors) {
    final d = state.diplomacy;
    final r = d.relation(me, other);
    final left = DiplomacyRules.roundsLeft(state, me, other);
    final sent = d.proposals.where((p) => p.from == me && p.to == other).map((p) => p.kind).toSet();
    final lock = r.status == DiplomaticStatus.peace && state.turn < r.lockUntil ? r.lockUntil - state.turn : 0;
    final color = colors.of(other, own: false);
    final cities = state.buildings.where((b) => b.ownerID == other && b.type == BuildingType.cityCenter).length;
    final army = state.units.where((u) => u.ownerID == other && u.isCombatUnit).length;
    final points = ScoreService.getPlayerPoints(state, other);
    final human = state.playerManager.isHumanPlayer(other);

    Widget action(String label, IconData icon, GameCommand command,
            {bool enabled = true, String? done, bool danger = false, Future<bool> Function()? confirm}) =>
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, HudStyle.touch),
            foregroundColor: danger ? HudStyle.bad : HudStyle.text,
            side: BorderSide(color: danger ? HudStyle.bad.withValues(alpha: 0.7) : HudStyle.rim),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: enabled
              ? () async {
                  if (confirm != null && !await confirm()) return;
                  if (context.mounted) _do(context, ref, command, done);
                }
              : null,
          icon: Icon(icon, size: 18),
          label: Text(label),
        );

    final actions = <Widget>[
      if (r.status == DiplomaticStatus.war)
        action('Offer peace', Icons.spa_outlined, Propose(me, other, ProposalKind.peace),
            enabled: !sent.contains(ProposalKind.peace), done: 'Peace offered'),
      if (r.status == DiplomaticStatus.peace) ...[
        action('Offer pact', Icons.handshake_outlined, Propose(me, other, ProposalKind.pact),
            enabled: !sent.contains(ProposalKind.pact), done: 'Pact offered'),
      ],
      if (r.status == DiplomaticStatus.peace || r.status == DiplomaticStatus.pact)
        action('Offer alliance', Icons.shield_outlined, Propose(me, other, ProposalKind.alliance),
            enabled: !sent.contains(ProposalKind.alliance), done: 'Alliance offered'),
      if (r.status == DiplomaticStatus.alliance)
        action('Leave alliance', Icons.logout, LeaveAlliance(me), enabled: left == 0, done: 'You left the alliance'),
      if (r.status == DiplomaticStatus.peace)
        action('Declare war', Icons.gpp_maybe, DeclareWar(me, other),
            enabled: lock == 0,
            done: 'War declared on ${name(other)}',
            danger: true,
            confirm: () => confirmWar(context, name(other), withdrawn: sent.isNotEmpty)),
    ];

    final notes = <String>[
      if (left != null)
        r.status == DiplomaticStatus.pact
            ? 'Pact ends in $left rounds.'
            : left == 0
                ? 'The alliance can be left.'
                : 'Alliance binds for $left more rounds.',
      if (lock > 0) 'War can be declared again in $lock rounds.',
      if (sent.isNotEmpty)
        'Offered: ${sent.map((k) => k.label).join(', ')}; the answer comes at the end of your round.',
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HudStyle.rim),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
        decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _avatar(name(other), color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(name(other),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                  const SizedBox(width: 6),
                  Icon(human ? Icons.person : Icons.computer, size: 15, color: HudStyle.muted),
                  if (d.traitors.contains(other)) ...[
                    const SizedBox(width: 6),
                    const Tooltip(
                        message: 'Left an alliance', child: Icon(Icons.warning_amber, size: 16, color: HudStyle.bad)),
                  ],
                ]),
                if (AiLevelLabel.chip(ref, state, other,
                        background: HudStyle.muted.withValues(alpha: 0.25), foreground: HudStyle.text)
                    case final level?)
                  Padding(padding: const EdgeInsets.only(top: 3), child: level),
                const SizedBox(height: 2),
                Text('$points points · $cities ${cities == 1 ? 'city' : 'cities'} · $army fighters',
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
              ]),
            ),
            statusPill(r.status),
          ]),
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(n, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ]),
      ),
    );
  }

  Widget _pair(String a, String b, DiplomaticStatus s, Color ca, Color cb) => Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: HudStyle.rim),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: ca, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Flexible(
              child: Text(a,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: HudStyle.text, fontSize: 12.5))),
          const Text('  –  ', style: TextStyle(color: HudStyle.muted)),
          Container(width: 9, height: 9, decoration: BoxDecoration(color: cb, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Flexible(
              child: Text(b,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: HudStyle.text, fontSize: 12.5))),
          const SizedBox(width: 8),
          statusPill(s),
        ]),
      );
}
