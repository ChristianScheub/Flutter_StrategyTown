// The page of one unit: values, what it can do, what it costs, what it is
// good against, its upgrade line and where it comes from. The numbers are the
// view-model's ([UnitProfile]), the words codexUnits' in the translations.
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../l10n/app_texts.dart';
import '../../../l10n/engine_texts.dart';
import '../../hud/hud_style.dart';
import '../../hud/unit_counter_lines.dart';
import '../codex_art.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';

/// From this width the page stands in two columns.
const _twoColumnsFrom = 560.0;

class UnitPage extends StatelessWidget {
  final CodexContext codex;
  final CodexEntry entry;
  final UnitType type;

  const UnitPage({super.key, required this.codex, required this.entry, required this.type});

  @override
  Widget build(BuildContext context) {
    final p = UnitProfile.of(type);
    final radius = UnitSpecs.of(type).radius;
    final s = codex.strings;
    final unlocked = entry.unlocked;
    final pills = [
      for (final note in p.notes) _note(context, note),
      if (radius > 0) CodexPill(context.t('codexUnits:ability.airBase', args: {'value': radius})),
      for (final g in p.gathers.entries)
        CodexPill(context
            .t('codexUnits:ability.gathers', args: {'amount': g.value, 'resource': g.key.wordIn(context)})),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CodexHero(
        wide: codex.wide,
        art: entry.art,
        title: entry.title,
        pills: [CodexPill(entry.group), CodexPill(s.era(entry.era!))],
        status: unlocked == null
            ? null
            : unlocked
                ? (Icons.check_circle, HudStyle.good, s.available)
                : (Icons.lock_outline, HudStyle.gold, entry.needs == null ? s.locked : s.needsResearch(entry.needs!)),
        text: entry.text,
      ),
      if (UnitSpecs.of(type).role case final role when role != CombatRole.none)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(alignment: Alignment.centerLeft, child: _typeChip(context, role)),
        ),
      CodexBlock(
        context.t('codexUnits:baseValues'),
        trailing: _upkeepNow(context, p),
        child: CodexStatGrid(columns: codex.wide ? 6 : 3, stats: _stats(context, p)),
      ),
      if (pills.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 6, runSpacing: 6, children: pills)),
      LayoutBuilder(builder: (context, box) {
        final cost = _costBlock(context, p);
        final matchups = _matchupBlock(context, p);
        final upgrade = _upgradeBlock(context, p);
        final connected = _connectedBlock(context, p);
        Widget column(List<Widget?> blocks) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks.nonNulls.toList());
        // Without a matchup or a line the left column would be empty.
        if (box.maxWidth < _twoColumnsFrom || (matchups == null && upgrade == null)) {
          return column([cost, matchups, upgrade, connected]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: column([matchups, upgrade])),
          const SizedBox(width: 20),
          Expanded(child: column([cost, connected])),
        ]);
      }),
    ]);
  }

  /// The type of the unit; a tap explains it.
  Widget _typeChip(BuildContext context, CombatRole role) => OutlinedButton(
        key: const ValueKey('codex-unit-type'),
        style: OutlinedButton.styleFrom(
            foregroundColor: HudStyle.gold,
            side: const BorderSide(color: Color(0x66E3C27E)),
            minimumSize: const Size(0, HudStyle.touch),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
        onPressed: () => codex.open(CodexRef.counterTypes(role)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
              child: Text(context.t('codexUnits:type', args: {'type': role.nameIn(context)}),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
          const Icon(Icons.chevron_right, size: 18),
        ]),
      );

  /// What the player of the running game pays for it each round, where that is not the base value.
  String? _upkeepNow(BuildContext context, UnitProfile p) {
    final state = codex.state;
    if (state == null || p.upkeep == 0) return null;
    final share = ResearchRules.upkeepFactor(state, state.currentPlayerId);
    if (share == 1) return null;
    // (two digits at most, without zeros at the end)
    final value = (p.upkeep * share).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    final comma = Localizations.localeOf(context).languageCode == 'de';
    return context.t('codexUnits:upkeepNow', args: {'value': comma ? value.replaceAll('.', ',') : value});
  }

  List<(IconData, String, String)> _stats(BuildContext context, UnitProfile p) => [
        if (p.attack != null) (Icons.gps_fixed, '${p.attack}', context.t('codexUnits:stat.attack')),
        if (p.defence != null) (Icons.shield_outlined, '${p.defence}', context.t('codexUnits:stat.defence')),
        // A missile has nothing to lose but itself.
        if (p.health > 1) (Icons.favorite_border, '${p.health}', context.t('codexUnits:stat.health')),
        if (p.range != null) (Icons.straighten, '${p.range}', context.t('codexUnits:stat.range')),
        (Icons.directions_walk, '${p.actions}', context.t('codexUnits:stat.actions')),
        (Icons.restaurant, '${p.upkeep}', context.t('codexUnits:stat.upkeep')),
        if (p.sight != null) (Icons.visibility_outlined, '${p.sight}', context.t('codexUnits:stat.sight')),
        if (UnitSpecs.of(type).radius case final radius when radius > 0)
          (Icons.radar_outlined, '$radius', context.t('codexUnits:stat.radius')),
      ];

  Widget _note(BuildContext context, UnitNote note) {
    final args = {'value': note.value, 'share': (CombatSystem.splashShare * 100).round()};
    final (text, icon, tone) = switch (note.ability) {
      UnitAbility.foundsCity => (context.t('codexUnits:ability.foundsCity'), Icons.location_city, HudStyle.good),
      UnitAbility.laysMines => (context.t('codexUnits:ability.laysMines'), Icons.brightness_7_outlined, null),
      UnitAbility.clearsMines => (context.t('codexUnits:ability.clearsMines'), Icons.cleaning_services, null),
      UnitAbility.stealsTechnology => (
          context.t('codexUnits:ability.stealsTechnology', args: args),
          Icons.science_outlined,
          null
        ),
      UnitAbility.buildsDams => (context.t('codexUnits:ability.buildsDams'), Icons.water, null),
      UnitAbility.wrecksBuildings => (
          context.t('codexUnits:ability.wrecksBuildings', args: args),
          Icons.domain_disabled_outlined,
          HudStyle.good
        ),
      UnitAbility.cannotHarmBuildings => (context.t('codexUnits:ability.cannotHarmBuildings'), Icons.block, null),
      UnitAbility.capturesBuildings => (
          context.t('codexUnits:ability.capturesBuildings'),
          Icons.flag_outlined,
          HudStyle.good
        ),
      UnitAbility.cannotCapture => (context.t('codexUnits:ability.cannotCapture'), Icons.block, null),
      UnitAbility.hitsAir => (context.t('codexUnits:ability.hitsAir'), Icons.flight, HudStyle.good),
      UnitAbility.areaAttack => (context.t('codexUnits:ability.areaAttack', args: args), Icons.blur_circular, null),
      UnitAbility.nuclearBlast => (context.t('codexUnits:ability.nuclearBlast', args: args), Icons.blur_circular, null),
      UnitAbility.needsManhattanProject => (
          context.t('codexUnits:ability.needsManhattanProject'),
          Icons.lock_outline,
          null
        ),
      UnitAbility.usedUp => (context.t('codexUnits:ability.usedUp', args: args), Icons.looks_one_outlined, null),
      UnitAbility.cruiseMissile => (context.t('codexUnits:ability.cruiseMissile'), Icons.trending_flat, null),
      UnitAbility.ballisticMissile => (context.t('codexUnits:ability.ballisticMissile'), Icons.north_east, null),
      UnitAbility.hidden => (context.t('codexUnits:ability.hidden'), Icons.visibility_off_outlined, null),
      UnitAbility.crossesBorders => (context.t('codexUnits:ability.crossesBorders'), Icons.fence, null),
      UnitAbility.findsStealth => (context.t('codexUnits:ability.findsStealth', count: note.value, args: args), Icons.radar, null),
      UnitAbility.detectsSubmarines => (context.t('codexUnits:ability.detectsSubmarines', args: args), Icons.radar, null),
      UnitAbility.detectsStealthAircraft => (
          context.t('codexUnits:ability.detectsStealthAircraft', args: args),
          Icons.radar,
          null
        ),
      UnitAbility.detectsInfiltrators => (
          context.t('codexUnits:ability.detectsInfiltrators', args: args),
          Icons.radar,
          null
        ),
      UnitAbility.carries => (context.t('codexUnits:ability.carries', args: args), Icons.inventory_2_outlined, null),
      UnitAbility.dropsFar => (context.t('codexUnits:ability.dropsFar', args: args), Icons.paragliding, null),
      UnitAbility.landsReady => (context.t('codexUnits:ability.landsReady'), Icons.sailing_outlined, null),
      UnitAbility.swims => (context.t('codexUnits:ability.swims'), Icons.pool_outlined, null),
      UnitAbility.needsRunway => (context.t('codexUnits:ability.needsRunway'), Icons.flight_land, null),
      UnitAbility.airbase => (context.t('codexUnits:ability.airbase', args: args), Icons.flight_land, null),
    };
    return CodexPill(text, icon: icon, tone: tone);
  }

  Widget? _costBlock(BuildContext context, UnitProfile p) {
    if (p.trainers.isEmpty) return null;
    // Buildings that ask the same price stand in one line.
    final prices = <String, (Map<ResourceType, int>, List<String>)>{};
    for (final t in p.trainers) {
      final name = t.building.nameIn(context);
      final where =
          t.level > 1
              ? context.t('codexUnits:level', args: {'building': name, 'level': t.level})
              : t.building == BuildingType.cityCenter && CityCenter.hired.contains(type)
                  ? context.t('codexUnits:withTech', args: {'building': name, 'tech': techNameIn(context, 'mercenaries')})
                  : name;
      prices.putIfAbsent('${t.cost}', () => (t.cost, [])).$2.add(where);
    }
    return CodexBlock(
      context.t('codexUnits:cost'),
      trailing: context.t('codexUnits:costNote'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (cost, where) in prices.values)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: CodexCost(cost, note: where.join(' · '))),
      ]),
    );
  }

  Widget? _matchupBlock(BuildContext context, UnitProfile p) {
    if (p.strongAgainst.isEmpty && p.weakAgainst.isEmpty && p.counteredBy.isEmpty) return null;
    Widget side(String title, Color tone, List<UnitMatchup> lines) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(color: tone, fontSize: 12.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          if (lines.isEmpty)
            Text(context.t('codexUnits:nothing'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          for (final m in lines) _matchup(context, m, tone),
        ]);
    return CodexBlock(
      context.t('codexUnits:matchups'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (p.strongAgainst.isNotEmpty || p.weakAgainst.isNotEmpty)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: side(context.t('codexUnits:strongAgainst'), HudStyle.good, p.strongAgainst)),
            const SizedBox(width: 14),
            Expanded(child: side(context.t('codexUnits:weakAgainst'), HudStyle.bad, p.weakAgainst)),
          ]),
        if (p.counteredBy.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(context.t('codexUnits:counteredBy'),
              style: const TextStyle(color: HudStyle.bad, fontSize: 12.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in p.counteredBy)
              m.role != null
                  ? _toType(
                      'counter-by-${m.role!.name}',
                      m.role!,
                      CodexPill(context.t('codexUnits:counter',
                          args: {'role': m.role!.nameIn(context), 'factor': _factor(m)})),
                    )
                  : CodexPill(context.t('codexUnits:counter', args: {
                      'role': m.only.map((t) => t.nameIn(context)).join(', '),
                      'factor': _factor(m),
                    })),
          ]),
        ],
      ]),
    );
  }

  static String _factor(UnitMatchup m) => UnitCounterLines.factorText(m.factor);

  Widget _matchup(BuildContext context, UnitMatchup m, Color tone) {
    final example = m.example;
    final name = m.role?.nameIn(context) ??
        switch (m.domain!) {
          UnitDomain.land => context.t('codexUnits:domain.land'),
          UnitDomain.water => context.t('codexUnits:domain.water'),
          UnitDomain.air => context.t('codexUnits:domain.air'),
        };
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        CodexDisc(
          size: 30,
          child: example != null
              ? CodexArt.unit(example, size: 25)
              : Icon(
                  switch (m.domain) {
                    UnitDomain.water => Icons.sailing_outlined,
                    UnitDomain.air => Icons.flight,
                    _ => Icons.terrain,
                  },
                  size: 17,
                  color: HudStyle.muted),
        ),
        const SizedBox(width: 7),
        Expanded(child: Text(name, style: const TextStyle(color: HudStyle.text, fontSize: 12.5))),
        const SizedBox(width: 4),
        Text(context.t('codexUnits:factor', args: {'factor': _factor(m)}),
            style: TextStyle(color: tone, fontSize: 13, fontWeight: FontWeight.w800)),
      ]),
    );
    final role = m.role;
    return role == null ? row : _toType('counter-${role.name}', role, row);
  }

  /// A matchup that leads to the type it names.
  Widget _toType(String key, CombatRole role, Widget child) => InkWell(
        key: ValueKey(key),
        borderRadius: BorderRadius.circular(10),
        onTap: () => codex.open(CodexRef.counterTypes(role)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch, minWidth: HudStyle.touch),
          child: Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: child),
        ),
      );

  /// The generations in one row; a longer line goes on in the next one, so that the names keep their room.
  static int _stepsInRow(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 15 ? 2 : 4;

  Widget? _upgradeBlock(BuildContext context, UnitProfile p) {
    if (p.upgradeLine.length < 2 && p.predecessors.isEmpty) return null;
    final next = p.successor;
    final line = p.upgradeLine;
    final width = math.min(line.length, _stepsInRow(context));
    // (with one predecessor it stands in the line)
    final several = p.predecessors.length > 1;
    return CodexBlock(
      context.t('codexUnits:upgradePath'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (several) ...[
          Text(context.t('codexUnits:upgradedFrom'),
              style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final t in p.predecessors) _predecessor(context, t)]),
          const SizedBox(height: 10),
        ],
        if (line.length > 1)
          for (var start = 0; start < line.length; start += width)
            Padding(
              padding: EdgeInsets.only(top: start == 0 ? 0 : 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var i = start; i < start + width; i++) ...[
                  if (i > 0)
                    Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: Icon(Icons.arrow_forward,
                            size: 14, color: i < line.length ? HudStyle.muted : Colors.transparent)),
                  Expanded(child: i < line.length ? _step(context, line[i]) : const SizedBox()),
                ],
              ]),
            ),
        if (next != null && p.upgradeCost.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(context.t('codexUnits:upgradeTo', args: {'unit': next.nameIn(context)}),
              style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          CodexCost(p.upgradeCost),
          const SizedBox(height: 2),
          Text(context.t('codexUnits:upgradeWhere', args: {'reach': UnitUpgradeRules.baseReach}),
              style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
        ],
      ]),
    );
  }

  Widget _predecessor(BuildContext context, UnitType from) => InkWell(
        key: ValueKey('codex-from-${from.name}'),
        borderRadius: BorderRadius.circular(24),
        onTap: () => codex.open(CodexRef.unit(from)),
        child: Container(
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
          decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              border: Border.all(color: const Color(0x26FFFFFF)),
              borderRadius: BorderRadius.circular(24)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CodexDisc(size: 32, child: CodexArt.unit(from, size: 27)),
            const SizedBox(width: 8),
            Flexible(
                child: Text(from.nameIn(context),
                    style: const TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w600))),
          ]),
        ),
      );

  Widget _step(BuildContext context, UnitType step) {
    final here = step == type;
    return InkWell(
      key: ValueKey('codex-upgrade-${step.name}'),
      borderRadius: BorderRadius.circular(10),
      onTap: here ? null : () => codex.open(CodexRef.unit(step)),
      child: Column(children: [
        CodexDisc(size: 50, ring: here ? HudStyle.gold : null, child: CodexArt.unit(step, size: 41)),
        const SizedBox(height: 4),
        Text(step.nameIn(context),
            textAlign: TextAlign.center,
            maxLines: 3,
            style: TextStyle(
                color: here ? HudStyle.gold : HudStyle.text, fontSize: 11.5, fontWeight: FontWeight.w700)),
        Text(EraRules.romanOf(UnitCatalog.eraOf(step)),
            style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
      ]),
    );
  }

  Widget? _connectedBlock(BuildContext context, UnitProfile p) {
    final tech = UnitCatalog.unlockerOf(type);
    Widget building(BuildingType b, String kicker) => CodexLink(
          key: ValueKey('codex-link-${b.name}'),
          art: CodexArt.building(b, size: 34),
          kicker: kicker,
          title: b.nameIn(context),
          onTap: () => codex.open(CodexRef.building(b)),
        );
    final links = [
      if (tech != null)
        CodexLink(
          key: ValueKey('codex-link-${tech.id}'),
          art: const Icon(Icons.science_outlined, color: HudStyle.gold, size: 22),
          kicker: context.t('codexUnits:unlockedBy'),
          title: tech.nameIn(context),
          onTap: () => codex.open(CodexRef.tech(tech.id)),
        ),
      for (final t in p.trainers) building(t.building, context.t('codexUnits:trainedIn')),
      if (p.notes.any((n) => n.ability == UnitAbility.needsManhattanProject))
        building(BuildingType.manhattanProject, context.t('codexUnits:requires')),
    ];
    // Many buildings (the architect's) as chips, a few as rows.
    final rows = p.builds.length <= 3;
    if (rows) links.addAll([for (final b in p.builds) building(b, context.t('codexUnits:builds'))]);
    if (links.isEmpty && rows) return null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (links.isNotEmpty)
        CodexBlock(context.t('codexUnits:connected'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: links)),
      if (!rows)
        CodexBlock(
          context.t('codexUnits:builds'),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final b in p.builds)
              Material(
                color: codexCard,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  key: ValueKey('codex-link-${b.name}'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => codex.open(CodexRef.building(b)),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: HudStyle.touch),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      CodexArt.building(b, size: 26),
                      const SizedBox(width: 6),
                      Flexible(
                          child: Text(b.nameIn(context),
                              style: const TextStyle(
                                  color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w700))),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
    ]);
  }
}

