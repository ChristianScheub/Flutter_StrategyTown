// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_sentences.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import '../../l10n/engine_texts.dart';

/// Words and looks of the random events (kept in one place for the weather
/// report, the decision window, the find dialog and the statistics).
abstract final class EventLook {
  static IconData icon(EventKind k) => switch (k) {
        EventKind.drought => Icons.wb_sunny,
        EventKind.richHarvest => Icons.agriculture,
        EventKind.plague => Icons.coronavirus,
        EventKind.find => Icons.search,
        EventKind.sword => Icons.auto_fix_high,
        EventKind.flood => Icons.waves,
        EventKind.meteor => Icons.flare,
        EventKind.fog => Icons.foggy,
        EventKind.rogueAi => Icons.computer,
      };

  static Color color(EventKind k) => switch (k) {
        EventKind.drought => const Color(0xFFE8A54B),
        EventKind.richHarvest => HudStyle.good,
        EventKind.plague => const Color(0xFFB98BE0),
        EventKind.find => HudStyle.gold,
        EventKind.sword => const Color(0xFF7EC8F0),
        EventKind.flood => const Color(0xFF4FA3E0),
        EventKind.meteor => const Color(0xFFFF7A59),
        EventKind.fog => const Color(0xFFB0BEC5),
        EventKind.rogueAi => const Color(0xFF9575CD),
      };

  static String title(EventKind k, {bool mild = false}) => switch (k) {
        EventKind.drought when mild => tr('weatherEvents:mildDrought'),
        EventKind.flood when mild => tr('weatherEvents:stormSurge'),
        EventKind.fog => tr('weatherEvents:fog'),
        EventKind.rogueAi => tr('weatherEvents:rogueAi'),
        _ => tr('eventKind:${k.name}', fallback: k.label),
      };

  /// "Next round", "In 3 rounds".
  static String when(int rounds) =>
      rounds <= 1 ? tr('weatherEvents:nextRound') : tr('weatherEvents:inRounds', args: {'rounds': rounds});

  /// The chance as the report words it: a high chance, not a promise.
  static String chance(EventForecast f) {
    if (f.calledOff) return tr('weatherEvents:allClear');
    if (f.certain) return tr('weatherEvents:itIsComing');
    if (f.chance >= 0.6) return tr('weatherEvents:highChance');
    if (f.chance >= 0.4) return tr('weatherEvents:fairChance');
    return tr('weatherEvents:possible');
  }

  static Color chanceColor(EventForecast f) {
    if (f.calledOff) return HudStyle.good;
    if (f.certain) return HudStyle.gold;
    return HudStyle.muted;
  }

