// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';

/// The game as it was before the player at the screen gave up, as long as that can still be taken back (the end screen
/// offers it); null: there is nothing to take back.
final giveUpUndoProvider = StateProvider<GameState?>((ref) => null);

/// What the player picked in the sheet of the ways out.
enum GiveUpChoice { showCity, chooseCapital, giveUp }

/// The sheets of giving up (see [SurrenderRules]).
abstract final class GiveUpSheets {
  /// The ways out of the countdown [claim] against [me], with what each needs. [theirs]: the fighters of the holder the
  /// player can see at the old capital; [mine]: the own ones. Null: closed.
  static Future<GiveUpChoice?> options(BuildContext context,
          {required GameState state, required CapitalClaim claim, required int theirs, required int mine}) =>
      _show<GiveUpChoice>(context, (context) => _Options(state: state, claim: claim, theirs: theirs, mine: mine));

  /// The question every way of giving up ends in; true: give up.
  static Future<bool> confirm(BuildContext context, GameState state, String me) async =>
      await _show<bool>(context, (context) => _Confirm(state: state, me: me)) ?? false;

  /// Which of the own cities becomes the capital; null: none.
  static Future<CityCenter?> chooseCity(BuildContext context, GameState state, String me) =>
      _show<CityCenter>(context, (context) {
        final area = CityArea.of(state);
        final cities = CapitalRules.nameableCities(state, me).toList()..sort((a, b) => b.level.compareTo(a.level));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Title(context.t('giveUp:chooseTitle'), icon: Icons.location_city),
          for (final city in cities)
            ListTile(
              key: ValueKey('give-up-city-${city.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(area.nameOf(city.id), style: const TextStyle(color: HudStyle.text)),
              subtitle: Text(context.t('giveUp:cityLevel', args: {'level': city.level}),
                  style: const TextStyle(color: HudStyle.muted)),
              onTap: () => Navigator.of(context).pop(city),
            ),
        ]);
      });

  static Future<T?> _show<T>(BuildContext context, WidgetBuilder content) => showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (sheet) => HudStyle.themed(
          context,
          Container(
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            decoration: HudStyle.box(radius: 18, color: HudStyle.panelSolid),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: HudStyle.muted, borderRadius: BorderRadius.circular(2))),
              // (rows draw their touch on a Material: without one of their own the panel would hide it)
              Flexible(
                  child: Material(
                      type: MaterialType.transparency, child: SingleChildScrollView(child: Builder(builder: content)))),
            ]),
          ),
        ),
      );
}

class _Title extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;

  const _Title(this.text, {required this.icon, this.color = HudStyle.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w800))),
        ]),
      );
}

Widget _words(String text, {Color color = HudStyle.muted, double size = 14}) =>
    Text(text, style: TextStyle(color: color, fontSize: size, height: 1.35));

/// The button that gives up, in every sheet the last one and never the one in focus.
Widget _danger(String label, VoidCallback onPressed, {required Key key}) => OutlinedButton(
      key: key,
      style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: HudStyle.bad,
          side: BorderSide(color: HudStyle.bad.withValues(alpha: 0.7))),
      onPressed: onPressed,
      child: Text(label),
    );

class _Confirm extends StatelessWidget {
  final GameState state;
  final String me;

  const _Confirm({required this.state, required this.me});

  @override
  Widget build(BuildContext context) {
    String nameOf(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final mission = state.scenario?.objectives != null;
    final alone = SurrenderRules.others(state, me).isEmpty;
    final heir = SurrenderRules.heir(state, me);
    final title = mission
        ? context.t('giveUp:titleMission')
        : (alone ? context.t('giveUp:title') : context.t('giveUp:titleAs', args: {'name': nameOf(me)}));
    final body = mission
        ? context.t('giveUp:bodyMission')
        : alone
            ? context.t('giveUp:body')
            : heir != null
                ? context.t('giveUp:bodyHeir', args: {'name': nameOf(me), 'holder': nameOf(heir)})
                : context.t('giveUp:bodyComputer', args: {'name': nameOf(me)});
    return Column(key: const ValueKey('give-up-confirm'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Title(title, icon: Icons.flag),
      _words(body),
      const SizedBox(height: 16),
      FilledButton(
        key: const ValueKey('give-up-keep'),
        autofocus: true,
        style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
        onPressed: () => Navigator.of(context).pop(false),
        child: Text(context.t('giveUp:keep')),
      ),
      const SizedBox(height: 12),
      _danger(context.t('giveUp:confirm'), () => Navigator.of(context).pop(true), key: const ValueKey('give-up-yes')),
    ]);
  }
}

class _Options extends StatelessWidget {
  final GameState state;
  final CapitalClaim claim;
  final int theirs, mine;

