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

/// The choice "none or one of the templates" as pills: wrapped, or in one
/// row that scrolls ([oneRow]). The one in use ([inUse]) has a check.
class TemplateChoice extends StatelessWidget {
  final CityTemplate? selected;
  final ValueChanged<CityTemplate?> onChanged;
  final String keyPrefix;
  final bool oneRow;
  final (CityTemplate?,)? inUse;

  /// Put on the pill of [selected], to scroll it into view.
  final Key? selectedKey;

  const TemplateChoice(
      {super.key,
      required this.selected,
      required this.onChanged,
      required this.keyPrefix,
      this.oneRow = false,
      this.inUse,
      this.selectedKey});

  @override
  Widget build(BuildContext context) {
    final pills = [
      for (final t in [null, ...CityTemplate.values])
        Builder(
          builder: (context) => HudPill(
            key: ValueKey('$keyPrefix-${t?.name ?? 'none'}'),
            label: inUse != null && inUse!.$1 == t ? '✓ ${templateName(context, t)}' : templateName(context, t),
            selected: selected == t,
            onTap: () {
              // In one row a pill tapped half off the end comes into view.
              if (oneRow) Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 200));
              onChanged(t);
            },
          ),
        ),
    ];
    if (!oneRow) return Wrap(spacing: 8, runSpacing: 8, children: pills);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (i, pill) in pills.indexed)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
            child: selected == (i == 0 ? null : CityTemplate.values[i - 1])
                ? KeyedSubtree(key: selectedKey, child: pill)
                : pill,
          ),
      ]),
    );
  }
}

/// The row of a city that opens its template.
class TemplateRow extends StatelessWidget {
  final CityTemplate? template;
  final VoidCallback onTap;

  const TemplateRow({super.key, required this.template, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          child: Row(children: [
            const Icon(Icons.dashboard_customize_outlined, size: 18, color: HudStyle.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  template == null
                      ? context.t('cityTemplate:choose')
                      : context.t('cityTemplate:cityRow', args: {'name': templateName(context, template)}),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13.5)),
            ),
            const Icon(Icons.chevron_right, color: HudStyle.muted),
          ]),
        ),
      );
}

