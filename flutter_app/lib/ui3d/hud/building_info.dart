import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'hud_style.dart';
import 'model_icon.dart';
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import '../../widgets/upgrade_payback_view.dart';

/// What one of my buildings does, in a line under its name, and for farms,
/// lumber camps and mines what they bring each round.
class BuildingInfo extends StatelessWidget {
  final GameState state;
  final Building building;

  const BuildingInfo({super.key, required this.state, required this.building});

  /// What [type] does for its owner, in a few words.
  static String role(BuildingType type) => switch (type) {
        BuildingType.cityCenter => 'The heart of your city: trains units',
        BuildingType.farm => 'Brings food every round',
        BuildingType.lumberCamp => 'Brings wood every round',
        BuildingType.mine => 'Brings stone and iron every round',
        BuildingType.barracks => 'Trains soldiers, cheaper with each level',
        BuildingType.defensiveTower => 'Shoots at enemies in range each round',
        BuildingType.flakTower => 'Shoots down aircraft in range',
        BuildingType.fortress => 'Strong defence; trains troops',
        BuildingType.wall => 'Blocks the way for enemies',
        BuildingType.library => 'Keeps your research. Up to 3: it is lost only when the last one is gone',
        BuildingType.university => 'Researches one technology at a time',
        BuildingType.market => 'Trades one resource for another',
        BuildingType.harbour => 'Builds boats',
        BuildingType.airfield => 'Builds and refuels aircraft',
        BuildingType.dam => 'Lets land units cross the water',
        BuildingType.warehouse => 'Stores goods',
        BuildingType.sawmill => 'Raises the wood your lumber camps bring',
        BuildingType.mill => 'Raises the food your farms bring',
        BuildingType.masonsLodge => 'Raises the stone and iron your mines bring',
        BuildingType.housing => 'Homes: 3 people per level, 1 more next to other housing',
        BuildingType.greatLibrary => 'Landmark: every research takes a round less',
        BuildingType.arena => 'Landmark: units trained in this city get 10 % more health',
        BuildingType.granary => 'Landmark: your units eat 10 % less',
        BuildingType.lighthouse => 'Landmark: boats cost 20 % less',
        BuildingType.laserDefence => 'Reduces drone and missile damage to your targets within 3 tiles',
        BuildingType.missileSilo => 'Trains and launches missiles',
        BuildingType.manhattanProject => 'Required to train nuclear warheads at a missile silo',
        BuildingType.missileDefence => 'Reduces missile damage within six tiles',
        BuildingType.spaceCentre => 'Reveals the map to its owner every 20 rounds',
        BuildingType.dataCentre => 'Hacks the research of another player (needs Cyber warfare)',
      };

  /// What makes [b] better or different where it stands: its neighbours,
  /// and whether it is a legacy building (null: nothing to say).
  static String? placeNote(GameState state, Building b) {
    final me = b.ownerID;
    final area = CityArea.of(state);
    if (area.isLegacy(b)) {
      return CityArea.cityOnly.contains(b.type)
          ? 'Legacy: off the city tiles. It keeps working, but is not built like this again.'
          : 'Legacy: on city tiles. It keeps working, but is not built like this again.';
    }
    switch (b.type) {
      case BuildingType.university:
        return ResearchRules.universityNeighbourhood(state, me, b)
            ? 'Library and housing next to it: research a round faster'
            : 'Next to a library and housing it researches a round faster';
      case BuildingType.market:
        final n = TradeRules.neighboursOf(state, me, b);
        return n > 0
            ? '+$n for every 10 bought (housing or harbour next to it)'
            : 'Housing or a harbour next to it: +1 for every 10 bought each';
      case BuildingType.mill:
      case BuildingType.sawmill:
      case BuildingType.masonsLodge:
        return ResearchRules.workshopAtEdge(state, b)
            ? 'At the edge of the city, near its source: +5 %'
            : 'At the city edge with its source 2 tiles away: +5 %';
      case BuildingType.barracks:
        return CityArea.hasNeighbour(state, me, b.position, BuildingType.housing)
            ? 'Housing next to it: training 10 % cheaper'
            : null;
      case BuildingType.farm:
      case BuildingType.lumberCamp:
      case BuildingType.mine:
        final c = area.countrysideCityOf(me, b.position);
        if (c == null) return 'Outpost: no city near, no bonus';
        final bonus = (CityArea.countrysideBonusFor(c.level) * 100).round();
        return bonus > 0 ? 'Countryside of ${area.nameOf(c.id)}: +$bonus %' : 'Countryside of ${area.nameOf(c.id)}';
      default:
        return null;
    }
  }

