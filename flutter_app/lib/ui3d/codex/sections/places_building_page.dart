// The page of one building.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../l10n/app_texts.dart';
import '../../../utils/amounts.dart';
import '../../hud/hud_style.dart';
import '../../hud/model_icon.dart';
import '../codex_art.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';
import 'places_widgets.dart';

class BuildingPage extends StatelessWidget {
  final CodexContext codex;
  final CodexEntry entry;
  final BuildingType type;

  const BuildingPage({super.key, required this.codex, required this.entry, required this.type});

  @override
  Widget build(BuildContext context) {
    final s = codex.strings;
    final facts = CodexBuildings.of(type);
    final state = codex.state;
    final unlocked = entry.unlocked;
    final need = facts.needsTech == null ? null : TechTree.standard.byId(facts.needsTech!);
    // What the player pays (walls get cheaper with research).
    final cost = state == null ? facts.cost : ResearchRules.buildCost(state, state.currentPlayerId, type);
    final details = context.t('building:${BuildingSpecs.of(type).textKey}.details', args: _detailArgs(context));

    final head = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CodexHero(
        wide: codex.wide,
        art: entry.art,
        title: entry.title,
        pills: [
          CodexPill(_site(context, facts.site), icon: Icons.place_outlined),
          CodexPill(
              switch (facts.maxLevel) {
                null => context.t('codexBuildings:noLevelLimit'),
                1 => context.t('codexBuildings:noUpgrade'),
                final max => context.t('codexBuildings:maxLevel', args: {'level': max}),
              },
              icon: Icons.stairs_outlined),
          if (facts.playerLimit != null)
            CodexPill(context.t('codexBuildings:perPlayer', count: facts.playerLimit), icon: Icons.tag),
        ],
        status: unlocked == null
            ? null
            : unlocked
                ? (Icons.check_circle, HudStyle.good, context.t('codexBuildings:canBuild'))
                : (Icons.lock_outline, HudStyle.gold, entry.needs == null ? s.locked : s.needsResearch(entry.needs!)),
        text: entry.text,
      ),
      Padding(padding: const EdgeInsets.only(top: 8), child: PlacesText(details, muted: true)),
      if (Detectors.baseRange(type, StealthMedium.lowObservable) case final base when base > 0)
        Padding(
            padding: const EdgeInsets.only(top: 6),
            child: CodexPill(
                context.t('codexUnits:ability.findsStealth',
                    count: StealthRules.stealthAircraftRange(base),
                    args: {'value': StealthRules.stealthAircraftRange(base)}),
                icon: Icons.radar)),
    ]);

    final price = CodexBlock(context.t('codexBuildings:cost'), child: CodexCost(cost));
    final trains = facts.trains.isEmpty ? null : _trains(context, facts);
    final levels = facts.levels.isEmpty ? null : _levels(context, facts);
    final links = [
      if (facts.builder case final builder?)
        CodexBlock(
          context.t('codexBuildings:builtBy'),
          child: CodexLink(
            key: const ValueKey('codex-builder'),
            art: CodexArt.unit(builder, size: 32),
            kicker: context.t('codexBuildings:unit'),
            title: s.unitName(builder),
            onTap: () => codex.open(CodexRef.unit(builder)),
          ),
        ),
      if (need != null)
        CodexBlock(
          context.t('codexBuildings:needs'),
          child: CodexLink(
            key: const ValueKey('codex-needs-tech'),
            art: const Icon(Icons.science_outlined, color: HudStyle.gold, size: 22),
            kicker: s.era(need.era),
            title: s.techName(need),
            onTap: () => codex.open(CodexRef.tech(need.id)),
          ),
        ),
    ];

    return PlacesPage(
      wide: codex.wide,
      head: head,
      // The longest block on the left, so that the columns come out even.
      main: [if (trains != null) trains else ?levels],
      side: [price, if (trains != null && levels != null) levels, ...links],
      narrow: [price, ?trains, ?levels, ...links],
    );
  }

  String _site(BuildContext context, BuildingSite site) => context.t(switch (site) {
        BuildingSite.cityTile => 'codexBuildings:site.cityTile',
        BuildingSite.outsideCity => 'codexBuildings:site.outsideCity',
        BuildingSite.anyLand => 'codexBuildings:site.anyLand',
        BuildingSite.coast => 'codexBuildings:site.coast',
        BuildingSite.shallows => 'codexBuildings:site.shallows',
      });

  /// The units it trains, those the player can train first.
  Widget _trains(BuildContext context, BuildingFacts facts) {
    final state = codex.state;
    final trainer = Building.create(facts.type, const Position(x: 0, y: 0), ownerID: '');
    bool can(UnitType unit) =>
        state == null ||
        (trainer is UnitTrainer
            ? ResearchRules.canTrainAt(state, state.currentPlayerId, trainer as UnitTrainer, unit)
            : ResearchRules.canTrain(state, state.currentPlayerId, unit));
    final byEra = [...facts.trains]..sort((a, b) => UnitCatalog.eraOf(a.unit) - UnitCatalog.eraOf(b.unit));
    final sorted = [...byEra.where((t) => can(t.unit)), ...byEra.where((t) => !can(t.unit))];
    return CodexBlock(
      context.t('codexBuildings:trains'),
      trailing: state == null
          ? null
          : context.t('codexBuildings:unlockedCount',
              args: {'open': sorted.where((t) => can(t.unit)).length, 'total': sorted.length}),
      child: PlacesTiles(
        shown: codex.wide ? 10 : 8,
        more: (hidden) => context.t('codexBuildings:more', args: {'count': hidden}),
        showAll: context.t('codexBuildings:showAll'),
        tiles: [
          for (final t in sorted)
            (
              key: ValueKey('codex-trains-${t.unit.name}'),
              art: CodexArt.unit(t.unit, size: 38),
              name: codex.strings.unitName(t.unit),
              note: t.fromLevel > 1 ? context.t('codexBuildings:fromLevel', args: {'level': t.fromLevel}) : null,
              dim: !can(t.unit),
              onTap: () => codex.open(CodexRef.unit(t.unit)),
            ),
        ],
      ),
    );
  }

  Widget _levels(BuildContext context, BuildingFacts facts) => CodexBlock(
        context.t('codexBuildings:levels'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final row in facts.levels)
            Container(
              key: ValueKey('codex-level-${row.level}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(color: codexTile, borderRadius: BorderRadius.circular(10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('codexBuildings:level', args: {'level': row.level}),
                    style: const TextStyle(color: HudStyle.gold, fontSize: 12.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Wrap(spacing: 12, runSpacing: 3, children: [
                  for (final stat in row.stats.entries)
                    if (stat.value != 0)
                      Text(
                          context.t('codexBuildings:stat.${stat.key.name}',
                              count: stat.value, args: {'value': shortAmount(stat.value)}),
                          style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                ]),
                if (row.upgradeCost.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(context.t('codexBuildings:upgradeFrom', args: {'level': row.level - 1}),
                        style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
                    for (final c in row.upgradeCost.entries)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        ResourceIcon(c.key, size: 15),
                        const SizedBox(width: 3),
                        Text(shortAmount(c.value),
                            style: const TextStyle(color: HudStyle.muted, fontSize: 12, fontWeight: FontWeight.w700)),
                      ]),
                  ]),
                ],
              ]),
            ),
          if (facts.maxLevel == null || facts.levels.last.level < facts.maxLevel!)
            PlacesText(context.t('codexBuildings:higherLevels'), muted: true),
        ]),
      );

  /// The numbers the longer explanation of a building names.
  Map<String, Object> _detailArgs(BuildContext context) {
    int percent(double share) => (share * 100).round();
    return switch (type) {
      BuildingType.cityCenter => {
          'town': CityArea.peopleNeededFor(3),
          'city': CityArea.peopleNeededFor(5),
          'capital': CityArea.peopleNeededFor(CityArea.capitalLevel),
          'capitalLevel': CityArea.capitalLevel,
        },
      BuildingType.barracks => {
          'discount': percent(Barracks.maxTrainingDiscount),
          'level': maxBuildingLevels[type]!,
          'housing': percent(ResearchRules.housingBarracksDiscount),
        },
      BuildingType.defensiveTower => {
          'range': (Building.create(type, const Position(x: 0, y: 0), ownerID: '') as DefensiveTower).attackRange,
        },
      BuildingType.flakTower => {'range': FlakTower.baseRange},
      BuildingType.library => {'count': BuildRules.maxPerPlayer[type]!},
      BuildingType.university => {
          'village': CityArea.universitiesFor(1),
          'town': CityArea.universitiesFor(3),
        },
      BuildingType.mill || BuildingType.sawmill || BuildingType.masonsLodge => {
          'share': percent(ResearchRules.bonusPerBuilding),
          'perLevel': percent(ResearchRules.bonusPerLevel),
          'edge': percent(ResearchRules.workshopEdgeBonus),
          'count': ResearchRules.bonusBuildingsCounted,
        },
      BuildingType.market => {'rate': TradeRules.rate},
      BuildingType.harbour => {'discount': percent(Harbour.discountPerLevel)},
      BuildingType.arena => {'percent': percent(ResearchRules.arenaHealthBonus)},
      BuildingType.granary => {'percent': percent(ResearchRules.granaryDiscount)},
      BuildingType.lighthouse => {'percent': percent(ResearchRules.lighthouseDiscount)},
      BuildingType.dataCentre => {'rounds': CyberRules.hackDuration},
      BuildingType.missileSilo => {'capacity': MissileSilo.missileCapacity, 'perCity': MissileSilo.perCity},
      BuildingType.missileDefence => {
          'radius': StrikeRules.defenceRadius,
          'cruise': percent(1 - StrikeRules.cruiseFactor),
          'ballistic': percent(1 - StrikeRules.ballisticFactor),
        },
      BuildingType.laserDefence => {
          'radius': LaserDefenceRules.radius,
          'cruise': percent(1 - LaserDefenceRules.cruiseFactor),
          'ballistic': percent(1 - LaserDefenceRules.ballisticFactor),
          'drone': percent(1 - LaserDefenceRules.droneFactor),
        },
      _ => const {},
    };
  }
}