  const _Options({required this.state, required this.claim, required this.theirs, required this.mine});

  @override
  Widget build(BuildContext context) {
    final me = claim.loser;
    final city = CityArea.of(state).nameOf(claim.cityId);
    final holder = state.playerManager.getPlayer(claim.holder)?.name ?? claim.holder;
    final price = CapitalRules.moveCost(state, me);
    final stores = state.getPlayerResources(me);
    final prospect = CapitalRules.prospect(state, me, claim);
    final canChoose = prospect == CapitalProspect.payable &&
        CapitalRules.nameableCities(state, me)
            .any((c) => BuildRules.moveCapitalError(state, me, c.id) == null);
    final status = switch (prospect) {
      CapitalProspect.payable => canChoose ? 'giveUp:payable' : 'giveUp:foundFirst',
      CapitalProspect.inReach => 'giveUp:inReach',
      CapitalProspect.outOfReach => 'giveUp:outOfReach',
      CapitalProspect.noCity => 'giveUp:noCity',
    };
    final hopeless = prospect == CapitalProspect.outOfReach || prospect == CapitalProspect.noCity;
    return Column(key: const ValueKey('give-up-options'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Title(context.t('giveUp:roundsLeft', count: CapitalRules.roundsLeft(state, claim)),
          icon: Icons.workspace_premium_rounded, color: HudStyle.bad),
      _words(context.t('giveUp:goesTo', args: {'holder': holder})),
      _Card(icon: Icons.my_location, title: context.t('giveUp:takeBack', args: {'city': city}), children: [
        _words('${context.t('giveUp:theirs', count: theirs)} ${context.t('giveUp:yours', args: {'count': mine})}', size: 13),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('give-up-show'),
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.of(context).pop(GiveUpChoice.showCity),
            child: Text(context.t('giveUp:showOnMap')),
          ),
        ),
      ]),
      _Card(icon: Icons.location_city, title: context.t('giveUp:newCapital'), children: [
        for (final MapEntry(key: type, value: need) in price.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              SizedBox(width: 52, child: _words(type.nameIn(context), size: 12)),
              const SizedBox(width: 4),
              Expanded(
                child: LinearProgressIndicator(
                  value: (stores.getAmount(type) / need).clamp(0, 1).toDouble(),
                  minHeight: 6,
                  color: stores.getAmount(type) >= need ? HudStyle.good : HudStyle.gold,
                  backgroundColor: const Color(0x22FFFFFF),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 84),
                child: Text('${shortAmount(stores.getAmount(type))} / ${shortCost(need)}',
                    textAlign: TextAlign.right, style: const TextStyle(color: HudStyle.text, fontSize: 12)),
              ),
            ]),
          ),
        const SizedBox(height: 2),
        _words(context.t(status), size: 13, color: hopeless ? HudStyle.bad : HudStyle.text),
        if (canChoose)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton(
              key: const ValueKey('give-up-choose'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.of(context).pop(GiveUpChoice.chooseCapital),
              child: Text(context.t('giveUp:chooseCity')),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      _danger(context.t('giveUp:menu'), () => Navigator.of(context).pop(GiveUpChoice.giveUp),
          key: const ValueKey('give-up-options-yes')),
    ]);
  }
}

class _Card extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _Card({required this.icon, required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
            color: const Color(0xFF18212F),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: HudStyle.rim)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 20, color: HudStyle.gold),
            const SizedBox(width: 8),
            Expanded(
                child: Text(title,
                    style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 6),
          ...children,
        ]),
      );
}
