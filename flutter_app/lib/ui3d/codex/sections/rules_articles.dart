// What each rules article says: its sentences and its drawings. The numbers
// come from the rules (RuleCodex), the words from the translations file.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../l10n/app_texts.dart';
import '../../../l10n/engine_texts.dart';
import '../../../utils/amounts.dart';
import '../../hud/hud_style.dart';
import '../../hud/unit_counter_lines.dart';
import '../codex_art.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';
import 'counter_types_widgets.dart';
import 'rules_widgets.dart';

/// The icon of an article, in the list and in links to it.
IconData ruleIcon(RuleArticle a) => switch (a) {
      RuleArticle.turns => Icons.hourglass_bottom,
      RuleArticle.cities => Icons.location_city,
      RuleArticle.capital => Icons.workspace_premium_rounded,
      RuleArticle.borders => Icons.grid_on,
      RuleArticle.combat => Icons.shield_outlined,
      RuleArticle.counterTypes => Icons.compare_arrows,
      RuleArticle.veterans => Icons.military_tech_outlined,
      RuleArticle.eras => Icons.science_outlined,
      RuleArticle.diplomacy => Icons.handshake_outlined,
      RuleArticle.events => Icons.thunderstorm_outlined,
      RuleArticle.fog => Icons.visibility_off_outlined,
      RuleArticle.seaair => Icons.sailing_outlined,
      RuleArticle.missiles => Icons.rocket_launch_outlined,
      RuleArticle.victory => Icons.emoji_events_outlined,
    };

/// An article: the line of the list, the first words of its page, and its
/// blocks. [words] is all of it in plain text, for the search.
class RuleDoc {
  final RuleArticle article;
  final CodexContext codex;

  /// The values of the placeholders.
  final Map<String, Object> _numbers;

  late final String title, subtitle, intro;
  final blocks = <(String, Widget)>[];
  final _words = StringBuffer();

  /// The entries a row of the article leads to already.
  final _linked = <CodexRef>{};

  RuleDoc(this.codex, this.article) : _numbers = RuleCodex.numbers(article) {
    final (title, subtitle, intro) = switch (article) {
      RuleArticle.turns => ('codexRules:turns.title', 'codexRules:turns.subtitle', 'codexRules:turns.intro'),
      RuleArticle.cities => ('codexRules:cities.title', 'codexRules:cities.subtitle', 'codexRules:cities.intro'),
      RuleArticle.capital => ('codexRules:capital.title', 'codexRules:capital.subtitle', 'codexRules:capital.intro'),
      RuleArticle.borders => ('codexRules:borders.title', 'codexRules:borders.subtitle', 'codexRules:borders.intro'),
      RuleArticle.combat => ('codexRules:combat.title', 'codexRules:combat.subtitle', 'codexRules:combat.intro'),
      RuleArticle.counterTypes =>
        ('codexRules:counterTypes.title', 'codexRules:counterTypes.subtitle', 'codexRules:counterTypes.intro'),
      RuleArticle.veterans =>
        ('codexRules:veterans.title', 'codexRules:veterans.subtitle', 'codexRules:veterans.intro'),
      RuleArticle.eras => ('codexRules:eras.title', 'codexRules:eras.subtitle', 'codexRules:eras.intro'),
      RuleArticle.diplomacy =>
        ('codexRules:diplomacy.title', 'codexRules:diplomacy.subtitle', 'codexRules:diplomacy.intro'),
      RuleArticle.events => ('codexRules:events.title', 'codexRules:events.subtitle', 'codexRules:events.intro'),
      RuleArticle.fog => ('codexRules:fog.title', 'codexRules:fog.subtitle', 'codexRules:fog.intro'),
      RuleArticle.seaair => ('codexRules:seaair.title', 'codexRules:seaair.subtitle', 'codexRules:seaair.intro'),
      RuleArticle.missiles =>
        ('codexRules:missiles.title', 'codexRules:missiles.subtitle', 'codexRules:missiles.intro'),
      RuleArticle.victory => ('codexRules:victory.title', 'codexRules:victory.subtitle', 'codexRules:victory.intro'),
    };
    this.title = _t(title);
    this.subtitle = _t(subtitle);
    this.intro = _t(intro);
    switch (article) {
      case RuleArticle.turns:
        _turns();
      case RuleArticle.cities:
        _cities();
      case RuleArticle.capital:
        _capital();
      case RuleArticle.borders:
        _borders();
      case RuleArticle.combat:
        _combat();
      case RuleArticle.counterTypes:
        _counterTypes();
      case RuleArticle.veterans:
        _veterans();
      case RuleArticle.eras:
        _eras();
      case RuleArticle.diplomacy:
        _diplomacy();
      case RuleArticle.events:
        _events();
      case RuleArticle.fog:
        _fog();
      case RuleArticle.seaair:
        _seaair();
      case RuleArticle.missiles:
        _missiles();
      case RuleArticle.victory:
        _victory();
    }
    _links();
  }

