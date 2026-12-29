import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'hud_style.dart';
import 'model_icon.dart';
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../widgets/upgrade_payback_view.dart';
import '../../l10n/player_names.dart';

/// The text for [key]: from the context when there is one, else English from the
/// translation file (the static helpers are also used without a widget, e.g. in tests).
String _tr(BuildContext? context, String key, {int? count, Map<String, Object> args = const {}}) => context != null
    ? context.t(key, count: count, args: args)
    : AppTexts.current.t(key, count: count, variables: {...args});

/// What one of my buildings does, in a line under its name, and for farms,
/// lumber camps and mines what they bring each round.
class BuildingInfo extends StatelessWidget {
  final GameState state;
  final Building building;

  const BuildingInfo({super.key, required this.state, required this.building});

  /// What [type] does for its owner, in a few words.
  /// [inMission]: a mission keeps what was researched when the last library goes.
  static String role(BuildingType type, [BuildContext? context, bool inMission = false]) => switch (type) {
        BuildingType.cityCenter => _tr(context, 'buildingCard:roleCityCenter'),
        BuildingType.farm => _tr(context, 'buildingCard:roleFarm'),
        BuildingType.lumberCamp => _tr(context, 'buildingCard:roleLumberCamp'),
        BuildingType.mine => _tr(context, 'buildingCard:roleMine'),
        BuildingType.barracks => _tr(context, 'buildingCard:roleBarracks'),
        BuildingType.defensiveTower => _tr(context, 'buildingCard:roleDefensiveTower'),
        BuildingType.flakTower => _tr(context, 'buildingCard:roleFlakTower'),
        BuildingType.fortress => _tr(context, 'buildingCard:roleFortress'),
        BuildingType.wall => _tr(context, 'buildingCard:roleWall'),
        BuildingType.library => _tr(context, inMission ? 'buildingCard:roleLibraryMission' : 'buildingCard:roleLibrary'),
        BuildingType.university => _tr(context, 'buildingCard:roleUniversity'),
        BuildingType.market => _tr(context, 'buildingCard:roleMarket'),
        BuildingType.harbour => _tr(context, 'buildingCard:roleHarbour'),
        BuildingType.airfield => _tr(context, 'buildingCard:roleAirfield'),
        BuildingType.dam => _tr(context, 'buildingCard:roleDam'),
        BuildingType.warehouse => _tr(context, 'buildingCard:roleWarehouse'),
        BuildingType.sawmill => _tr(context, 'buildingCard:roleSawmill'),
        BuildingType.mill => _tr(context, 'buildingCard:roleMill'),
        BuildingType.masonsLodge => _tr(context, 'buildingCard:roleMasonsLodge'),
        BuildingType.housing => _tr(context, 'buildingCard:roleHousing'),
        BuildingType.greatLibrary => _tr(context, 'buildingCard:roleGreatLibrary'),
        BuildingType.arena => _tr(context, 'buildingCard:roleArena'),
        BuildingType.granary => _tr(context, 'buildingCard:roleGranary'),
        BuildingType.lighthouse => _tr(context, 'buildingCard:roleLighthouse'),
        BuildingType.laserDefence => _tr(context, 'buildingCard:roleLaserDefence'),
        BuildingType.missileSilo => _tr(context, 'buildingCard:roleMissileSilo'),
        BuildingType.manhattanProject => _tr(context, 'buildingCard:roleManhattanProject'),
        BuildingType.missileDefence => _tr(context, 'buildingCard:roleMissileDefence'),
        BuildingType.spaceCentre => _tr(context, 'buildingCard:roleSpaceCentre'),
        BuildingType.dataCentre => _tr(context, 'buildingCard:roleDataCentre'),
      };