/// The template of one city: looking through the templates, the city as it
/// would look on the map, every line with what it does there, and the button
/// that takes the one looked at.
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

  /// The template looked at (null: not chosen here yet, then the one in use).
  (CityTemplate?,)? _looked;
  bool _showTemplate = true;
  int? _highlight;
  final GlobalKey _selectedPill = GlobalKey();

  @override
  void initState() {
    super.initState();
    // The template in use may be off the end of the row.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pill = _selectedPill.currentContext;
      if (pill != null) Scrollable.ensureVisible(pill, alignment: 0.5);
    });
  }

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
        // The architects cannot build barracks: that is a commander's job.
        TemplateStatus.next =>
          context.t(l.type == BuildingType.barracks ? 'cityTemplate:youBuild' : 'cityTemplate:next'),
        TemplateStatus.waits => switch (l.waits!) {
            TemplateWait.research => context.t('cityTemplate:waitResearch', args: {
                'tech': TechTree.standard.byId(l.tech ?? '')?.nameIn(context) ?? '',
              }),
            TemplateWait.cityLevel => context.t('cityTemplate:waitLevel', args: {'level': l.level}),
            TemplateWait.limit =>
              context.t('cityTemplate:notLimit', args: {'max': BuildRules.maxPerPlayer[l.type] ?? 0}),
            TemplateWait.landmarkTaken => context.t('cityTemplate:notLandmarkTaken'),
            TemplateWait.landmarkSlot => context.t('cityTemplate:waitLandmarkSlot'),
            TemplateWait.noCoast => context.t('cityTemplate:notCoast'),
            TemplateWait.noSite => context.t('cityTemplate:waitSite'),
          },
      };

  Widget _line(BuildContext context, TemplateLine l) {
    final color = templateColor(l);
    final chosen = _highlight == l.number;
    return InkWell(
      key: ValueKey('templateLine-${l.number}'),
      onTap: l.site == null
          ? null
          : () => setState(() {
                _highlight = chosen ? null : l.number;
                _showTemplate = true;
              }),
      child: HudCard(
        accent: color,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: chosen ? color : null,
                border: Border.all(color: color, width: 2)),
            child: Text('${l.number}',
                style: TextStyle(
                    color: chosen ? const Color(0xFF131A24) : color, fontWeight: FontWeight.w800, fontSize: 12)),
          ),
          const SizedBox(width: 8),
          ModelIcon.building(l.type, size: 36),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.type.nameIn(context),
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 14.5)),
              const SizedBox(height: 2),
              _iconText(templateIcon(l), _status(context, l), color),
              for (final b in l.bonuses)
                if (!l.impossible)
                  _iconText(Icons.add_circle, context.t('cityTemplate:bonus_${b.name}'), templateBonusColor),
              if (l.type == BuildingType.barracks && l.status == TemplateStatus.waits)
                _iconText(Icons.person, context.t('cityTemplate:youBuild'), HudStyle.muted),
            ]),
          ),
        ]),
      ),
    );
  }

  static Widget _iconText(IconData icon, String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 1, right: 4), child: Icon(icon, size: 14, color: color)),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12.5))),
        ]),
      );

  /// Only what is on the map, with the same icons as the list.
  Widget _legend(BuildContext context, List<TemplateLine> lines) {
    final kinds = <String, TemplateLine>{};
    for (final l in lines) {
      final key = l.impossible
          ? 'legendImpossible'
          : switch (l.status) {
              TemplateStatus.stands => 'legendStands',
              TemplateStatus.next => 'legendNext',
              TemplateStatus.inPlan => 'legendPlan',
              TemplateStatus.waits => 'legendWaits',
            };
      kinds.putIfAbsent(key, () => l);
    }
    Widget entry(Widget mark, String key) => Row(mainAxisSize: MainAxisSize.min, children: [
          mark,
          const SizedBox(width: 4),
          Text(context.t('cityTemplate:$key'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        ]);
    return Wrap(spacing: 12, runSpacing: 4, children: [
      for (final e in kinds.entries) entry(Icon(templateIcon(e.value), size: 14, color: templateColor(e.value)), e.key),
      if (lines.any((l) => l.bonuses.isNotEmpty))
        entry(Container(width: 14, height: 3, color: templateBonusColor), 'legendBonus'),
    ]);
  }

  /// "Research: faster research · 4 buildable, 2 waiting".
  String _summary(BuildContext context, CityTemplate template, List<TemplateLine> lines) {
    int n(bool Function(TemplateLine) test) => lines.where(test).length;
    final counts = [
      for (final (key, count) in [
        ('countStands', n((l) => l.status == TemplateStatus.stands)),
        ('countPlan', n((l) => l.status == TemplateStatus.inPlan)),
        ('countNext', n((l) => l.status == TemplateStatus.next)),
        ('countWaits', n((l) => l.status == TemplateStatus.waits && !l.impossible)),
        ('countImpossible', n((l) => l.impossible)),
      ])
        if (count > 0) context.t('cityTemplate:$key', args: {'n': count}),
    ];
    return '${context.t('cityTemplate:goal_${template.name}')} · ${counts.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    final runner = ref.watch(architectAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final area = CityArea.of(state);
    final city = area.cities.where((c) => c.id == widget.cityId).firstOrNull;
    final name = area.nameOf(widget.cityId);
    final saved = runner.settings.templates[widget.cityId];
    final template = _looked == null ? saved : _looked!.$1;
    final lines = template == null || city == null ? const <TemplateLine>[] : _plan(state, template);
    final height = (MediaQuery.sizeOf(context).height * 0.3).clamp(180.0, 320.0);
    const inset = EdgeInsets.symmetric(horizontal: 12);

    return HudWindow(
      title: context.t('cityTemplate:title', args: {'name': name}),
      icon: Icons.dashboard_customize_outlined,
      maxWidth: 720,
      // The choice and the map stay; the list scrolls under them.
      child: Column(key: const ValueKey('cityTemplateWindow'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TemplateChoice(
              keyPrefix: 'template',
              oneRow: true,
              selectedKey: _selectedPill,
              inUse: (saved,),
              selected: template,
              onChanged: (t) => setState(() {
                    _looked = (t,);
                    _highlight = null;
                  })),
        ),
        Padding(
          padding: inset,
          child: Text(template == null ? context.t('cityTemplate:noneHelp') : _summary(context, template, lines),
              key: const ValueKey('templateSummary'),
              style: const TextStyle(color: HudStyle.text, fontSize: 13)),
        ),
        const SizedBox(height: 6),
        if (template != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: HudSegments<bool>(
              values: const [false, true],
              selected: _showTemplate,
              label: (v) => context.t(v ? 'cityTemplate:modeWith' : 'cityTemplate:modeNow'),
              keyOf: (v) => ValueKey(v ? 'templateModeWith' : 'templateModeNow'),
              onChanged: (v) => setState(() => _showTemplate = v),
            ),
          ),
        Padding(
          padding: inset,
          child: SizedBox(
            height: height,
            child: CityTemplateMap(
                key: ValueKey('templatePreview-${template?.name}'),
                state: state,
                cityId: widget.cityId,
                lines: lines,
                showTemplate: template != null && _showTemplate,
                highlight: _highlight),
          ),
        ),
        Expanded(
          child: ListView(
            key: const ValueKey('templateList'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            children: [
              if (template != null) ...[
                // Under "Now" nothing of it is on the map.
                if (_showTemplate) ...[_legend(context, lines), const SizedBox(height: 8)],
                Text(context.t('cityTemplate:previewOnly'),
                    key: const ValueKey('templatePreviewOnly'),
                    style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
                const SizedBox(height: 8),
                for (final l in lines) _line(context, l),
                if (template == CityTemplate.frontier)
                  // Greyed out until the automation exists.
                  CheckboxListTile(
                    key: const ValueKey('templateSoldier'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(context.t('cityTemplate:soldier'),
                        style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
                    subtitle: Text(context.t('cityTemplate:soldierHelp'),
                        style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                    value: runner.settings.soldierInWar,
                    onChanged: null,
                  ),
                HudHelp(text: context.t('cityTemplate:help')),
              ],
            ],
          ),
        ),
        const Divider(height: 1, color: HudStyle.rim),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: FilledButton(
            key: const ValueKey('templateUse'),
            onPressed: template == saved
                ? null
                : () => runner.update(runner.settings.withTemplate(widget.cityId, template)),
            child: Text(
              template == saved
                  ? context.t('cityTemplate:inUse', args: {'template': templateName(context, saved)})
                  : template == null
                      ? context.t('cityTemplate:useNone', args: {'city': name})
                      : context.t('cityTemplate:use', args: {'template': templateName(context, template), 'city': name}),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ]),
    );
  }
}