  /// Everything the article says.
  String get words => _words.toString();

  BuildContext get _context => codex.strings.context;

  /// A sentence of the file, noted for the search.
  String _t(String key, [Map<String, Object> more = const {}, int? count]) {
    final text = _context.t(key, args: {..._numbers, ...more}, count: count);
    _words.writeln(text);
    return text;
  }

  String _name(UnitType t) => _note(t.nameIn(_context));
  String _building(BuildingType t) => _note(t.nameIn(_context));

  String _note(String word) {
    _words.writeln(word);
    return word;
  }

  void _block(String title, Widget child) => blocks.add((title, child));

  Widget _unitArt(UnitType t, double size) => CodexArt.unit(t, size: size);
  Widget _buildingArt(BuildingType t, double size) => CodexArt.building(t, size: size);
  Widget _icon(IconData icon) => Icon(icon, size: 20, color: HudStyle.gold);

  /// What a tap on an entry of the page does.
  VoidCallback _goTo(CodexRef ref) {
    _linked.add(ref);
    return () => codex.open(ref);
  }

  RuleRow _buildingRow(BuildingType t, {String text = '', String value = ''}) => RuleRow(
        leading: _buildingArt(t, 28),
        title: _building(t),
        text: text,
        value: value,
        onTap: _goTo(CodexRef.building(t)),
      );

  RuleRow _unitRow(UnitType t, {String text = '', String value = ''}) => RuleRow(
        leading: _unitArt(t, 28),
        title: _name(t),
        text: text,
        value: value,
        onTap: _goTo(CodexRef.unit(t)),
      );

  // ---- the articles ---------------------------------------------------------

  void _turns() {
    _block(
        _t('codexRules:turns.flowTitle'),
        RuleFlow([
          (Icons.smart_toy_outlined, _t('codexRules:turns.flow1'), _t('codexRules:turns.flow1Text')),
          (Icons.gps_fixed, _t('codexRules:turns.flow2'), _t('codexRules:turns.flow2Text')),
          (Icons.savings_outlined, _t('codexRules:turns.flow3'), _t('codexRules:turns.flow3Text')),
          (Icons.science_outlined, _t('codexRules:turns.flow4'), _t('codexRules:turns.flow4Text')),
          (Icons.healing, _t('codexRules:turns.flow5'), _t('codexRules:turns.flow5Text')),
          (Icons.flag_outlined, _t('codexRules:turns.flow6'), _t('codexRules:turns.flow6Text')),
        ]));
    _block(
        _t('codexRules:turns.actionsTitle'),
        RuleBullets([
          _t('codexRules:turns.actions1'),
          _t('codexRules:turns.actions2'),
          _t('codexRules:turns.actions3'),
        ]));
    _block(
        _t('codexRules:turns.resourcesTitle'),
        RuleBullets([
          _t('codexRules:turns.resources1'),
          _t('codexRules:turns.resources2'),
          _t('codexRules:turns.resources3'),
        ]));
    _block(
        _t('codexRules:turns.foodTitle'),
        RuleBullets([
          _t('codexRules:turns.food1'),
          _t('codexRules:turns.food2'),
          _t('codexRules:turns.food3'),
        ]));
  }

