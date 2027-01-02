import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../render/scene_painter.dart' show OwnerColors;
import '../render/status_look.dart';
import 'hud_nav.dart';
import 'capital_panel.dart';
import 'hud_style.dart';
import 'hud_window.dart';
import 'diplomacy_countries.dart';
import 'diplomacy_details.dart' show signed;
import 'diplomacy_offers.dart';
import 'diplomacy_world.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../l10n/engine_sentences.dart';
import '../../l10n/player_names.dart';
import '../../services/computer_players.dart';

/// The three tabs of the diplomacy window.
enum DiplomacyTab { offers, countries, world }

/// Diplomacy over the 3D map in three tabs: the offers (to you and by you),
/// the countries grouped by where you stand (search; one of them unfolds in
/// the list with everything that can be done with it) and the world (your
/// reputation, how the others stand with each other, the rules). Commands go
/// through the same game controller as the classic screen.
class Diplomacy3D extends ConsumerStatefulWidget {
  const Diplomacy3D({super.key, this.country});

  /// Opens on "Countries" with this one unfolded (null: as usual).
  final String? country;

  @override
  ConsumerState<Diplomacy3D> createState() => _Diplomacy3DState();

  static Future<void> show(BuildContext context, {String? country}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => Theme(data: theme, child: HudPageFrame(active: HudDoor.diplomacy, child: Diplomacy3D(country: country))),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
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
  static WarOutlook warOutlook(WidgetRef ref, GameState state, String me, String other) {
    final all = WarOutlook.of(state, me, other,
        memoryOf: (id) => state.playerManager.isHumanPlayer(id)
            ? DiplomacyMemory.all
            : ref.read(computerPlayersProvider).memoryOf(state, id));
    return WarOutlook(
      breaksTreaty: all.breaksTreaty,
      hasCause: all.hasCause,
      reputationChange: all.reputationChange,
      reputationWithoutCause: all.reputationWithoutCause,
      // What a side that never negotiates thinks leads to nothing.
      opinions: [for (final o in all.opinions) if (DiplomacyRules.negotiates(state, o.player)) o],
    );
  }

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
    String name(String id) => playerNameIn(state, id);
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

  /// Sends [command] and says [done], or why it was refused.
  static void send(BuildContext context, WidgetRef ref, GameCommand command, [String? done]) {
    final error = ref.read(gameControllerProvider).dispatch(command).error;
    final text = error == null ? done : context.t('diplomacy:notPossible', args: {'reason': actionErrorText(error)});
    if (text != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
    }
  }

  /// The relation as a status, not a button: a tinted pill without a
  /// frame, a dot in front of the word ([label]: a shorter word than the status' title).
  static Widget statusPill(DiplomaticStatus s, {String? label}) => Container(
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
          Text(label ?? s.title, style: TextStyle(color: statusColor(s), fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      );

  /// The round sign of a player: its colour and first letter.
  static Widget avatar(String name, Color color, {double size = 38}) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.25),
          border: Border.all(color: color, width: 2),
        ),
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: size * 0.42)),
      );

  static Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Text(text.toUpperCase(),
            style:
                const TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
      );

  static Widget banner(IconData icon, Color color, String text) => Container(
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
}

class _Diplomacy3DState extends ConsumerState<Diplomacy3D> {
  /// The tab the player is on; set when the window opens: the offers when one waits.
  late DiplomacyTab _tab;

  /// The country that is unfolded in the list (one at a time).
  String? _open;

  /// Whether "More about …" of it is shown.
  bool _more = false;

  /// The groups the player has folded; kept while the window is open, also across the tabs.
  final _folded = <DiplomaticStatus>{};

  /// The window's own focus: a search field gives it back here, so that Escape keeps closing the window.
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final state = ref.read(gameStateProvider);
    final waiting = state.diplomacy.proposals.any((p) => p.to == state.currentPlayerId);
    _open = widget.country;
    _tab = waiting && _open == null ? DiplomacyTab.offers : DiplomacyTab.countries;
  }

  void _select(DiplomacyTab tab) => setState(() => _tab = tab);

  /// Unfolds [id] (or folds it again when it is open already).
  void _toggle(String id) => setState(() {
        _open = _open == id ? null : id;
        _more = false;
      });

  /// From "Sent by you": the country, unfolded in the list.
  void _goTo(String id) => setState(() {
        _tab = DiplomacyTab.countries;
        _open = id;
        _more = false;
      });

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    String name(String id) => playerNameIn(state, id);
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
    final waiting = state.diplomacy.proposals.where((p) => p.to == me).length;

    return HudWindow(
      title: context.t('diplomacy:title'),
      icon: Icons.handshake,
      maxWidth: 720,
      focusNode: _focus,
      child: Column(children: [
        _tabs(context, waiting),
        // Whatever tab is open: without a city the game can be lost.
        if (state.roundsToTakeCity(me) != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Diplomacy3D.banner(
                Icons.warning_amber, HudStyle.bad, context.t('diplomacy:noCitySettler', count: state.roundsToTakeCity(me))),
          ),
        // A captured capital counts down: peace and alliances meet it here.
        for (final claim in CapitalPanel.claimsOf(state, me))
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Diplomacy3D.banner(
                Icons.workspace_premium_rounded,
                claim.loser == me ? HudStyle.bad : HudStyle.gold,
                claim.loser == me
                    ? context.t('capital:lost',
                        args: {'holder': name(claim.holder), 'city': CityArea.of(state).nameOf(claim.cityId)},
                        count: CapitalRules.roundsLeft(state, claim))
                    : context.t('capital:holding',
                        args: {'loser': name(claim.loser), 'city': CityArea.of(state).nameOf(claim.cityId)},
                        count: CapitalRules.roundsLeft(state, claim))),
          ),
        Expanded(
          child: switch (_tab) {
            DiplomacyTab.offers =>
              DiplomacyOffersTab(me: me, name: name, colors: colors, onOpenCountry: _goTo),
            DiplomacyTab.countries => DiplomacyCountriesTab(
                me: me,
                others: others,
                name: name,
                colors: colors,
                open: _open,
                more: _more,
                folded: _folded,
                windowFocus: _focus,
                onToggle: _toggle,
                onMore: () => setState(() => _more = !_more),
              ),
            DiplomacyTab.world => DiplomacyWorldTab(me: me, others: others, name: name, colors: colors, windowFocus: _focus),
          },
        ),
      ]),
    );
  }

  Widget _tabs(BuildContext context, int waiting) {
    Widget tab(DiplomacyTab t, String label) {
      final on = _tab == t;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          inMutuallyExclusiveGroup: true,
          child: InkWell(
            key: ValueKey('diplomacy-tab-${t.name}'),
            onTap: () => _select(t),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: on ? HudStyle.gold : Colors.transparent, width: 3))),
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: on ? HudStyle.gold : HudStyle.muted, fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: HudStyle.rim))),
      child: Row(children: [
        tab(DiplomacyTab.offers,
            waiting == 0 ? context.t('diplomacy:tabOffers') : context.t('diplomacy:tabOffersCount', args: {'number': waiting})),
        tab(DiplomacyTab.countries, context.t('diplomacy:tabCountries')),
        tab(DiplomacyTab.world, context.t('diplomacy:tabWorld')),
      ]),
    );
  }
}