  /// What makes [b] better or different where it stands: its neighbours,
  /// and whether it is a legacy building (null: nothing to say).
  static String? placeNote(GameState state, Building b, [BuildContext? context]) {
    final me = b.ownerID;
    final area = CityArea.of(state);
    if (area.isLegacy(b)) {
      return CityArea.cityOnly.contains(b.type)
          ? _tr(context, 'buildingCard:legacyOffCity')
          : _tr(context, 'buildingCard:legacyOnCity');
    }
    switch (b.type) {
      case BuildingType.university:
        return ResearchRules.universityNeighbourhood(state, me, b)
            ? _tr(context, 'buildingCard:universityNear')
            : _tr(context, 'buildingCard:universityFar');
      case BuildingType.market:
        final n = TradeRules.neighboursOf(state, me, b);
        return n > 0
            ? _tr(context, 'buildingCard:marketBonus', args: {'n': n})
            : _tr(context, 'buildingCard:marketNeeds');
      case BuildingType.mill:
      case BuildingType.sawmill:
      case BuildingType.masonsLodge:
        return ResearchRules.workshopAtEdge(state, b)
            ? _tr(context, 'buildingCard:workshopEdge')
            : _tr(context, 'buildingCard:workshopInland');
      case BuildingType.barracks:
        return CityArea.hasNeighbour(state, me, b.position, BuildingType.housing)
            ? _tr(context, 'buildingCard:barracksHousing')
            : null;
      case BuildingType.farm:
      case BuildingType.lumberCamp:
      case BuildingType.mine:
        final c = area.countrysideCityOf(me, b.position);
        if (c == null) return _tr(context, 'buildingCard:outpost');
        final bonus = (CityArea.countrysideBonusFor(c.level) * 100).round();
        return bonus > 0
            ? _tr(context, 'buildingCard:countrysideBonus', args: {'city': area.nameOf(c.id), 'bonus': bonus})
            : _tr(context, 'buildingCard:countryside', args: {'city': area.nameOf(c.id)});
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
                  Text(role(building.type, context, state.scenario?.objectives != null),
                      style: const TextStyle(color: HudStyle.muted, fontSize: 12.5, height: 1.3)),
                  if (placeNote(state, building, context) case final note?)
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
  static List<String> lines(GameState state, CityCenter city, [BuildContext? context]) {
    final area = CityArea.of(state);
    final free = area.freeSitesOf(state, city.id).length;
    final sites = area.sitesOf(city.id);
    final people = area.peopleOf(state, city.id);
    final out = <String>[
      _tr(context, 'buildingCard:rankLevel', args: {'rank': cityRankText(CityArea.rankIn(state, city)), 'level': city.level}),
      _tr(context, 'buildingCard:cityTiles', args: {'free': free, 'sites': sites}),
    ];
    final claim = CapitalRules.claimOnCity(state, city.id);
    if (claim != null) {
      out.add(_tr(context, 'capital:oldCapital',
          args: {'loser': playerNameIn(state, claim.loser)},
          count: CapitalRules.roundsLeft(state, claim)));
    }
    // The next rank that needs people (the top rank only for the capital).
    var next = city.level + 1;
    while (CityArea.peopleNeededFor(next) == CityArea.peopleNeededFor(city.level) && next < CityArea.capitalLevel) {
      next++;
    }
    final capital = CityArea.capitalOf(state, city.ownerID);
    // The top rank is the capital's alone, and a lost capital is not replaced by growing.
    final barred = next >= CityArea.capitalLevel &&
        (capital != null
            ? capital.id != city.id
            : CapitalRules.applies(state) && CapitalRules.lostBy(state, city.ownerID) > 0);
    final need = CityArea.peopleNeededFor(next);
    out.add(need > people && !barred
        ? _tr(context, 'buildingCard:peopleNeeds', args: {'people': people, 'rank': cityRankText(CityArea.rankOf(next)), 'need': need})
        : _tr(context, 'buildingCard:people', args: {'people': people}));
    final bonus = (CityArea.countrysideBonusFor(city.level) * 100).round();
    out.add(_tr(context, 'buildingCard:countrysideMax',
        args: {'bonus': bonus, 'max': (CityArea.countrysideBonusCap * 100).round()}));
    final slots = CityArea.landmarkSlotsFor(city.level);
    if (slots > 0) {
      final have = area.buildingsIn(state, city.id).where((b) => landmarkTypes.contains(b.type)).length;
      out.add(_tr(context, 'buildingCard:landmarks', args: {'have': have, 'slots': slots}));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final l = lines(state, city, context);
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