  /// What the event does, in numbers, for [me].
  static List<String> numbers(GameState state, String me, EventForecast f) {
    switch (f.kind) {
      case EventKind.drought:
        final cut = 100 - f.value;
        final out = [tr('weatherEventNumbers:droughtFood', args: {'cut': cut, 'rounds': f.rounds})];
        if (f.mild) {
          out.add(tr('weatherEventNumbers:mildNothingSpoils'));
        } else if (ResearchRules.hasLandmark(state, me, BuildingType.granary)) {
          out.add(tr('weatherEventNumbers:granaryKeeps'));
        } else {
          final spoil = EventRules.spoilEstimate(state, me);
          out.add(tr('weatherEventNumbers:droughtSpoil',
              args: {'percent': EventRules.spoilPercent, 'amount': shortAmount(spoil)}));
        }
        if (!f.mild) {
          out.add(tr('weatherEventNumbers:waterFallsBack', args: {'rounds': TerrainEvents.dryRounds}));
        }
        return out;
      case EventKind.richHarvest:
        return [tr('weatherEventNumbers:richHarvest', args: {'bonus': f.value - 100, 'rounds': f.rounds})];
      case EventKind.plague:
        return [
          tr('weatherEventNumbers:plagueHealth', args: {'percent': f.value}),
          tr('weatherEventNumbers:plagueNoHealing', args: {'rounds': f.rounds}),
        ];
      case EventKind.flood:
        final plan = TerrainEvents.planFor(state, me, f.start);
        final impact = TerrainEvents.impactOf(state, me, plan);
        return [
          tr(f.mild ? 'weatherEventNumbers:floodSea' : 'weatherEventNumbers:floodRivers',
              args: {'rings': f.value, 'rounds': f.rounds}),
          tr('weatherEventNumbers:floodTiles', args: {'tiles': plan.tiles.length}),
          tr('weatherEventNumbers:floodBuildings'),
          tr('weatherEventNumbers:floodYours', args: {
            'farms': tr('weatherEventNumbers:farms', count: impact.farms),
            'buildings': tr('weatherEventNumbers:buildings', count: impact.buildings),
            'units': tr('weatherEventNumbers:units', count: impact.units),
          }),
          tr('weatherEventNumbers:floodMud',
              args: {'percent': ((TerrainEvents.mudFactor - 1) * 100).round(), 'rounds': TerrainEvents.mudRounds}),
        ];
      case EventKind.meteor:
        final strikes = [for (final e in TerrainEvents.coming(state)) if (e.start == f.start) e];
        final impact = EventRules.meteorImpact(state, me, strikes);
        return [
          tr('weatherEventNumbers:meteorMarked', count: f.start - state.turn, args: {'rings': f.value}),
          tr('weatherEventNumbers:meteorUnits',
              args: {'unitLoss': TerrainEvents.strikeUnitLoss, 'buildingLoss': TerrainEvents.strikeBuildingLoss}),
          tr('weatherEventNumbers:meteorYours', args: {
            'units': tr('weatherEventNumbers:ofYourUnits', count: impact.units),
            'buildings': tr('weatherEventNumbers:ofYourBuildings', count: impact.buildings),
          }),
          tr('weatherEventNumbers:craterIron', args: {'iron': TerrainEvents.craterIron}),
        ];
      case EventKind.rogueAi:
        return [tr('weatherEventNumbers:rogueAi', args: {'value': f.value, 'rounds': f.rounds})];
      case EventKind.fog:
        return [tr('weatherEventNumbers:fog', args: {'tiles': f.value, 'sight': Vision.sight, 'rounds': f.rounds})];
      case EventKind.find:
        return [tr('weatherEventNumbers:find', args: {'min': EventRules.ruinMin, 'max': EventRules.ruinMax})];
      case EventKind.sword:
        return [tr('weatherEventNumbers:sword', args: {'radius': EventRules.swordRadius, 'rounds': EventRules.swordRounds})];
    }
  }

  /// A line of the history for the statistics.
  static String logText(GameState state, EventLogEntry e) {
    String tech(String id) => techNameIn(null, id);
    switch (e.kind) {
      case EventKind.drought:
        if (e.phase == 'ended') return tr('weatherEventLog:droughtEnded');
        if (e.phase == 'receded') {
          final boats = e.detail.startsWith('stranded:') && e.detail != 'stranded:0' ? e.detail.substring(9) : null;
          return boats == null
              ? tr('weatherEventLog:waterFellBack', args: {'tiles': e.amount})
              : tr('weatherEventLog:waterFellBackBoats', args: {'tiles': e.amount, 'boats': boats});
        }
        if (e.detail == 'mild') return tr('weatherEventLog:mildDroughtBegan');
        final bits = [tr('weatherEventLog:droughtBegan')];
        if (e.detail == 'granary') bits.add(tr('weatherEventLog:granarySaved'));
        if (e.amount > 0) bits.add(tr('weatherEventLog:foodSpoiled', args: {'amount': shortAmount(e.amount)}));
        if (e.detail.startsWith('bought:')) bits.add(tr('weatherEventLog:foodBought', args: {'amount': e.detail.substring(7)}));
        return bits.join(' · ');
      case EventKind.richHarvest:
        return e.phase == 'ended'
            ? tr('weatherEventLog:richHarvestEnded')
            : tr('weatherEventLog:richHarvestBegan');
      case EventKind.plague:
        return e.phase == 'ended'
            ? tr('weatherEventLog:plagueEnded')
            : tr('weatherEventLog:plagueBroke', count: e.amount);
      case EventKind.find:
        if (e.phase == 'started') return tr('weatherEventLog:ruinAppeared');
        return e.detail == 'resources'
            ? tr('weatherEventLog:ruinMaterials')
            : tr('weatherEventLog:foundTech', args: {'name': tech(e.detail), 'era': e.amount});
      case EventKind.flood:
        return switch (e.phase) {
          'ended' => tr('weatherEventLog:floodFellBack'),
          'hit' => tr('weatherEventLog:waterMoved', count: int.tryParse(e.detail.replaceFirst('moved:', '')) ?? 0) +
              (e.amount > 0 ? tr('weatherEventLog:waterDamaged', count: e.amount) : ''),
          _ => e.detail == 'surge'
              ? tr('weatherEventLog:stormSurgeBegan', args: {'tiles': e.amount})
              : tr('weatherEventLog:floodBegan', args: {'tiles': e.amount}),
        };
      case EventKind.meteor:
        final hit = e.detail.startsWith('buildings:') && e.detail != 'buildings:0' ? e.detail.substring(10) : null;
        return hit == null
            ? tr('weatherEventLog:meteorStruck', count: e.amount)
            : tr('weatherEventLog:meteorStruckBuildings', count: e.amount, args: {'buildings': hit});
      case EventKind.rogueAi:
        return e.phase == 'ended'
            ? tr('weatherEventLog:researchRecovered')
            : tr('weatherEventLog:rogueAiDisrupted');
      case EventKind.fog:
        return e.phase == 'ended'
            ? tr('weatherEventLog:fogLifted')
            : tr('weatherEventLog:fogHalved', args: {'rounds': TerrainEvents.fogRounds});
      case EventKind.sword:
        return switch (e.phase) {
          'started' => tr('weatherEventLog:swordAppeared'),
          'taken' => tr('weatherEventLog:swordTaken'),
          'dropped' => tr('weatherEventLog:swordDropped', args: {'rounds': e.amount}),
          _ => tr('weatherEventLog:swordLost'),
        };
    }
  }
}

