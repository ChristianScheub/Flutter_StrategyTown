// The first tab: how a game is played and how to begin. It also takes the
// place of the former "How to play" popup. The words are codexStart's in the
// translations, every number and price comes from the game's own tables.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../l10n/app_texts.dart';
import '../../../l10n/engine_texts.dart';
import '../../hud/hud_style.dart';
import '../codex_art.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';

/// The autosave of a running game, as the game screen sets its timer.
const autosaveEvery = Duration(minutes: 15);

/// One card of a start page: its words are "codexStart:<page>.<id>.title" and
/// ".text".
class StartStep {
  final String id;

  /// Shown when [art] is null.
  final IconData icon;

  /// The picture of the card.
  final Widget Function(double size)? art;

  /// Where the card leads (left out while nothing is listed there).
  final CodexRef? link;

  /// What it costs.
  final Map<ResourceType, int>? cost;

  /// The values its text is filled with.
  final Map<String, Object?> args;

  const StartStep(this.id, {this.icon = Icons.flag_outlined, this.art, this.link, this.cost, this.args = const {}});
}

class _Page {
  final String id;
  final IconData icon;

  /// The cards are numbered: they are done one after the other.
  final bool numbered;

  /// Rules articles listed at the end.
  final List<String> rules;

  const _Page(this.id, this.icon, {this.numbered = false, this.rules = const []});
}

const _pages = [
  _Page('welcome', Icons.waving_hand_outlined, rules: ['turns']),
  _Page('firstRounds', Icons.flag_outlined, numbered: true, rules: ['cities']),
  _Page('economy', Icons.agriculture_rounded, rules: ['cities', 'events']),
  _Page('research', Icons.science_outlined, numbered: true, rules: ['eras']),
  _Page('army', Icons.shield_outlined, rules: ['combat', 'veterans', 'borders']),
  _Page('winning', Icons.emoji_events_outlined, rules: ['victory', 'diplomacy']),
];

/// Every start page, by id, in the order of the list.
List<String> get startPages => [for (final p in _pages) p.id];

/// The cards of the start page [id]; [context] names what is in their texts.
List<StartStep> startSteps(String id, BuildContext context) {
  StartStep unit(String id, UnitType type, {Map<String, Object?> args = const {}}) => StartStep(id,
      art: (size) => CodexArt.unit(type, size: size),
      link: CodexRef.unit(type),
      cost: UnitProfile.of(type).trainers.firstOrNull?.cost,
      args: args);
  StartStep building(String id, BuildingType type, {Map<String, Object?> args = const {}}) => StartStep(id,
      art: (size) => CodexArt.building(type, size: size),
      link: CodexRef.building(type),
      cost: baseBuildingCosts[type],
      args: args);
  final towerRange = DefensiveTower.create(const Position(x: 0, y: 0), ownerID: '').attackRange;
  return switch (id) {
    'welcome' => [
        const StartStep('round', icon: Icons.hourglass_bottom_rounded),
        const StartStep('goal', icon: Icons.emoji_events_outlined),
        const StartStep('tap', icon: Icons.touch_app_rounded),
        StartStep('save', icon: Icons.save_outlined, args: {'minutes': autosaveEvery.inMinutes}),
      ],
    'firstRounds' => [
        StartStep('found',
            art: (size) => CodexArt.unit(UnitType.settler, size: size), link: CodexRef.unit(UnitType.settler)),
        unit('farmer', UnitType.farmer),
        const StartStep('harvest', icon: Icons.back_hand_outlined),
        building('farm', BuildingType.farm),
        unit('lumberjack', UnitType.lumberjack),
        unit('architect', UnitType.architect),
        building('tower', BuildingType.defensiveTower, args: {'range': towerRange}),
      ],
    'economy' => [
        unit('upkeep', UnitType.farmer),
        unit('miner', UnitType.miner),
        building('producers', BuildingType.mine),
        building('growth', BuildingType.cityCenter),
        building('people', BuildingType.housing),
      ],
    'research' => [
        unit('architect', UnitType.architect),
        building('library', BuildingType.library),
        building('university', BuildingType.university),
        const StartStep('choose', icon: Icons.science_outlined),
        StartStep('eras',
            icon: Icons.account_balance_outlined, args: {'share': (TechTree.eraProgress * 100).round()}),
      ],
    'army' => [
        building('tower', BuildingType.defensiveTower, args: {'range': towerRange}),
        unit('commander', UnitType.commander),
        building('barracks', BuildingType.barracks),
        unit('matchups', UnitType.soldierTroop),
        const StartStep('upgrade', icon: Icons.upgrade_rounded),
      ],
    'winning' => [
        const StartStep('conquest', icon: Icons.flag_outlined),
        StartStep('homeless',
            icon: Icons.home_outlined, args: {'rounds': GameState.homelessLimit}),
        StartStep('science',
            icon: Icons.science_outlined,
            link: const CodexRef.tech(ResearchRules.victoryTech),
            args: {'tech': TechTree.standard.byId(ResearchRules.victoryTech)!.nameIn(context)}),
        const StartStep('allies', icon: Icons.handshake_outlined),
      ],
    _ => const [],
  };
}

