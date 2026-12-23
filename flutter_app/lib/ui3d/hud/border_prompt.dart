import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'diplomacy_3d.dart';

String _tr(BuildContext? context, String key, {Map<String, Object> args = const {}}) => context != null
    ? context.t(key, args: args)
    : AppTexts.forLocale(const Locale('en')).t(key, variables: {...args});

/// The question before a unit crosses the land of a player it is at peace with (concept ConceptBorder.md, D-23): their land is
/// closed to it, and the way over leads through a declaration of war. `MoveUnit` never declares a war by itself; the player says
/// yes here, then the app sends `DeclareWar` for each owner and the move. The question is the one of the diplomacy window (their
/// allies, the armies, what a war costs) with the border as its reason.
abstract final class BorderPrompt {
  /// What a tap on [target] means for the units [chosen] (the unit or the troop that is selected): the unit that leads and the
  /// owners it needs a war with, or null when the tap is no such order: not the human player's turn, a unit that can walk or
  /// attack there, or a way that the border is not the only thing in the way of this round.
  static ({Unit lead, Set<String> owners})? orderFor(GameState state, List<Unit> chosen, Position target) {
    if (!state.isCurrentPlayerHuman || chosen.isEmpty) return null;
    final units = [
      for (final u in chosen)
        if (u.ownerID == state.currentPlayerId && u.canAct && !state.isEmbarked(u.id) && u.position != target) u,
    ];
    if (units.isEmpty) return null;
    // A unit that can walk there (or attack there) makes it a plain order for the troop.
    if (units.any((u) => MovementRules.isValidMove(state, u, target) || CombatRules.canAttack(state, u, target))) return null;
    for (final u in units) {
      final owners = BorderCrossing.ownersToCrossNow(state, u, target);
      if (owners.isNotEmpty) return (lead: u, owners: owners);
    }
    return null;
  }

  /// The covert way over the closed land (arsenal concept 6.2.3, stage 2): offered when every unit that goes is a stealth unit and the lead has a way
  /// to [target] with the covert flag. The hint says what the detectors that the player can see make of the way (`StealthRules.detectionRisk` on
  /// the perceived game); null when there is no such way.
  static ({String label, String hint})? covertFor(GameState state, List<Unit> chosen, Position target) {
    final units = [
      for (final u in chosen)
        if (u.ownerID == state.currentPlayerId && u.canAct && !state.isEmbarked(u.id) && u.position != target) u,
    ];
    if (units.isEmpty || units.any((u) => u.spec.stealth == null)) return null;
    // The confirmation is built from the live game. Filter both the route
    // and its risk so hidden units cannot change the offer or its wording.
    final known = Perception.of(state, state.currentPlayerId);
    final path = PathFinder.path(known, units.first, target, covert: true);
    if (path == null) return null;
    final risk = StealthRules.detectionRisk(known, units.first, path);
    final hint = risk == 0
        ? 'Go covert: no war is declared. No detector that you can see covers the way.'
        : 'Go covert: no war is declared. $risk detector${risk == 1 ? '' : 's'} that you can see cover${risk == 1 ? 's' : ''} the way: '
            'if the unit is found it is put out of their land and they may take offence.';
    return (label: 'Go covert', hint: hint);
  }

  /// The words of the question for [owner] ([others]: the other owners in the way; [units]: how many units go).
  static String question(GameState state, String owner, Set<String> others, int units, [BuildContext? context]) {
    String name(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final rest = (others.toList()..sort()).where((id) => id != owner).map(name).toList();
    final over = rest.isEmpty ? '' : _tr(context, 'borderPrompt:over', args: {'names': rest.join(_tr(context, 'borderPrompt:and'))});
    final broken = DiplomacyRules.breaksTreaty(state, state.currentPlayerId, owner)
        ? _tr(context, 'borderPrompt:broken', args: {'name': name(owner)})
        : '';
    final args = {'name': name(owner), 'over': over, 'broken': broken};
    return units == 1
        ? _tr(context, 'borderPrompt:question', args: args)
        : _tr(context, 'borderPrompt:questionUnits', args: {...args, 'units': units});
  }

  /// The terms of the offer "let me cross your land": a right of passage (ten rounds, alone in its deal).
  static const passageTerms = DealTerms(passage: true, rounds: DealRules.passageRounds);

  /// Whether [me] may offer [other] a right of passage now: the very question the proposal command asks (the deal
  /// rules, no offer of a deal to them that still waits for an answer).
  static bool canOfferPassage(GameState state, String me, String other) =>
      DiplomacyRules.propose(state, me, other, ProposalKind.deal, terms: passageTerms).ok;

  /// Asks, for each of [owners] in the order of their ids, whether to go to war for the way; true when the answer is yes to every
  /// one (nothing is declared before; one no ends it). With [onOffer] and a single owner the question also has the button "Propose
  /// right of passage" (where the rules allow the offer): it calls [onOffer] and ends the question with a no. With several owners
  /// the way needs a war with each, and an offer to one of them would not open it: no button then.
  static Future<bool> ask(BuildContext context, WidgetRef ref, GameState state, Set<String> owners,
      {int units = 1, void Function(String owner)? onOffer, ({String label, String hint})? covert, VoidCallback? onCovert, Offset? anchor}) async {
    final me = state.currentPlayerId;
    String name(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    for (final id in owners.toList()..sort()) {
      if (!context.mounted) return false;
      final yes = await Diplomacy3D.confirmWar(context, name(id),
          intro: question(state, id, owners, units, context),
          facts: Diplomacy3D.warFacts(state, me, id),
          nameOf: name,
          outlook: Diplomacy3D.warOutlook(ref, state, me, id),
          confirmLabel: context.t('borderPrompt:declareAndGo'),
          anchor: anchor,
          alternative: onOffer != null && owners.length == 1 && canOfferPassage(state, me, id)
              ? (label: context.t('borderPrompt:passage'), onPressed: () => onOffer(id))
              : null,
          covert: covert != null && onCovert != null ? (label: covert.label, hint: covert.hint, onPressed: onCovert) : null);
      if (!yes) return false;
    }
    return true;
  }

  /// Declares war on every one of [owners], in the order of their ids, through [dispatch]: all or none as far as the rules can say
  /// beforehand (every declaration is checked against [state] first, and nothing is sent when one would be refused). Returns the
  /// players war was declared on and, when a declaration still failed, who it was.
  static ({List<String> declared, String? failed}) declare(
      GameState state, String me, Set<String> owners, ActionResult Function(GameCommand) dispatch) {
    final ids = owners.toList()..sort();
    for (final id in ids) {
      if (DiplomacyRules.declareWarError(state, me, id) != null) return (declared: const [], failed: id);
    }
    final declared = <String>[];
    for (final id in ids) {
      if (!dispatch(DeclareWar(me, id)).ok) return (declared: declared, failed: id);
      declared.add(id);
    }
    return (declared: declared, failed: null);
  }
}