/// The weather part of the round report: what runs now, and what is coming
/// (with the chance, the numbers and what can be done about it).
class WeatherSection extends StatelessWidget {
  final GameState state;
  final String me;
  final double font;
  final ValueChanged<Position> onLookAt;

  /// Build [type] (in the city at the position): the HUD takes the player there.
  final void Function(BuildingType type, Position at) onBuild;

  /// Opens the decision window of a coming drought.
  final VoidCallback? onDecide;

  const WeatherSection({
    super.key,
    required this.state,
    required this.me,
    required this.onLookAt,
    required this.onBuild,
    this.onDecide,
    this.font = 12.5,
  });

  /// Whether there is anything to show for [me].
  static bool hasNews(GameState state, String me) =>
      state.eventFrequency.isOn &&
      (EventRules.upcoming(state, me).isNotEmpty ||
          EventRules.activeFor(state, me).isNotEmpty ||
          EventRules.swordOf(state, me) != null);

  /// How many cards the section shows.
  static int count(GameState state, String me) =>
      !state.eventFrequency.isOn
          ? 0
          : EventRules.upcoming(state, me).length +
              EventRules.activeFor(state, me).length +
              (EventRules.swordOf(state, me) != null ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final running = EventRules.activeFor(state, me);
    final coming = EventRules.upcoming(state, me);
    final sword = EventRules.swordOf(state, me);
    final total = running.length + coming.length + (sword != null ? 1 : 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 3),
        child: Row(children: [
          Icon(Icons.cloud_outlined, size: font + 1, color: HudStyle.gold),
          const SizedBox(width: 6),
          Text(context.t('weatherReport:title', args: {'total': total}),
              style: TextStyle(color: HudStyle.gold, fontSize: font - 2, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
        ]),
      ),
      if (sword != null) _swordCard(context, sword),
      for (final e in running) _runningCard(context, e),
      for (final f in coming) _card(context, f),
      if (total == 0)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(context.t('weatherReport:calm'), style: TextStyle(color: HudStyle.muted, fontSize: font)),
        ),
    ]);
  }

  Widget _swordCard(BuildContext context, FindSite sword) {
    final left = sword.until - state.turn + 1;
    final color = EventLook.color(EventKind.sword);
    final bearer = GameState.unitById(state.units, sword.carrier ?? '');
    return Container(
      key: const ValueKey('weather-running-sword'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Icon(EventLook.icon(EventKind.sword), size: font + 5, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(context.t('weatherReport:swordLeft', count: left, args: {'radius': EventRules.swordRadius}),
              style: TextStyle(color: HudStyle.text, fontSize: font, fontWeight: FontWeight.w600)),
        ),
        if (bearer != null)
          IconButton(
            tooltip: context.t('weatherReport:showMe'),
            onPressed: () => onLookAt(bearer.position),
            icon: Icon(Icons.my_location, size: font + 3, color: HudStyle.gold),
            style: IconButton.styleFrom(minimumSize: const Size(36, 36)),
          ),
      ]),
    );
  }

  Widget _runningCard(BuildContext context, ActiveEffect e) {
    final left = e.roundsLeft(state.turn);
    final detail = switch (e.kind) {
      EventKind.drought => context.t('weatherReport:detailDrought', args: {'cut': 100 - e.value}),
      EventKind.richHarvest => context.t('weatherReport:detailRichHarvest', args: {'bonus': e.value - 100}),
      EventKind.plague => context.t('weatherReport:detailPlague'),
      EventKind.flood => context.t('weatherReport:detailFlood', args: {'ring': TerrainEvents.floodLevel(e, state.turn), 'rings': e.value}),
      EventKind.rogueAi => context.t('weatherReport:detailRogueAi', args: {'rounds': e.value}),
      EventKind.fog => context.t('weatherReport:detailFog', args: {'tiles': e.value}),
      _ => '',
    };
    final color = EventLook.color(e.kind);
    return Container(
      key: ValueKey('weather-running-${e.kind.name}'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Icon(EventLook.icon(e.kind), size: font + 5, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              detail.isEmpty
                  ? context.t('weatherReport:runningNow', count: left, args: {'title': EventLook.title(e.kind, mild: e.mild)})
                  : context.t('weatherReport:runningNowDetail',
                      count: left, args: {'title': EventLook.title(e.kind, mild: e.mild), 'detail': detail}),
              style: TextStyle(color: HudStyle.text, fontSize: font, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          tooltip: context.t('weatherReport:showMe'),
          onPressed: () => onLookAt(Position(x: e.x, y: e.y)),
          icon: Icon(Icons.my_location, size: font + 3, color: HudStyle.gold),
          style: IconButton.styleFrom(minimumSize: const Size(36, 36)),
        ),
      ]),
    );
  }

  Widget _card(BuildContext context, EventForecast f) {
    final color = EventLook.color(f.kind);
    final advice = f.calledOff || !f.affected ? const <EventAdvice>[] : EventRules.advice(state, me, f);
    final pending = EventRules.pendingDecision(state, me);
    final decide = pending != null && pending.start == f.start && pending.kind == f.kind;
    return Container(
      key: ValueKey('weather-${f.kind.name}-${f.start}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(EventLook.icon(f.kind), size: font + 6, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(EventLook.title(f.kind, mild: f.mild),
                style: TextStyle(color: HudStyle.text, fontSize: font + 1.5, fontWeight: FontWeight.w700)),
          ),
          Text(EventLook.when(f.start - state.turn), style: TextStyle(color: HudStyle.muted, fontSize: font - 1)),
        ]),
        const SizedBox(height: 2),
        Text(EventLook.chance(f),
            key: ValueKey('weather-chance-${f.kind.name}'),
            style: TextStyle(color: EventLook.chanceColor(f), fontSize: font, fontWeight: FontWeight.w700)),
        if (!f.calledOff && !f.affected)
          Text(f.why.isEmpty ? context.t('weatherReport:notAffecting') : context.t('weatherReport:notAffectingWhy', args: {'why': sentence(f.whyRef, f.why)}),
              style: TextStyle(color: HudStyle.muted, fontSize: font))
        else if (!f.calledOff) ...[
          for (final n in EventLook.numbers(state, me, f))
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(n, style: TextStyle(color: HudStyle.text, fontSize: font)),
            ),
        ],
        if (advice.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 2),
            child: Text(context.t('weatherReport:whatYouCanDo'),
                style: TextStyle(color: HudStyle.muted, fontSize: font - 2.5, letterSpacing: 1.0, fontWeight: FontWeight.w700)),
          ),
          for (final a in advice) _adviceRow(context, a),
        ],
        if (decide)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('weather-decide'),
              onPressed: onDecide,
              icon: const Icon(Icons.how_to_vote, size: 16),
              label: Text(context.t('weatherReport:decide')),
            ),
          ),
      ]),
    );
  }

  Widget _adviceRow(BuildContext context, EventAdvice a) {
    final ok = a.possible || a.done;
    final canBuild = ok && !a.done && a.building != null && a.at != null &&
        (a.kind == AdviceKind.buildGranary || a.kind == AdviceKind.buildHousing);
    final canShow = ok && a.at != null && !canBuild;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(a.done ? Icons.check_circle : (ok ? Icons.check : Icons.close),
              size: font + 3, color: ok ? HudStyle.good : HudStyle.bad),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                ok
                    ? sentence(a.textRef, a.text)
                    : context.t('weatherReport:adviceReason',
                        args: {'text': sentence(a.textRef, a.text), 'reason': sentence(a.reasonRef, a.reason)}),
                style: TextStyle(color: ok ? HudStyle.text : HudStyle.muted, fontSize: font)),
          ),
        ]),
        if (canBuild || canShow)
          Padding(
            padding: EdgeInsets.only(left: font + 9, top: 3, bottom: 3),
            child: OutlinedButton(
              key: ValueKey(canBuild ? 'advice-build-${a.kind.name}' : 'advice-show-${a.kind.name}'),
              onPressed: () => canBuild ? onBuild(a.building!, a.at!) : onLookAt(a.at!),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 12)),
              child: Text(canBuild ? context.t('weatherReport:build') : context.t('weatherReport:showMe')),
            ),
          ),
      ]),
    );
  }
}

