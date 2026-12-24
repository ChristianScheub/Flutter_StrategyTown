// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/autopilot/architect_provider.dart';
import '../../services/autopilot/city_template.dart';
import 'city_template_map.dart';
import 'hud_style.dart';
import 'hud_window.dart';
import 'model_icon.dart';

/// The name of a template, "No template" for null.
String templateName(BuildContext context, CityTemplate? t) => context.t('cityTemplate:name_${t?.name ?? 'none'}');

/// The choice "none or one of the templates" as pills.
class TemplateChoice extends StatelessWidget {
  final CityTemplate? selected;
  final ValueChanged<CityTemplate?> onChanged;
  final String keyPrefix;

  const TemplateChoice({super.key, required this.selected, required this.onChanged, required this.keyPrefix});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in [null, ...CityTemplate.values])
          HudPill(
            key: ValueKey('$keyPrefix-${t?.name ?? 'none'}'),
            label: templateName(context, t),
            selected: selected == t,
            onTap: () => onChanged(t),
          ),
      ]);
}

/// The template of one city: the choice, the city as it would look on the map,
/// and every line with what it does there.
class CityTemplateWindow extends ConsumerStatefulWidget {
  final String cityId;
  const CityTemplateWindow({super.key, required this.cityId});

  static Future<void> show(BuildContext context, String cityId) =>
      HudWindow.show(context, CityTemplateWindow(cityId: cityId));

  @override
  ConsumerState<CityTemplateWindow> createState() => _CityTemplateWindowState();
}

class _CityTemplateWindowState extends ConsumerState<CityTemplateWindow> {
  (GameState, CityTemplate, List<Object?>)? _planKey;
  List<TemplateLine> _lines = const [];