  /// What [b] brings its owner each round, research and bonus buildings
  /// included (empty for buildings that bring nothing).
  static Map<ResourceType, int> yieldOf(GameState state, Building b) => UpgradePayback.yieldPerRound(state, b);

  @override
  Widget build(BuildContext context) {
    final yields = yieldOf(state, building);
    // On a narrow screen a mine's two chips would squeeze the text beside
    // them into many lines: they go under it instead.
    final stacked = yields.length > 1 && MediaQuery.sizeOf(context).width < 500;
    Widget chip(MapEntry<ResourceType, int> e) => Container(
          key: ValueKey('yield-${e.key.name}'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: HudStyle.good.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            ResourceIcon(e.key, size: 14),
            const SizedBox(width: 4),
            Text('+${shortAmount(e.value)}',
                style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w700)),
            Text(context.t('buildingInfo:perRound'), style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
          ]),
        );
    return Container(
      key: const ValueKey('buildingInfo'),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: const Color(0x10FFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: HudStyle.rim.withValues(alpha: 0.6)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        const Icon(Icons.info_outline_rounded, size: 16, color: HudStyle.gold),
        const SizedBox(width: 8),
        Expanded(
          child: building is CityCenter
              ? CityFacts(state: state, city: building as CityCenter)
              : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(role(building.type),
                      style: const TextStyle(color: HudStyle.muted, fontSize: 12.5, height: 1.3)),
                  if (placeNote(state, building) case final note?)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(note,
                          key: const ValueKey('placeNote'),
                          style: TextStyle(
                              color: CityArea.of(state).isLegacy(building) ? const Color(0xFFE8A54B) : HudStyle.text,
                              fontSize: 12,
                              height: 1.3)),
                    ),
                ]),
        ),
        if (!stacked)
          for (final e in yields.entries) ...[const SizedBox(width: 10), chip(e)],
        ]),
        if (stacked)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 24),
            child: Wrap(spacing: 8, runSpacing: 4, children: [for (final e in yields.entries) chip(e)]),
          ),
        // What the next upgrade brings and when it pays back, across the
        // whole width (the chips of a mine leave little room beside the text).
        if (UpgradePayback.pays(building))
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 24),
            child: UpgradePaybackLine(state: state, building: building, dark: true),
          ),
      ]),
    );
  }
}

/// The numbers of a city: its rank and level, its free city tiles, its
/// people and what the next rank needs, the bonus of its countryside and its
/// landmark places.
class CityFacts extends StatelessWidget {
  final GameState state;
  final CityCenter city;

  const CityFacts({super.key, required this.state, required this.city});

  /// The facts as short lines (also for tests).
  static List<String> lines(GameState state, CityCenter city) {
    final area = CityArea.of(state);
    final free = area.freeSitesOf(state, city.id).length;
    final sites = area.sitesOf(city.id);
    final people = area.peopleOf(state, city.id);
    final out = <String>[
      '${CityArea.rankIn(state, city)} · Lv ${city.level}',
      'City tiles: $free free of $sites',
    ];
    // The next rank that needs people (the top rank only for the capital).
    var next = city.level + 1;
    while (CityArea.peopleNeededFor(next) == CityArea.peopleNeededFor(city.level) && next < CityArea.capitalLevel) {
      next++;
    }
    final capital = CityArea.capitalOf(state, city.ownerID);
    final barred = next >= CityArea.capitalLevel && capital != null && capital.id != city.id;
    final need = CityArea.peopleNeededFor(next);
    out.add(need > people && !barred
        ? 'People $people · ${CityArea.rankOf(next)} needs $need'
        : 'People $people');
    final bonus = (CityArea.countrysideBonusFor(city.level) * 100).round();
    out.add('Countryside +$bonus % (max ${(CityArea.countrysideBonusCap * 100).round()} %)');
    final slots = CityArea.landmarkSlotsFor(city.level);
    if (slots > 0) {
      final have = area.buildingsIn(state, city.id).where((b) => landmarkTypes.contains(b.type)).length;
      out.add('Landmarks $have of $slots');
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final l = lines(state, city);
    return Wrap(spacing: 10, runSpacing: 2, children: [
      for (var i = 0; i < l.length; i++)
        Text(l[i],
            key: ValueKey('cityFact-$i'),
            style: TextStyle(
                color: i == 0 ? HudStyle.gold : HudStyle.text,
                fontSize: 12.5,
                fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
                height: 1.35)),
    ]);
  }
}