/// The window for a coming drought: buy food at the market, build the
/// granary, or sit it out. Returns 'buyFood', 'sitOut', 'build' or null
/// (decided later).
Future<String?> showDroughtDecision(BuildContext context, GameState state, String me, EventForecast f) {
  final granary = ResearchRules.hasLandmark(state, me, BuildingType.granary);
  final market = state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.market);
  final income = UpkeepRules.foodIncome(state, me);
  final lost = income * (100 - f.value) ~/ 100;
  final spoil = EventRules.spoilEstimate(state, me);
  return showDialog<String>(
    context: context,
    builder: (context) {
      Widget option(Key key, IconData icon, String title, String body, String result, {bool enabled = true, String? why}) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              key: key,
              onPressed: enabled ? () => Navigator.pop(context, result) : null,
              style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft, padding: const EdgeInsets.all(10), minimumSize: const Size(0, 56)),
              child: Row(children: [
                Icon(icon, color: enabled ? HudStyle.gold : HudStyle.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    Text(enabled ? body : (why ?? body), style: const TextStyle(fontSize: 12.5, color: HudStyle.muted)),
                  ]),
                ),
              ]),
            ),
          );
      return AlertDialog(
        key: const ValueKey('droughtDecision'),
        backgroundColor: HudStyle.panelSolid,
        title: Row(children: [
          Icon(Icons.wb_sunny, color: EventLook.color(EventKind.drought)),
          const SizedBox(width: 8),
          Expanded(child: Text(context.t('weatherReport:droughtTitle'))),
        ]),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  context.t('weatherReport:droughtComing', args: {
                    'rounds': f.rounds,
                    'when': f.start - state.turn <= 1
                        ? context.t('weatherReport:whenNext')
                        : context.t('weatherReport:whenIn', count: f.start - state.turn),
                    'lost': lost,
                    'spoil': granary
                        ? context.t('weatherReport:droughtGranary')
                        : context.t('weatherReport:droughtSpoil',
                            args: {'percent': EventRules.spoilPercent, 'amount': shortAmount(spoil)}),
                  }),
                  style: const TextStyle(fontSize: 13.5)),
              const SizedBox(height: 12),
              option(const ValueKey('decide-buy'), Icons.storefront, context.t('weatherReport:buyFoodTitle'),
                  context.t('weatherReport:buyFoodBody', args: {'amount': shortAmount(lost * f.rounds)}), 'buyFood',
                  enabled: market, why: context.t('weatherReport:needsMarket')),
              option(const ValueKey('decide-build'), Icons.account_balance, context.t('weatherReport:buildGranaryTitle'),
                  granary ? context.t('weatherReport:haveGranary') : context.t('weatherReport:needsCityLevel5'), 'build',
                  enabled: !granary),
              option(const ValueKey('decide-sit'), Icons.hourglass_bottom, context.t('weatherReport:sitOutTitle'),
                  context.t('weatherReport:sitOutBody'), 'sitOut'),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('weatherReport:decideLater'))),
        ],
      );
    },
  );
}