  List<TemplateLine> _plan(GameState state, CityTemplate template) {
    final runner = ref.read(architectAutopilotProvider);
    final own = runner.jobsOf(widget.cityId);
    final taken = {
      for (final e in runner.plans.entries)
        if (e.key != widget.cityId)
          for (final j in e.value)
            if (j.site != null) j.site!,
    };
    // The search costs a few milliseconds: not again on every rebuild.
    final key = (state, template, <Object?>[for (final j in own) ...[j.id, j.site], ...taken]);
    final last = _planKey;
    if (last != null && identical(last.$1, state) && last.$2 == template && _same(last.$3, key.$3)) return _lines;
    _planKey = key;
    return _lines = TemplatePlanner.plan(state, state.currentPlayerId, widget.cityId, template,
        planned: own, taken: taken);
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  String _status(BuildContext context, TemplateLine l) => switch (l.status) {
        TemplateStatus.stands => context.t('cityTemplate:stands'),
        TemplateStatus.inPlan => context.t('cityTemplate:inPlan'),
        TemplateStatus.next => context.t('cityTemplate:next'),
        TemplateStatus.waits => switch (l.waits!) {
            TemplateWait.research => context.t('cityTemplate:waitResearch', args: {
                'tech': TechTree.standard.byId(l.tech ?? '')?.nameIn(context) ?? '',
              }),
            TemplateWait.cityLevel => context.t('cityTemplate:waitLevel', args: {'level': l.level}),
            TemplateWait.limit => context.t('cityTemplate:waitLimit',
                args: {'max': BuildRules.maxPerPlayer[l.type] ?? 0}),
            TemplateWait.landmarkTaken => context.t('cityTemplate:waitLandmarkTaken'),
            TemplateWait.landmarkSlot => context.t('cityTemplate:waitLandmarkSlot'),
            TemplateWait.noCoast => context.t('cityTemplate:waitCoast'),
            TemplateWait.noSite => context.t('cityTemplate:waitSite'),
          },
      };

  Widget _line(BuildContext context, TemplateLine l) {
    final color = templateColor(l.status);
    return HudCard(
      key: ValueKey('templateLine-${l.number}'),
      accent: color,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 2)),
          child: Text('${l.number}', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)),
        ),
        const SizedBox(width: 8),
        ModelIcon.building(l.type, size: 36),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.type.nameIn(context),
                style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 14.5)),
            const SizedBox(height: 2),
            Row(children: [
              Icon(templateIcon(l.status), size: 14, color: color),
              const SizedBox(width: 4),
              Expanded(child: Text(_status(context, l), style: TextStyle(color: color, fontSize: 12.5))),
            ]),
            for (final b in l.bonuses)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1, right: 4),
                    child: Icon(Icons.add_circle, size: 14, color: Color(0xFF6FE3FF)),
                  ),
                  Expanded(
                    child: Text(context.t('cityTemplate:bonus_${b.name}'),
                        style: const TextStyle(color: Color(0xFF6FE3FF), fontSize: 12.5)),
                  ),
                ]),
              ),
            // The architects cannot build barracks: that is a commander's job.
            if (l.type == BuildingType.barracks && l.status != TemplateStatus.stands)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(context.t('cityTemplate:needsCommander'),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _legend(BuildContext context) => Wrap(spacing: 12, runSpacing: 4, children: [
        for (final (status, key) in const [
          (TemplateStatus.stands, 'legendStands'),
          (TemplateStatus.next, 'legendNext'),
          (TemplateStatus.inPlan, 'legendPlan'),
          (TemplateStatus.waits, 'legendWaits'),
        ])
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                    border: Border.all(color: templateColor(status), width: 2), borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 4),
            Text(context.t('cityTemplate:$key'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 14, height: 3, color: const Color(0xFF6FE3FF)),
          const SizedBox(width: 4),
          Text(context.t('cityTemplate:legendBonus'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        ]),
      ]);

  @override
  Widget build(BuildContext context) {
    final runner = ref.watch(architectAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final area = CityArea.of(state);
    final city = area.cities.where((c) => c.id == widget.cityId).firstOrNull;
    final template = runner.settings.templates[widget.cityId];
    final lines = template == null || city == null ? const <TemplateLine>[] : _plan(state, template);
    final height = (MediaQuery.sizeOf(context).height * 0.38).clamp(220.0, 420.0);

    return HudWindow(
      title: context.t('cityTemplate:title', args: {'name': area.nameOf(widget.cityId)}),
      icon: Icons.dashboard_customize_outlined,
      maxWidth: 720,
      child: ListView(
        key: const ValueKey('cityTemplateWindow'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        children: [
          TemplateChoice(
              keyPrefix: 'template',
              selected: template,
              onChanged: (t) => runner.update(runner.settings.withTemplate(widget.cityId, t))),
          const SizedBox(height: 10),
          if (template == null)
            Text(context.t('cityTemplate:noneHelp'), style: const TextStyle(color: HudStyle.muted, fontSize: 13))
          else ...[
            SizedBox(
              height: height,
              child: CityTemplateMap(
                  key: ValueKey('templatePreview-${template.name}'),
                  state: state,
                  cityId: widget.cityId,
                  lines: lines),
            ),
            const SizedBox(height: 6),
            _legend(context),
            const SizedBox(height: 10),
            Text(context.t('cityTemplate:previewOnly'),
                key: const ValueKey('templatePreviewOnly'),
                style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
            const SizedBox(height: 8),
            for (final l in lines) _line(context, l),
            if (template == CityTemplate.frontier)
              CheckboxListTile(
                key: const ValueKey('templateSoldier'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(context.t('cityTemplate:soldier'), style: const TextStyle(color: HudStyle.text, fontSize: 14)),
                subtitle: Text(context.t('cityTemplate:soldierHelp'),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                value: runner.settings.soldierInWar,
                onChanged: (v) => runner.update(runner.settings.copyWith(soldierInWar: v ?? false)),
              ),
            HudHelp(text: context.t('cityTemplate:help')),
          ],
        ],
      ),
    );
  }
}
