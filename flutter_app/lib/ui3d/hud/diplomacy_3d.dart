import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../render/scene_painter.dart' show OwnerColors;
import '../render/status_look.dart';
import '../../widgets/ai_level_label.dart';
import 'deal_builder.dart';
import 'diplomacy_details.dart';
import 'diplomacy_forecast.dart';
import 'rival_era.dart';
import 'tech_tree_3d.dart';
import 'hud_nav.dart';
import 'hud_style.dart';
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../l10n/engine_sentences.dart';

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
      pageBuilder: (_, __, ___) => Theme(data: theme, child: HudPageFrame(active: HudDoor.diplomacy, child: const Diplomacy3D())),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  static Color statusColor(DiplomaticStatus s) => StatusLook.of(s).color;

  static IconData statusIcon(DiplomaticStatus s) => StatusLook.of(s).icon;

  /// Asks before war is declared on [name], like tearing down a building:
  /// it cannot be taken back at once. [withdrawn]: my open offers to them end.
  /// [intro] replaces the first sentence ("Peace ends now."), [confirmLabel] the words of the button; [alternative] is a button of
  /// another way than war; [covert] is the other one for a stealth unit (arsenal concept 6.2.3, stage 2): go over the closed land without a war,
  /// with a hint of what the detectors that the player can see make of it.
  static Future<bool> confirmWar(BuildContext context, String name,
      {bool withdrawn = false,
      List<(String, String, bool)> facts = const [],
      WarOutlook? outlook,
      String Function(String)? nameOf,
      String? intro,
      String? confirmLabel,
      ({String label, VoidCallback onPressed})? alternative,
      ({String label, String hint, VoidCallback onPressed})? covert,
      Offset? anchor}) async {
    final bubble = _bubbleAt(anchor, MediaQuery.sizeOf(context));
    Widget dialog(Widget child) => bubble == null
        ? child
        : Stack(children: [
            // The point of the bubble, half hidden behind its edge, towards the tile.
            Positioned(
              left: bubble.left + (bubble.toTheRight ? -8 : _bubbleWidth - 8),
              top: bubble.pointerTop,
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(color: HudStyle.panelSolid, border: Border.all(color: HudStyle.rim)),
                ),
              ),
            ),
            child,
          ]);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => dialog(AlertDialog(
        alignment: bubble == null ? null : Alignment.topLeft,
        insetPadding: bubble == null ? const EdgeInsets.symmetric(horizontal: 40, vertical: 24) : EdgeInsets.only(left: bubble.left, top: bubble.top),
        key: const ValueKey('war-dialog'),
        title: Text(
            bubble == null
                ? context.t('diplomacy:declareWarOn', args: {'name': name})
                : context.t('diplomacy:landClosedWar', args: {'name': name}),
            style: bubble == null ? null : const TextStyle(fontSize: 18)),
        content: SizedBox(width: bubble == null ? null : _bubbleWidth - 48, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${intro ?? context.t('diplomacy:peaceEnds')}${withdrawn ? context.t('diplomacy:offersWithdrawn', args: {'name': name}) : ''}'),
          // What follows from it: their allies, the armies, your cities near
          // theirs. Facts, no advice.
          for (final (label, value, warn) in facts)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 120,
                    child: Text(label, style: const TextStyle(color: HudStyle.muted, fontSize: 13))),
                Expanded(
                  child: Text(value,
                      style: TextStyle(color: warn ? HudStyle.bad : HudStyle.text, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          if (outlook != null) _outlook(context, outlook, name, nameOf ?? (id) => id),
          if (covert != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(right: 6, top: 1), child: Icon(Icons.visibility_off_outlined, size: 15, color: HudStyle.gold)),
                Expanded(child: Text(covert.hint, key: const ValueKey('war-covert-hint'), style: const TextStyle(color: HudStyle.muted, fontSize: 13))),
              ]),
            ),
        ]))),
        actions: [
          TextButton(
            key: const ValueKey('war-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('common:cancel')),
          ),
          // Another way than war (the crossing of a border: a right of passage): the dialog closes with a no, then it is done.
          if (alternative != null)
            OutlinedButton(
              key: const ValueKey('war-alternative'),
              onPressed: () {
                Navigator.of(context).pop(false);
                alternative.onPressed();
              },
              child: Text(alternative.label),
            ),
          if (covert != null)
            OutlinedButton.icon(
              key: const ValueKey('war-covert'),
              onPressed: () {
                Navigator.of(context).pop(false);
                covert.onPressed();
              },
              icon: const Icon(Icons.visibility_off_outlined, size: 18),
              label: Text(covert.label),
            ),
          FilledButton.icon(
            key: const ValueKey('war-confirm'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD9534F), foregroundColor: Colors.white),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.gpp_maybe),
            label: Text(confirmLabel ?? context.t('diplomacy:declareWar')),
          ),
        ],
      )),
    );
    return yes ?? false;
  }

  static const _bubbleWidth = 540.0;

  /// Where the war question hangs when it is about a tile at [anchor] (a point on the screen of [size]): beside the tile, on the side
  /// where it fits, with its point towards the tile. Null, and then the usual dialog, when there is no anchor, the tile is off the
  /// screen, or the screen is too narrow for a bubble on either side of the tile (a phone).
  static ({double left, double top, bool toTheRight, double pointerTop})? _bubbleAt(Offset? anchor, Size size) {
    if (anchor == null || !(Offset.zero & size).contains(anchor)) return null;
    const gap = 46.0, navWidth = 100.0, edge = 12.0;
    final right = anchor.dx + gap;
    final left = anchor.dx - gap - _bubbleWidth;
    final toTheRight = right + _bubbleWidth <= size.width - edge;
    if (!toTheRight && left < navWidth) return null;
    final top = (anchor.dy - 64).clamp(64.0, math.max(64.0, size.height - 420)).toDouble();
    return (
      left: toTheRight ? right : left,
      top: top,
      toTheRight: toTheRight,
      pointerTop: (anchor.dy - 8).clamp(top + 18, top + 300).toDouble(),
    );
  }

  /// What a war on [other] would cost [me]: the numbers the computer players use.
  static WarOutlook warOutlook(WidgetRef ref, GameState state, String me, String other) => WarOutlook.of(state, me, other,
      memoryOf: (id) => state.playerManager.isHumanPlayer(id)
          ? DiplomacyMemory.all
          : ref.read(gameStateProvider.notifier).aiProfileOf(id).diplomacyMemory);

  /// The consequences of a war (a4): reputation, what a missing
  /// reason costs, and what the others will think. Numbers from [WarOutlook],
  /// the same the computer players use.
  static Widget _outlook(BuildContext context, WarOutlook o, String target, String Function(String) name) {
    Widget row(String label, String hint, String value, Color color, {Key? key}) => Padding(
          key: key,
          padding: const EdgeInsets.only(top: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(color: HudStyle.text, fontSize: 13)),
                Text(hint, style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
              ]),
            ),
            Text(value, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
        );
    final rep = o.reputationChange;
    return Column(key: const ValueKey('war-outlook'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(color: HudStyle.rim, height: 20),
      row(
        o.breaksTreaty ? context.t('diplomacy:reputationBroken') : context.t('diplomacy:reputation'),
        o.breaksTreaty
            ? context.t('diplomacy:withAllComputers', args: {'rounds': IncidentKind.treatyBroken.repRounds})
            : context.t('diplomacy:noTreatyBroken'),
        rep == 0 ? '+0' : signed(rep),
        rep < 0 ? HudStyle.bad : HudStyle.muted,
        key: const ValueKey('war-outlook-reputation'),
      ),
      if (o.breaksTreaty)
        row(
          o.hasCause ? context.t('diplomacy:withReason') : context.t('diplomacy:noReason'),
          o.hasCause
            ? context.t('diplomacy:causeEases')
            : context.t('diplomacy:causeMissing', args: {'rounds': DiplomacyRules.causeRounds}),
          o.hasCause ? signed(o.reputationChange - o.reputationWithoutCause) : signed(o.missingReasonCost),
          o.hasCause ? HudStyle.good : HudStyle.bad,
          key: const ValueKey('war-outlook-cause'),
        ),
      if (o.opinions.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(context.t('diplomacy:expectedReactions'),
              style: const TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        ),
        for (final r in o.opinions)
          Padding(
            key: ValueKey('war-outlook-${r.player}'),
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                '${context.t('diplomacy:opinionLine', args: {'name': name(r.player), 'before': signed(r.before), 'after': signed(r.after)})}'
                '${r.player == target ? context.t('diplomacy:theOneAttacked') : ''}',
                style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
          ),
      ],
    ]);
  }

  /// Fighters that count as an army (commanders build, they do not fight).
  static int fightersOf(GameState state, String id) =>
      state.units.where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander).length;

  /// How far (tiles) an army counts as near a city in the war question.
  static const int nearCity = 6;

  /// What declaring war on [other] brings, as rows for the question: who
  /// stands with them, the armies, and my cities their army is near.
  static List<(String, String, bool)> warFacts(GameState game, String me, String other) {
    // With fog of war only what [me] knows: their fighters in sight.
    final state = Perception.of(game, me);
    String name(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final allies = state.diplomacy.alliesOf(other).where((id) => id != other && !state.isEliminated(id)).toList();
    final pacts = [
      for (final id in state.activePlayerIds)
        if (id != other && id != me && state.diplomacy.status(other, id) == DiplomaticStatus.pact) id,
    ];
    final mineFighters = fightersOf(state, me), theirs = fightersOf(state, other);
    final army = [
      for (final u in state.units)
        if (u.ownerID == other && u.isCombatUnit) u.position,
    ];
    final cities = [
      for (final b in state.buildings)
        if (b.ownerID == me && b.type == BuildingType.cityCenter) b.position,
    ];
    final near = cities.where((c) => army.any((p) => p.manhattanDistance(c) <= nearCity)).length;
    return [
      if (allies.isNotEmpty)
        (tr('diplomacyWarFacts:theirAllies'),
            tr('diplomacyWarFacts:alliesMayJoin', args: {'names': allies.map(name).join(', ')}), true)
      else
        (tr('diplomacyWarFacts:theirAllies'), tr('diplomacyWarFacts:none'), false),
      if (pacts.isNotEmpty)
        (tr('diplomacyWarFacts:theirPacts'), tr('diplomacyWarFacts:pactNoJoin', args: {'names': pacts.map(name).join(', ')}), false),
      (
        tr('diplomacyWarFacts:fighters'),
        state.fogOfWar && !Vision.agiSight(state, me) && !Vision.sideOf(state, me).contains(other)
            ? tr('diplomacyWarFacts:fightersInSight', args: {'theirs': theirs, 'mine': mineFighters})
            : tr('diplomacyWarFacts:fightersAll', args: {'theirs': theirs, 'mine': mineFighters}),
        theirs > mineFighters,
      ),
      (
        tr('diplomacyWarFacts:yourCities'),
        near == 0
            ? tr('diplomacyWarFacts:noCityNear', args: {'tiles': nearCity})
            : tr('diplomacyWarFacts:citiesNear', args: {'near': near, 'total': cities.length, 'tiles': nearCity}),
        near > 0,
      ),
    ];
  }

  /// What an offer means, with the real numbers of the rules.
  static String offerMeaning(BuildContext context, ProposalKind kind, {int allianceLimit = Diplomacy.maxAlliance}) => switch (kind) {
        ProposalKind.peace => context.t('diplomacy:meaningPeace', args: {'rounds': Diplomacy.peaceLockRounds}),
        ProposalKind.pact => context.t('diplomacy:meaningPact', args: {'rounds': Diplomacy.pactRounds}),
        ProposalKind.alliance =>
          context.t('diplomacy:meaningAlliance', args: {'players': allianceLimit, 'rounds': Diplomacy.allianceRounds}),
        ProposalKind.deal => context.t('diplomacy:meaningDeal'),
      };

  void _do(BuildContext context, WidgetRef ref, GameCommand command, [String? done]) {
    final error = ref.read(gameControllerProvider).dispatch(command).error;
    final text = error == null ? done : context.t('diplomacy:notPossible', args: {'reason': actionErrorText(error)});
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
                              context.t('diplomacy:noCitySettler', args: {'rounds': '${state.roundsToTakeCity(me)}'}),
                            ),
                          _reputation(context, state, me),
                          if (offers.isNotEmpty) ...[
                            _heading(context.t('diplomacy:offersToYou')),
                            for (final p in offers) _offer(context, ref, me, p, name, colors),
                          ],
                          _heading(context.t('diplomacy:youAndOthers')),
                          if (others.isEmpty)
                            Text(context.t('diplomacy:nobodyLeft'), style: const TextStyle(color: HudStyle.muted)),
                          for (final other in others) _player(context, ref, state, me, other, name, colors),
                          // How the others stand with each other: only with two or
                          // more rivals (with one there is nothing between them).
                          if (others.length >= 2) ...[
                            _heading(context.t('diplomacy:betweenOthers')),
                            if (pairs.isEmpty)
                              Text(context.t('diplomacy:allAtPeace'),
                                  style: const TextStyle(color: HudStyle.muted)),
                            Wrap(key: const ValueKey('betweenOthers'), spacing: 8, runSpacing: 8, children: [
                              for (final (a, b) in pairs)
                                _pair(name(a), name(b), d.status(a, b), colors.of(a, own: false),
                                    colors.of(b, own: false)),
                            ]),
                          ],
                          if (d.traitors.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _banner(Icons.report_outlined, HudStyle.bad,
                                context.t('diplomacy:traitors', args: {'names': d.traitors.map(name).join(', ')})),
                          ],
                          const SizedBox(height: 18),
                          Text(
                            context.t('diplomacy:rulesNote', args: {'limit': DiplomacyRules.allianceLimit(state)}),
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

  /// "Your reputation: trustworthy / -23".
  Widget _reputation(BuildContext context, GameState state, String me) {
    final rep = DiplomacyOpinion.reputationOf(state, me);
    final word = rep <= -30
        ? context.t('diplomacy:repDistrusted')
        : (rep < 0 ? context.t('diplomacy:repDoubtful') : context.t('diplomacy:repTrustworthy'));
    return Padding(
      key: const ValueKey('reputation'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(context.t('diplomacy:reputationLine', args: {'word': word, 'rep': signed(rep)}),
          style: TextStyle(color: rep < 0 ? HudStyle.bad : HudStyle.good, fontSize: 12.5)),
    );
  }

  Widget _title(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
        child: Row(children: [
          const Icon(Icons.handshake, color: HudStyle.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.t('diplomacy:title'),
                style: TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
          ),
          IconButton(
            tooltip: HudStyle.withKey(context, context.t('common:close'), 'Esc'),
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
          Text(s.title, style: TextStyle(color: statusColor(s), fontWeight: FontWeight.w700, fontSize: 12.5)),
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
            child: Text(context.t('diplomacy:offers', args: {'name': name(p.from), 'kind': p.kind.inSentence}),
                style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        ]),
        if (p.terms != null || p.kind == ProposalKind.deal)
          _dealOffer(context, ref, me, p, name),
        Padding(
          key: ValueKey('offer-meaning-${p.from}'),
          padding: const EdgeInsets.only(top: 8),
          child: Text('${offerMeaning(context, p.kind, allianceLimit: DiplomacyRules.allianceLimit(state0(ref)))} ${context.t('diplomacy:expires')}',
              style: const TextStyle(color: HudStyle.text, fontSize: 13)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_offerContext(context, ref.read(gameStateProvider), me, p.from, name),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
        ),
        if (p.kind == ProposalKind.alliance)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.t('diplomacy:groupAgree', args: {'members': d.groupOf(p.from).map(name).join(', ')}),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 8, children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(120, HudStyle.touch)),
            onPressed: () => _do(context, ref, Respond(me, p.from, true), context.t('diplomacy:accepted')),
            icon: const Icon(Icons.check),
            label: Text(context.t('diplomacy:accept')),
          ),
          if (!state0(ref).playerManager.isHumanPlayer(p.from))
            OutlinedButton.icon(
              key: ValueKey('offer-counter-${p.from}'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, HudStyle.touch),
                  foregroundColor: HudStyle.text,
                  side: const BorderSide(color: HudStyle.rim)),
              onPressed: () {
                // Counter: the offer is declined and the builder opens with its terms turned around.
                final terms = p.terms?.mirrored ?? const DealTerms();
                final kind = p.kind == ProposalKind.peace ? ProposalKind.peace : ProposalKind.deal;
                ref.read(gameControllerProvider).dispatch(Respond(me, p.from, false));
                DealBuilder.show(context, me: me, other: p.from, otherName: name(p.from), initial: terms, kind: kind);
              },
              icon: const Icon(Icons.swap_horiz),
              label: Text(context.t('diplomacy:counter')),
            ),
          OutlinedButton.icon(
            key: ValueKey('offer-decline-${p.from}'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(120, HudStyle.touch),
                foregroundColor: HudStyle.text,
                side: const BorderSide(color: HudStyle.rim)),
            onPressed: () => _do(context, ref, Respond(me, p.from, false), context.t('diplomacy:declined')),
            icon: const Icon(Icons.close),
            label: Text(context.t('diplomacy:decline')),
          ),
        ]),
      ]),
    );
  }

  static GameState state0(WidgetRef ref) => ref.read(gameStateProvider);

  /// An incoming offer with terms: what the player says, what it carries and what it is worth to you.
  Widget _dealOffer(BuildContext context, WidgetRef ref, String me, Proposal p, String Function(String) name) {
    final state = ref.read(gameStateProvider);
    final t = p.terms ?? const DealTerms();
    final occasion = p.kind == ProposalKind.peace
        ? (t.hasPayment ? SayOccasion.tribute : SayOccasion.offerPeace)
        : SayOccasion.offerTrade;
    final voice = OfferForecast.voice(ref, state, p.from, occasion);
    // Worth to you in units: what they give minus what you give (payments once, trade over its whole time).
    final once = t.giveTotal - t.getTotal;
    final perRound = t.hasTrade ? (t.tradeGiveAmount - t.tradeGetAmount) * t.rounds : 0;
    String signedUnits(int v) => v > 0 ? '+$v' : (v < 0 ? '\u2212${-v}' : '0');
    return Padding(
      key: ValueKey('deal-offer-${p.from}'),
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (voice != null)
          Text('\u201c$voice\u201d',
              key: ValueKey('deal-offer-voice-${p.from}'),
              style: const TextStyle(color: HudStyle.text, fontSize: 14, fontStyle: FontStyle.italic)),
        for (final line in termsLines(t, giver: name(p.from), taker: 'you', context: context))
          Padding(padding: const EdgeInsets.only(top: 3), child: Text(line, style: const TextStyle(color: HudStyle.text, fontSize: 13))),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              '${context.t('diplomacy:worth', args: {'units': signedUnits(once + perRound)})}'
              '${t.hasTech ? context.t('diplomacy:worthTech') : t.sight || t.guarantee || t.passage ? context.t('diplomacy:worthSight') : ''}',
              key: ValueKey('deal-offer-worth-${p.from}'),
              style: TextStyle(color: once + perRound >= 0 ? HudStyle.good : HudStyle.bad, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  /// Who is offering: "Computer: 127 points (you 378) · at war with nobody".
  static String _offerContext(BuildContext context, GameState state, String me, String from, String Function(String) name) {
    final wars = [
      for (final id in state.activePlayerIds)
        if (id != from && DiplomacyRules.atWar(state, from, id)) id == me ? context.t('offerWords:you') : name(id),
    ];
    return context.t('diplomacy:offerContext', args: {
      'name': name(from),
      'points': shortAmount(ScoreService.getPlayerPoints(state, from)),
      'you': shortAmount(ScoreService.getPlayerPoints(state, me)),
      'wars': wars.isEmpty ? context.t('diplomacy:nobody') : wars.join(', '),
    });
  }

  Widget _player(BuildContext context, WidgetRef ref, GameState state, String me, String other,
      String Function(String) name, OwnerColors colors) {
    final d = state.diplomacy;
    final r = d.relation(me, other);
    final left = state.diplomacy.alliesOf(me).contains(other) && DiplomacyRules.canLeaveEarly(state, me)
        ? 0 : DiplomacyRules.roundsLeft(state, me, other);
    final sent = d.proposals.where((p) => p.from == me && p.to == other).map((p) => p.kind).toSet();
    final lock = r.status == DiplomaticStatus.peace && state.turn < r.lockUntil ? r.lockUntil - state.turn : 0;
    final color = colors.of(other, own: false);
    final cities = state.buildings.where((b) => b.ownerID == other && b.type == BuildingType.cityCenter).length;
    // Their army as far as the player's side has found it (6.2.2 rule 7).
    final concealed = StealthRules.concealedFrom(state, Vision.sideOf(state, me));
    final army = state.units.where((u) => u.ownerID == other && u.isCombatUnit && !concealed.contains(u.id)).length;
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
        action(context.t('diplomacy:offerPeace'), Icons.spa_outlined, Propose(me, other, ProposalKind.peace),
            enabled: !sent.contains(ProposalKind.peace), done: context.t('diplomacy:peaceOffered')),
      if (r.status == DiplomaticStatus.peace) ...[
        action(context.t('diplomacy:offerPact'), Icons.handshake_outlined, Propose(me, other, ProposalKind.pact),
            enabled: !sent.contains(ProposalKind.pact), done: context.t('diplomacy:pactOffered')),
      ],
      if ((r.status == DiplomaticStatus.peace || r.status == DiplomaticStatus.pact) &&
          !DiplomacyRules.allianceEndsGame(state, me, other))
        action(context.t('diplomacy:offerAlliance'), Icons.shield_outlined, Propose(me, other, ProposalKind.alliance),
            enabled: !sent.contains(ProposalKind.alliance), done: context.t('diplomacy:allianceOffered')),
      if (r.status == DiplomaticStatus.alliance)
        action(context.t('diplomacy:leaveAlliance'), Icons.logout, LeaveAlliance(me), enabled: left == 0, done: context.t('diplomacy:leftAlliance')),
      if (r.status == DiplomaticStatus.peace)
        action(context.t('diplomacy:declareWar'), Icons.gpp_maybe, DeclareWar(me, other),
            enabled: lock == 0,
            done: context.t('diplomacy:warDeclaredOn', args: {'name': name(other)}),
            danger: true,
            confirm: () => confirmWar(context, name(other),
                withdrawn: sent.isNotEmpty,
                facts: warFacts(state, me, other),
                nameOf: name,
                outlook: warOutlook(ref, state, me, other))),
    ];

    final deals = state.diplomacy.deals.where((x) => x.involves(me) && x.involves(other)).toList();
    actions.add(OutlinedButton.icon(
      key: ValueKey('make-deal-$other'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, HudStyle.touch),
        foregroundColor: HudStyle.text,
        side: const BorderSide(color: HudStyle.rim),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      onPressed: () => DealBuilder.show(context,
          me: me,
          other: other,
          otherName: name(other),
          kind: r.status == DiplomaticStatus.war ? ProposalKind.peace : ProposalKind.deal),
      icon: const Icon(Icons.swap_horiz, size: 18),
      label: Text(r.status == DiplomaticStatus.war ? context.t('diplomacy:peaceWithPayment') : context.t('diplomacy:makeDeal')),
    ));

    // Where we stand, with dates: since when, until when.
    final notes = <String>[
      if (r.status == DiplomaticStatus.war) context.t('diplomacy:warSince', args: {'round': r.since}),
      if (left != null)
        r.status == DiplomaticStatus.pact
            ? context.t('diplomacy:pactUntil', args: {'round': r.since + Diplomacy.pactRounds, 'left': left})
            : left == 0
                ? context.t('diplomacy:allied', args: {'round': r.since})
                : context.t('diplomacy:alliedBinding', args: {'round': r.since, 'left': left}),
      if (lock > 0) context.t('diplomacy:peaceSince', args: {'round': r.since, 'rounds': lock}),
      if (sent.isNotEmpty)
        context.t('diplomacy:offered', args: {'kinds': sent.map((k) => k.title).join(', ')}),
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
                    Tooltip(
                        message: context.t('diplomacy:leftAllianceTip'), child: const Icon(Icons.warning_amber, size: 16, color: HudStyle.bad)),
                  ],
                ]),
                if (AiLevelLabel.chip(ref, state, other,
                        background: HudStyle.muted.withValues(alpha: 0.25), foreground: HudStyle.text)
                    case final level?)
                  Padding(padding: const EdgeInsets.only(top: 3), child: level),
                if (!human)
                  Padding(
                    key: ValueKey('opinion-bar-$other'),
                    padding: const EdgeInsets.only(top: 4, bottom: 4),
                    child: ref.read(gameStateProvider.notifier).aiProfileOf(other).diplomacyMemory.isNone
                        ? Text(context.t('diplomacy:keepsNoOpinions'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))
                        : OpinionBar(DiplomacyOpinion.of(state, other, me,
                            memory: ref.read(gameStateProvider.notifier).aiProfileOf(other).diplomacyMemory)),
                  ),
                const SizedBox(height: 2),
                Text(context.t('diplomacy:pointsLine', args: {
                      'points': shortAmount(points),
                      'cities': context.t('diplomacy:cityCount', count: cities),
                      'army': army,
                    }),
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
          // Eras against yours, and what catching up saves (leads into the offer).
          RivalEraBlock(
            state: state,
            me: me,
            other: other,
            otherName: name(other),
            canDeal: r.status != DiplomaticStatus.war,
            onDeal: (id) => DealBuilder.show(context,
                me: me, other: other, otherName: name(other), initial: DealTerms(techGet: id)),
            onTree: (id) => TechTree3D.show(context, focus: id),
          ),
          // Running deals, with their time left, and a way to end them (a small mark against you).
          if (deals.isNotEmpty)
            Padding(
              key: ValueKey('running-deals-$other'),
              padding: const EdgeInsets.only(top: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final d in deals)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                        context.t('diplomacy:runningDeal', args: {
                          'terms': termsLines(d.terms, giver: d.a == me ? 'You' : name(d.a), taker: d.b == me ? 'you' : name(d.b), context: context).join('; '),
                          'rounds': d.roundsLeft(state.turn),
                        }),
                        style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                  ),
                TextButton.icon(
                  key: ValueKey('end-deal-$other'),
                  onPressed: () => _do(context, ref, EndDeal(me, other), context.t('diplomacy:dealsEnded')),
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: Text(context.t('diplomacy:endDeals')),
                ),
              ]),
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
          // How the AI would answer each offer that can be made now.
          for (final kind in [
            if (r.status == DiplomaticStatus.war) ProposalKind.peace,
            if (r.status == DiplomaticStatus.peace) ProposalKind.pact,
            if ((r.status == DiplomaticStatus.peace || r.status == DiplomaticStatus.pact) &&
                !DiplomacyRules.allianceEndsGame(state, me, other))
              ProposalKind.alliance,
          ])
            if (!sent.contains(kind))
              if (OfferForecast.of(ref, state, me, other, kind) case final f?)
                Padding(
                  key: ValueKey('forecast-$other-${kind.name}'),
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(
                      switch (f.yes) { true => Icons.check_circle, false => Icons.cancel, null => Icons.help_outline },
                      size: 15,
                      color: switch (f.yes) { true => HudStyle.good, false => HudStyle.bad, null => HudStyle.muted },
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${kind == ProposalKind.pact ? context.t('diplomacy:pact') : kind.title}: ${f.word} · ${f.why}',
                          style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                    ),
                  ]),
                ),
          if (!human) _DetailsToggle(me: me, other: other, name: name),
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

/// "Details" under a player: opens the tabs with the numbers behind the answers.
class _DetailsToggle extends StatefulWidget {
  final String me;
  final String other;
  final String Function(String) name;

  const _DetailsToggle({required this.me, required this.other, required this.name});

  @override
  State<_DetailsToggle> createState() => _DetailsToggleState();
}

class _DetailsToggleState extends State<_DetailsToggle> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: ValueKey('details-${widget.other}'),
            onPressed: () => setState(() => _open = !_open),
            icon: Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18),
            label: Text(_open ? context.t('diplomacy:hideDetails') : context.t('diplomacy:details')),
          ),
        ),
        if (_open) PlayerDetails(me: widget.me, other: widget.other, name: widget.name),
      ]);
}