/// "You found: <technology> (Era N)" with the part of the tree around it.
Future<void> showFindDialog(BuildContext context, GameState state, String me, EventLogEntry entry) {
  final tree = TechTree.standard;
  final tech = entry.detail == 'resources' ? null : tree.byId(entry.detail);
  final done = state.researchOf(me).completed;
  return showDialog<void>(
    context: context,
    builder: (context) {
      Widget chip(String name, Color color, {bool dashed = false, IconData? icon}) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: color.withValues(alpha: dashed ? 0.04 : 0.16),
                border: Border.all(color: color, width: dashed ? 1 : 1.4)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
              Text(name, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          );
      Widget column(String title, List<Widget> chips) => Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: HudStyle.muted, fontSize: 11, letterSpacing: 1.0, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: chips),
            ]),
          );
      if (tech == null) {
        return AlertDialog(
          key: const ValueKey('findDialog'),
          backgroundColor: HudStyle.panelSolid,
          title: Text(context.t('weatherReport:ruinTitle')),
          content: Text(context.t('weatherReport:ruinMaterials', args: {
            'wood': 150 * entry.amount,
            'stone': 100 * entry.amount,
            'iron': 50 * entry.amount,
          })),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('weatherReport:ok')))],
        );
      }
      final needs = tech.requires;
      final next = [for (final t in tree.technologies) if (t.requires.contains(tech.id)) t];
      final missing = needs.where((r) => !done.contains(r)).toList();
      return AlertDialog(
        key: const ValueKey('findDialog'),
        backgroundColor: HudStyle.panelSolid,
        title: Row(children: [
          const Icon(Icons.search, color: HudStyle.gold),
          const SizedBox(width: 8),
          Expanded(child: Text(context.t('weatherReport:foundTech', args: {'name': tech.nameIn(context), 'era': tech.era}))),
        ]),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tech.descriptionIn(context), style: const TextStyle(fontSize: 13.5)),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                column(context.t('weatherReport:neededBefore'), [
                  if (needs.isEmpty)
                    Text(context.t('weatherReport:nothing'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
                  for (final r in needs)
                    done.contains(r)
                        ? chip(techNameIn(context, r), HudStyle.good, icon: Icons.check)
                        : chip(techNameIn(context, r), HudStyle.muted, dashed: true),
                ]),
                const Padding(padding: EdgeInsets.only(top: 6, left: 6, right: 6), child: Icon(Icons.arrow_forward, color: HudStyle.muted)),
                Padding(padding: const EdgeInsets.only(top: 14), child: chip(tech.nameIn(context), HudStyle.gold, icon: Icons.star)),
                const Padding(padding: EdgeInsets.only(top: 6, left: 6, right: 6), child: Icon(Icons.arrow_forward, color: HudStyle.muted)),
                column(context.t('weatherReport:opensUp'), [
                  if (next.isEmpty)
                    Text(context.t('weatherReport:nothingYet'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
                  for (final t in next) chip(t.nameIn(context), HudStyle.muted),
                ]),
              ]),
              if (missing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                      context.t('weatherReport:gap', count: missing.length, args: {
                        'names': missing.map((r) => techNameIn(context, r)).join(', '),
                        'tech': tech.nameIn(context),
                      }),
                      style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                ),
            ]),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('weatherReport:ok')))],
      );
    },
  );
}