  void _cities() {
    _block(_t('codexRules:cities.foundTitle'),
        RuleBullets([_t('codexRules:cities.found1'), _t('codexRules:cities.found2')]));
    final names = [
      _t('codexRules:cities.village'),
      _t('codexRules:cities.town'),
      _t('codexRules:cities.city'),
      _t('codexRules:cities.capital'),
    ];
    _block(
        _t('codexRules:cities.stagesTitle'),
        RuleCards([
          for (final (i, s) in RuleCodex.cityStages.indexed)
            (
              i == 3 ? Icons.star_outline : Icons.location_city,
              names[i],
              [_t('codexRules:cities.stageLevel', {'level': s.level})],
              [
                s.people == 0
                    ? _t('codexRules:cities.stageStart', {'radius': s.radius})
                    : _t('codexRules:cities.stageFacts', {'radius': s.radius, 'people': s.people})
              ],
            ),
        ], minWidth: 130));
    _block(
        _t('codexRules:cities.growTitle'),
        RuleBullets([
          _t('codexRules:cities.grow1'),
          _t('codexRules:cities.grow2'),
          _t('codexRules:cities.grow3'),
          _t('codexRules:cities.grow4'),
        ]));
    _block(_t('codexRules:cities.capitalTitle'),
        RuleBullets([_t('codexRules:cities.capital1'), _t('codexRules:cities.capital2')]));
    _block(_t('codexRules:cities.fallTitle'),
        RuleBullets([_t('codexRules:cities.fall1'), _t('codexRules:cities.fall2')]));
  }