/// The start tab.
class StartSection extends CodexSection {
  const StartSection();

  @override
  CodexTab get tab => CodexTab.start;

  @override
  IconData get icon => Icons.school_outlined;

  @override
  List<CodexEntry> entries(CodexContext c) {
    final context = c.strings.context;
    return [
      for (final page in _pages)
        CodexEntry(
          ref: CodexRef(CodexTab.start, page.id),
          title: context.t('codexStart:${page.id}.title'),
          subtitle: context.t('codexStart:${page.id}.subtitle'),
          text: context.t('codexStart:${page.id}.intro', args: _introArgs(page.id)),
          art: (size) => Icon(page.icon, size: size * 0.6, color: HudStyle.gold),
        ),
    ];
  }

  static Map<String, Object?> _introArgs(String id) {
    if (id != 'economy') return const {};
    final stock = ResourcesCollection.initial();
    return {for (final r in ResourceType.values) r.name: stock.getAmount(r)};
  }

  @override
  Widget page(CodexContext c, CodexEntry entry) =>
      _StartPage(codex: c, entry: entry, page: _pages.firstWhere((p) => p.id == entry.ref.id));
}

class _StartPage extends StatelessWidget {
  final CodexContext codex;
  final CodexEntry entry;
  final _Page page;

  const _StartPage({required this.codex, required this.entry, required this.page});

  @override
  Widget build(BuildContext context) {
    final steps = startSteps(page.id, context);
    final rules = [
      for (final id in page.rules)
        if (codex.find(CodexRef.rule(id)) case final rule?) rule,
    ];
    final next = _pages.indexOf(page) + 1;
    final onFirstSteps = codex.onFirstSteps;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CodexHero(wide: codex.wide, art: entry.art, title: entry.title, text: entry.text),
      const SizedBox(height: 14),
      for (final (i, step) in steps.indexed) _card(context, step, number: page.numbered ? i + 1 : null),
      if (onFirstSteps != null && (page.id == 'welcome' || page.id == 'firstRounds'))
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('howToFirstSteps'),
            onPressed: onFirstSteps,
            icon: const Icon(Icons.flag_outlined),
            label: Text(context.t('codexStart:firstSteps')),
          ),
        ),
      if (rules.isNotEmpty)
        CodexBlock(
          context.t('codexStart:readMore'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final rule in rules)
              CodexLink(
                key: ValueKey('codex-link-${rule.ref.id}'),
                art: rule.art(34),
                kicker: context.t('codexRules:tab'),
                title: rule.title,
                onTap: () => codex.open(rule.ref),
              ),
          ]),
        ),
      if (next < _pages.length)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const ValueKey('codexStartNext'),
              onPressed: () => codex.open(CodexRef(CodexTab.start, _pages[next].id)),
              icon: const Icon(Icons.arrow_forward),
              label: Text(context.t('codexStart:next',
                  args: {'page': context.t('codexStart:${_pages[next].id}.title')})),
            ),
          ),
        ),
    ]);
  }

  Widget _card(BuildContext context, StartStep step, {int? number}) {
    final link = step.link != null && codex.find(step.link!) != null ? step.link : null;
    final title = context.t('codexStart:${page.id}.${step.id}.title', args: step.args);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: codexCard,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('codex-step-${step.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: link == null ? null : () => codex.open(link),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CodexDisc(
                size: 46,
                child: step.art?.call(38) ?? Icon(step.icon, size: 22, color: HudStyle.gold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(number == null ? title : '$number. $title',
                      style: const TextStyle(color: HudStyle.gold, fontSize: 14.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(context.t('codexStart:${page.id}.${step.id}.text', args: step.args),
                      style: const TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.35)),
                  if (step.cost != null) ...[const SizedBox(height: 6), CodexCost(step.cost!)],
                ]),
              ),
              if (link != null)
                const Padding(
                    padding: EdgeInsets.only(left: 4, top: 12),
                    child: Icon(Icons.chevron_right, color: HudStyle.gold, size: 20)),
            ]),
          ),
        ),
      ),
    );
  }
}