/// The history of the events for the statistics: what is coming, what ran,
/// what it did.
class EventHistory extends StatelessWidget {
  final GameState state;
  final String me;
  const EventHistory({super.key, required this.state, required this.me});

  @override
  Widget build(BuildContext context) {
    if (!state.eventFrequency.isOn && state.events.log.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(context.t('weatherReport:eventsOff'), style: const TextStyle(color: HudStyle.muted)),
      );
    }
    final coming = EventRules.upcoming(state, me);
    final running = EventRules.activeFor(state, me);
    final past = EventRules.historyOf(state, me);
    Widget row(IconData icon, Color color, String text, String trailing) => Container(
          constraints: const BoxConstraints(minHeight: 34),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFF222C3A)))),
          child: Row(children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 13))),
            Text(trailing, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        );
    Widget head(String t) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(t, style: const TextStyle(color: HudStyle.gold, fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head(context.t('weatherReport:coming')),
      if (coming.isEmpty && running.isEmpty)
        Text(context.t('weatherReport:nothingAnnounced'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
      for (final e in running)
        row(EventLook.icon(e.kind), EventLook.color(e.kind),
            context.t('weatherReport:historyRunning', args: {'title': EventLook.title(e.kind, mild: e.mild)}),
            context.t('weatherReport:leftShort', count: e.roundsLeft(state.turn))),
      for (final f in coming)
        row(EventLook.icon(f.kind), EventLook.color(f.kind),
            context.t('weatherReport:historyComing', args: {'title': EventLook.title(f.kind, mild: f.mild), 'chance': EventLook.chance(f)}),
            context.t('weatherReport:roundNumber', args: {'round': f.start})),
      head(context.t('weatherReport:soFar')),
      if (past.isEmpty)
        Text(context.t('weatherReport:nothingHappened'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
      for (final e in past)
        row(EventLook.icon(e.kind), EventLook.color(e.kind), EventLook.logText(state, e),
            context.t('weatherReport:roundNumber', args: {'round': e.round})),
    ]);
  }
}