  void _capital() {
    _block(
        _t('codexRules:capital.yoursTitle'),
        RuleBullets([
          _t('codexRules:capital.yours1'),
          _t('codexRules:capital.yours2'),
          _t('codexRules:capital.yours3'),
        ]));
    _block(
        _t('codexRules:capital.takenTitle'),
        RuleBullets([
          for (var i = 1; i <= 7; i++) _t('codexRules:capital.taken$i'),
        ]));
    _block(
        _t('codexRules:capital.priceTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RuleTable([
            for (final p in RuleCodex.capitalPrices)
              RuleRow(
                leading: _icon(Icons.workspace_premium_rounded),
                title: _note(eraNameIn(_context, p.era)),
                value: _t('codexRules:capital.priceValue', {'amount': shortCost(p.amount)}),
              ),
          ]),
          const SizedBox(height: 8),
          RuleBullets([_t('codexRules:capital.price1'), _t('codexRules:capital.price2')]),
        ]));
    _block(_t('codexRules:capital.campaignTitle'), RuleBullets([_t('codexRules:capital.campaign1')]));
  }

  void _borders() {
    _block(
        _t('codexRules:borders.claimsTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RuleTable([
            for (final claim in RuleCodex.claims)
              _buildingRow(
                claim.building,
                text: claim.growsAt.isEmpty
                    ? ''
                    : _t('codexRules:borders.grows', {'level': claim.growsAt.first, 'level2': claim.growsAt.last}),
                value: _t('codexRules:borders.radius', {'radius': claim.radius}),
              ),
          ]),
          const SizedBox(height: 8),
          RuleBullets([_t('codexRules:borders.claimsNote')]),
        ]));
    _block(_t('codexRules:borders.rankTitle'),
        RuleBullets([_t('codexRules:borders.rank1'), _t('codexRules:borders.rank2')]));
    _block(
        _t('codexRules:borders.crossTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RuleCards([
            (Icons.lock_open, _t('codexRules:borders.open'), [_t('codexRules:borders.openText')], const []),
            (Icons.lock_outline, _t('codexRules:borders.closed'), [_t('codexRules:borders.closedText')], const []),
          ], minWidth: 130),
          const SizedBox(height: 10),
          RuleBullets([
            _t('codexRules:borders.cross1'),
            _t('codexRules:borders.cross2'),
            _t('codexRules:borders.cross3'),
          ]),
        ]));
  }

  void _combat() {
    _block(
        _t('codexRules:combat.flowTitle'),
        RuleFlow([
          (Icons.gps_fixed, _t('codexRules:combat.attack'), _t('codexRules:combat.attackText')),
          (Icons.compare_arrows, _t('codexRules:combat.counter'), _t('codexRules:combat.counterText')),
          (Icons.military_tech_outlined, _t('codexRules:combat.bonus'), _t('codexRules:combat.bonusText')),
          (Icons.shield_outlined, _t('codexRules:combat.defence'), _t('codexRules:combat.defenceText')),
        ]));
    _block(
        _t('codexRules:combat.counter'),
        RuleChips([
          (
            const ValueKey('rule-counter-types'),
            ruleIcon(RuleArticle.counterTypes),
            _context.t(_titleKey(RuleArticle.counterTypes)),
            () => codex.open(CodexRef.counterTypes()),
          ),
        ]));
    _block(
        _t('codexRules:combat.rulesTitle'),
        RuleBullets([
          _t('codexRules:combat.rule1'),
          _t('codexRules:combat.rule2'),
          _t('codexRules:combat.rule3'),
        ]));
    _block(
        _t('codexRules:combat.matchupsTitle'),
        Column(children: [
          for (final m in RuleCodex.matchups)
            RuleMatchupRow(
              attackerArt: _unitArt(m.attacker, 34),
              attacker: _name(m.attacker),
              factor: _note('×${_f(m.factor)}'),
              defenderArt: _unitArt(m.defender, 34),
              defender: _name(m.defender),
              onAttacker: _goTo(CodexRef.unit(m.attacker)),
              onDefender: _goTo(CodexRef.unit(m.defender)),
            ),
        ]));
    _block(
        _t('codexRules:combat.defenceTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RuleTable([
            for (final g in RuleCodex.garrisons)
              _buildingRow(
                g.building,
                text: _t(
                    g.building == BuildingType.barracks
                        ? 'codexRules:combat.garrisonRoomGrows'
                        : 'codexRules:combat.garrisonRoom',
                    {'room': g.room}),
                value: _t('codexRules:combat.garrisonPlus', {'bonus': g.bonus}),
              ),
          ]),
          const SizedBox(height: 8),
          RuleBullets([_t('codexRules:combat.gap')]),
        ]));
    _block(
        _t('codexRules:combat.buildingsTitle'),
        RuleBullets([
          _t('codexRules:combat.building1'),
          _t('codexRules:combat.building2'),
          _t('codexRules:combat.building3'),
          _t('codexRules:combat.building4'),
        ]));
    _block(_t('codexRules:combat.towersTitle'),
        RuleBullets([_t('codexRules:combat.tower1'), _t('codexRules:combat.tower2')]));
  }

  // ---- counter types --------------------------------------------------------

  String _role(CombatRole role) => _note(role.nameIn(_context));

  /// "1.6" as the other screens write a factor.
  static String _f(double factor) => UnitCounterLines.factorText(factor);

  String _roles(Iterable<CombatRole> roles) => roles.map(_role).join(', ');

  void _counterTypes() {
    final example = [
      for (final s in CounterCodex.example)
        (
          strike: s,
          art: _unitArt(s.attacker, 34),
          title: _t('codexRules:counterTypes.strike',
              {'attacker': _name(s.attacker), 'defender': _name(s.defender)}),
          calculation: _t('codexRules:counterTypes.calculation', {
            'attack': s.attack,
            'defence': s.defencePercent,
            'raw': s.raw,
            'factor': _f(s.factor),
            'damage': s.damage,
          }),
          share: _t('codexRules:counterTypes.share',
              {'share': s.healthPercent, 'health': s.health, 'strikes': s.strikesToFall}),
        ),
    ];
    _block(
        _t('codexRules:counterTypes.meleeTitle'),
        MeleeCard(
          text: _t('codexRules:counterTypes.meleeText'),
          harder: _t('codexRules:counterTypes.meleeHarder', {
            'types': [
              for (final e in CounterCodex.meleeAgainstShooters) '${_role(e.role)} ×${_f(e.factor)}'
            ].join(', '),
          }),
          strikes: example,
          exceptions: [
            for (final t in CounterCodex.shootingDownFoot)
              _t('codexRules:counterTypes.meleeException', {
                'type': _role(t.role),
                'attackers': _roles(CounterCodex.meleeSofterAgainst(t.role)),
              }),
          ],
        ));
    for (final domain in CounterDomain.values) {
      final types = [for (final t in CounterCodex.types) if (t.domain == domain) t];
      if (types.isEmpty) continue;
      _block(
          _t('codexRules:counterTypes.${domain.name}'),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (domain == CounterDomain.air)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RuleBullets([
                    _t('codexRules:counterTypes.parked', {'factor': _f(CounterTable.maxMatchup)})
                  ])),
            for (final type in types) _typeTile(type),
          ]));
    }
    if (CounterCodex.untyped.isNotEmpty) {
      _block(
          _t('codexRules:counterTypes.untypedTitle'),
          RuleBullets([
            _t('codexRules:counterTypes.untyped', {'units': CounterCodex.untyped.map(_name).join(', ')})
          ]));
    }
  }

  /// "Ranged ×1.2", with what cannot be shot at in flight.
  String _line(CounterLine l) => [
        '${_role(l.role)} ×${_f(l.factor)}',
        if (l.unreached.isNotEmpty)
          _t('codexRules:counterTypes.unitsNotInFlight', {'units': l.unreached.map(_name).join(', ')}),
      ].join(' ');

  Widget _typeTile(CounterType type) {
    final by = [
      for (final l in type.hitHarderBy) _line(l),
      for (final g in type.hitHarderByUnits) '${g.units.map(_name).join(', ')} ×${_f(g.factor)}',
    ];
    final sections = [
      if (type.harder.isNotEmpty)
        (_t('codexUnits:strongAgainst'), HudStyle.good, type.harder.map(_line).join(' · ')),
      if (type.softer.isNotEmpty)
        (_t('codexUnits:weakAgainst'), HudStyle.bad, type.softer.map(_line).join(' · ')),
      if (by.isNotEmpty) (_t('codexUnits:counteredBy'), HudStyle.bad, by.join(' · ')),
      if (type.extras.isNotEmpty)
        (
          _t('codexRules:counterTypes.extrasTitle'),
          HudStyle.gold,
          [
            for (final x in type.extras)
              _t('codexRules:counterTypes.extra', {
                'units': x.units.map(_name).join(', '),
                'factor': _f(x.factor),
                'domain': _t('codexUnits:domain.${x.against.name}'),
              }),
            _t('codexRules:counterTypes.extraRule', {'cap': _f(CounterTable.maxMatchup)}),
          ].join('\n'),
        ),
    ];
    return CounterTypeTile(
      key: ValueKey('counter-type-${type.role.name}'),
      art: _unitArt(UnitProfile.exampleOf(type.role)!, 36),
      title: _role(type.role),
      subtitle: [
        type.units.map(_name).join(', '),
        if (type.shootsDownFoot)
          _t('codexRules:counterTypes.hitsHarder', {'type': _role(CombatRole.footman)}),
      ].join(' · '),
      unitsTitle: _t('codexRules:counterTypes.units'),
      units: [
        for (final t in type.units)
          (ValueKey('counter-unit-${t.name}'), _name(t), () => codex.open(CodexRef.unit(t))),
      ],
      sections: sections,
      notes: [if (sections.isEmpty) _t('codexRules:counterTypes.noFactors')],
      open: codex.part == type.role.name,
    );
  }

  void _veterans() {
    final names = {
      UnitRank.recruit: _t('codexRules:veterans.recruit'),
      UnitRank.veteran: _t('codexRules:veterans.veteran'),
      UnitRank.elite: _t('codexRules:veterans.elite'),
    };
    _block(
        _t('codexRules:veterans.ranksTitle'),
        RuleCards([
          for (final r in RuleCodex.ranks)
            (
              switch (r.rank) {
                UnitRank.recruit => Icons.person_outline,
                UnitRank.veteran => Icons.keyboard_arrow_up,
                UnitRank.elite => Icons.keyboard_double_arrow_up,
              },
              names[r.rank]!,
              [_t('codexRules:veterans.xp', {'xp': r.xp})],
              [
                if (r.attackPercent == 0) _t('codexRules:veterans.none'),
                if (r.attackPercent > 0) _t('codexRules:veterans.attack', {'percent': r.attackPercent}),
                if (r.defencePoints > 0) _t('codexRules:veterans.defence', {'points': r.defencePoints}),
              ],
            ),
        ]));
    _block(
        _t('codexRules:veterans.earnTitle'),
        RuleBullets([
          _t('codexRules:veterans.earn1'),
          _t('codexRules:veterans.earn2'),
          _t('codexRules:veterans.earn3'),
        ]));
    _block(_t('codexRules:veterans.keepTitle'),
        RuleBullets([_t('codexRules:veterans.keep1'), _t('codexRules:veterans.keep2')]));
  }

  void _eras() {
    _block(_t('codexRules:eras.howTitle'), RuleBullets([_t('codexRules:eras.how1'), _t('codexRules:eras.how2')]));
    _block(
        _t('codexRules:eras.erasTitle'),
        RuleTable([
          for (final e in RuleCodex.eras)
            RuleRow(
              leading: CodexEraBadge(e.era.number),
              title: _note(e.era.nameIn(_context)),
              text: e.keyTech == null
                  ? _t('codexRules:eras.eraLast')
                  : _t('codexRules:eras.eraKey', {'tech': e.keyTech!.nameIn(_context)}),
              onTap: e.keyTech == null ? null : _goTo(CodexRef.tech(e.keyTech!.id)),
            ),
        ]));
    _block(_t('codexRules:eras.nextTitle'), RuleBullets([_t('codexRules:eras.next1')]));
    _block(
        _t('codexRules:eras.catchTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CodexStatGrid(columns: 2, stats: [
            (Icons.visibility_outlined, '−${_numbers['rival']} %', _t('codexRules:eras.rival')),
            (Icons.group_outlined, '−${_numbers['ally']} %', _t('codexRules:eras.ally')),
          ]),
          const SizedBox(height: 8),
          RuleBullets([_t('codexRules:eras.catchNote')]),
        ]));
    _block(
        _t('codexRules:eras.masteryTitle'),
        RuleBullets([
          _t('codexRules:eras.mastery1'),
          _t('codexRules:eras.mastery2'),
          _t('codexRules:eras.mastery3'),
        ]));
    _block(_t('codexRules:eras.tradeTitle'), RuleBullets([_t('codexRules:eras.trade1')]));
  }

  void _diplomacy() {
    _block(
        _t('codexRules:diplomacy.statesTitle'),
        RuleCards([
          (Icons.gavel, _t('codexRules:diplomacy.war'), [_t('codexRules:diplomacy.warText')], const []),
          (Icons.flag_outlined, _t('codexRules:diplomacy.peace'), [_t('codexRules:diplomacy.peaceText')], const []),
          (Icons.shield_outlined, _t('codexRules:diplomacy.pact'), [_t('codexRules:diplomacy.pactText')], const []),
          (Icons.groups_outlined, _t('codexRules:diplomacy.alliance'), [_t('codexRules:diplomacy.allianceText')], const []),
        ], minWidth: 130));
    _block(
        _t('codexRules:diplomacy.rulesTitle'),
        RuleBullets([
          _t('codexRules:diplomacy.offer1'),
          _t('codexRules:diplomacy.offer2'),
          _t('codexRules:diplomacy.offer3'),
        ]));
    _block(
        _t('codexRules:diplomacy.dealsTitle'),
        RuleBullets([
          _t('codexRules:diplomacy.deal1'),
          _t('codexRules:diplomacy.deal2'),
          _t('codexRules:diplomacy.deal3'),
          _t('codexRules:diplomacy.deal4'),
        ]));
    _block(_t('codexRules:diplomacy.marketTitle'), RuleBullets([_t('codexRules:diplomacy.market1')]));
    _block(_t('codexRules:diplomacy.spyTitle'), RuleBullets([_t('codexRules:diplomacy.spy1')]));
  }

  void _events() {
    _block(
        _t('codexRules:events.warnTitle'),
        CodexStatGrid(columns: 4, stats: [
          (Icons.radar, '${_numbers['foresight']}', _t('codexRules:events.foresight')),
          (Icons.event_repeat, '${_numbers['rare']}', _t('codexRules:events.everyRare')),
          (Icons.event_repeat, '${_numbers['normal']}', _t('codexRules:events.everyNormal')),
          (Icons.event_repeat, '${_numbers['wild']}', _t('codexRules:events.everyWild')),
        ]));
    _block(
        _t('codexRules:events.listTitle'),
        RuleTable([
          for (final e in RuleCodex.events)
            () {
              final (icon, name, text) = switch (e.kind) {
                EventKind.drought => (Icons.wb_sunny_outlined, 'codexRules:events.drought', 'codexRules:events.droughtText'),
                EventKind.richHarvest =>
                  (Icons.grass, 'codexRules:events.richHarvest', 'codexRules:events.richHarvestText'),
                EventKind.plague => (Icons.coronavirus_outlined, 'codexRules:events.plague', 'codexRules:events.plagueText'),
                EventKind.find => (Icons.castle_outlined, 'codexRules:events.find', 'codexRules:events.findText'),
                EventKind.sword => (Icons.auto_fix_high, 'codexRules:events.sword', 'codexRules:events.swordText'),
                EventKind.flood => (Icons.water, 'codexRules:events.flood', 'codexRules:events.floodText'),
                EventKind.meteor => (Icons.flare, 'codexRules:events.meteor', 'codexRules:events.meteorText'),
                EventKind.fog => (Icons.cloud_outlined, 'codexRules:events.fog', 'codexRules:events.fogText'),
                EventKind.rogueAi => (Icons.memory, 'codexRules:events.rogueAi', 'codexRules:events.rogueAiText'),
              };
              return RuleRow(
                leading: _icon(icon),
                title: _t(name),
                text: _t(text),
                // Floods and meteorites come by era as well: their text says when.
                value: e.kind == EventKind.flood || e.kind == EventKind.meteor
                    ? ''
                    : _t('codexRules:events.fromRound', {'round': e.firstRound}),
              );
            }(),
        ]));
  }

  void _fog() {
    _block(
        _t('codexRules:fog.sightTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CodexStatGrid(columns: 2, stats: [
            (Icons.visibility_outlined, '${_numbers['sight']}', _t('codexRules:fog.tiles')),
            (Icons.cloud_outlined, '${_numbers['fogSight']}', _t('codexRules:fog.tilesFog')),
          ]),
          const SizedBox(height: 10),
          RuleBullets([
            _t('codexRules:fog.see1'),
            _t('codexRules:fog.see2'),
            _t('codexRules:fog.see3'),
          ]),
        ]));
    _block(_t('codexRules:fog.stealthTitle'),
        RuleBullets([_t('codexRules:fog.stealth1'), _t('codexRules:fog.stealth2')]));
    _block(
        _t('codexRules:fog.detectTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RuleTable([
            for (final d in RuleCodex.detectors)
              _buildingRow(
                d.building,
                text: _t('codexRules:fog.detect', {
                  'medium': _t(switch (d.medium) {
                    StealthMedium.submerged => 'codexRules:fog.submerged',
                    StealthMedium.lowObservable => 'codexRules:fog.lowObservable',
                    StealthMedium.infiltrator => 'codexRules:fog.infiltrator',
                  }),
                  'range': d.range,
                }),
              ),
          ]),
          const SizedBox(height: 8),
          RuleBullets([_t('codexRules:fog.detectNote')]),
        ]));
  }

  void _seaair() {
    _block(
        _t('codexRules:seaair.seaTitle'),
        RuleBullets([
          _t('codexRules:seaair.sea1'),
          _t('codexRules:seaair.sea2'),
          _t('codexRules:seaair.sea3'),
        ]));
    _block(
        _t('codexRules:seaair.carriersTitle'),
        RuleTable([
          for (final t in RuleCodex.transports)
            _unitRow(t.unit, value: _t('codexRules:seaair.places', const {}, t.places)),
        ]));
    _block(
        _t('codexRules:seaair.airTitle'),
        RuleBullets([
          _t('codexRules:seaair.air1'),
          _t('codexRules:seaair.air2'),
          _t('codexRules:seaair.air3'),
          _t('codexRules:seaair.air4'),
        ]));
  }

  void _missiles() {
    _block(_t('codexRules:missiles.siloTitle'),
        RuleBullets([_t('codexRules:missiles.silo1'), _t('codexRules:missiles.silo2')]));
    _block(
        _t('codexRules:missiles.rangeTitle'),
        RuleTable([
          for (final m in RuleCodex.missiles) _unitRow(m.unit, value: _t('codexRules:tileRange', {'range': m.range})),
        ]));
    _block(
        _t('codexRules:missiles.defenceTitle'),
        RuleBullets([
          _t('codexRules:missiles.defence1'),
          _t('codexRules:missiles.defence2'),
          _t('codexRules:missiles.defence3'),
        ]));
    _block(
        _t('codexRules:missiles.nukeTitle'),
        RuleBullets([
          _t('codexRules:missiles.nuke1'),
          _t('codexRules:missiles.nuke2'),
          _t('codexRules:missiles.nuke3'),
        ]));
  }

  void _victory() {
    _block(
        _t('codexRules:victory.winTitle'),
        RuleCards([
          (Icons.flag_outlined, _t('codexRules:victory.conquest'), [_t('codexRules:victory.conquestText')], const []),
          (Icons.science_outlined, _t('codexRules:victory.research'), [_t('codexRules:victory.researchText')], const []),
        ], minWidth: 130));
    _block(
        _t('codexRules:victory.loseTitle'),
        RuleBullets([
          _t('codexRules:victory.lose1'),
          _t('codexRules:victory.lose2'),
          _t('codexRules:victory.lose4'),
          _t('codexRules:victory.lose3'),
          _t('codexRules:victory.lose5'),
        ]));
  }

  // ---- links ----------------------------------------------------------------

  void _links() {
    final links = RuleCodex.links(article);
    bool open(CodexRef ref) => !_linked.contains(ref);
    final rows = [
      for (final t in links.units)
        if (open(CodexRef.unit(t))) _unitRow(t),
      for (final t in links.buildings)
        if (open(CodexRef.building(t))) _buildingRow(t),
      for (final id in links.techs)
        if (open(CodexRef.tech(id)))
          RuleRow(
            leading: _icon(Icons.science_outlined),
            title: _note(TechTree.standard.byId(id)!.nameIn(_context)),
            onTap: _goTo(CodexRef.tech(id)),
          ),
    ];
    if (rows.isNotEmpty) _block(_context.t('codexRules:seeAlso'), RuleTable(rows));
    _block(
        _context.t('codexRules:related'),
        RuleChips([
          for (final a in links.related)
            (
              ValueKey('rule-link-${a.name}'),
              ruleIcon(a),
              // Its name only: the search shall not find an article by the names it points to.
              _context.t(_titleKey(a)),
              () => codex.open(CodexRef.rule(a.name)),
            ),
        ]));
  }

  static String _titleKey(RuleArticle a) => switch (a) {
        RuleArticle.turns => 'codexRules:turns.title',
        RuleArticle.cities => 'codexRules:cities.title',
        RuleArticle.capital => 'codexRules:capital.title',
        RuleArticle.borders => 'codexRules:borders.title',
        RuleArticle.combat => 'codexRules:combat.title',
        RuleArticle.counterTypes => 'codexRules:counterTypes.title',
        RuleArticle.veterans => 'codexRules:veterans.title',
        RuleArticle.eras => 'codexRules:eras.title',
        RuleArticle.diplomacy => 'codexRules:diplomacy.title',
        RuleArticle.events => 'codexRules:events.title',
        RuleArticle.fog => 'codexRules:fog.title',
        RuleArticle.seaair => 'codexRules:seaair.title',
        RuleArticle.missiles => 'codexRules:missiles.title',
        RuleArticle.victory => 'codexRules:victory.title',
      };
}
