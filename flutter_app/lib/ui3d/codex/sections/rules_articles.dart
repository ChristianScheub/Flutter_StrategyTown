// What each rules article says: its sentences and its drawings. The numbers
// come from the rules (RuleCodex), the words from the translations file.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../../l10n/app_texts.dart';
import '../../../l10n/engine_texts.dart';
import '../../hud/hud_style.dart';
import '../codex_art.dart';
import '../codex_section.dart';
import '../codex_widgets.dart';
import 'rules_widgets.dart';

/// The icon of an article, in the list and in links to it.
IconData ruleIcon(RuleArticle a) => switch (a) {
      RuleArticle.rounds => Icons.hourglass_bottom,
      RuleArticle.cities => Icons.location_city,
      RuleArticle.borders => Icons.grid_on,
      RuleArticle.combat => Icons.shield_outlined,
      RuleArticle.veterans => Icons.military_tech_outlined,
      RuleArticle.eras => Icons.science_outlined,
      RuleArticle.diplomacy => Icons.handshake_outlined,
      RuleArticle.events => Icons.thunderstorm_outlined,
      RuleArticle.sight => Icons.visibility_off_outlined,
      RuleArticle.seaAir => Icons.sailing_outlined,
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
      RuleArticle.rounds => ('codexRules:rounds.title', 'codexRules:rounds.subtitle', 'codexRules:rounds.intro'),
      RuleArticle.cities => ('codexRules:cities.title', 'codexRules:cities.subtitle', 'codexRules:cities.intro'),
      RuleArticle.borders => ('codexRules:borders.title', 'codexRules:borders.subtitle', 'codexRules:borders.intro'),
      RuleArticle.combat => ('codexRules:combat.title', 'codexRules:combat.subtitle', 'codexRules:combat.intro'),
      RuleArticle.veterans =>
        ('codexRules:veterans.title', 'codexRules:veterans.subtitle', 'codexRules:veterans.intro'),
      RuleArticle.eras => ('codexRules:eras.title', 'codexRules:eras.subtitle', 'codexRules:eras.intro'),
      RuleArticle.diplomacy =>
        ('codexRules:diplomacy.title', 'codexRules:diplomacy.subtitle', 'codexRules:diplomacy.intro'),
      RuleArticle.events => ('codexRules:events.title', 'codexRules:events.subtitle', 'codexRules:events.intro'),
      RuleArticle.sight => ('codexRules:sight.title', 'codexRules:sight.subtitle', 'codexRules:sight.intro'),
      RuleArticle.seaAir => ('codexRules:seaAir.title', 'codexRules:seaAir.subtitle', 'codexRules:seaAir.intro'),
      RuleArticle.missiles =>
        ('codexRules:missiles.title', 'codexRules:missiles.subtitle', 'codexRules:missiles.intro'),
      RuleArticle.victory => ('codexRules:victory.title', 'codexRules:victory.subtitle', 'codexRules:victory.intro'),
    };
    this.title = _t(title);
    this.subtitle = _t(subtitle);
    this.intro = _t(intro);
    switch (article) {
      case RuleArticle.rounds:
        _rounds();
      case RuleArticle.cities:
        _cities();
      case RuleArticle.borders:
        _borders();
      case RuleArticle.combat:
        _combat();
      case RuleArticle.veterans:
        _veterans();
      case RuleArticle.eras:
        _eras();
      case RuleArticle.diplomacy:
        _diplomacy();
      case RuleArticle.events:
        _events();
      case RuleArticle.sight:
        _sight();
      case RuleArticle.seaAir:
        _seaAir();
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

  void _rounds() {
    _block(
        _t('codexRules:rounds.flowTitle'),
        RuleFlow([
          (Icons.smart_toy_outlined, _t('codexRules:rounds.flow1'), _t('codexRules:rounds.flow1Text')),
          (Icons.gps_fixed, _t('codexRules:rounds.flow2'), _t('codexRules:rounds.flow2Text')),
          (Icons.savings_outlined, _t('codexRules:rounds.flow3'), _t('codexRules:rounds.flow3Text')),
          (Icons.science_outlined, _t('codexRules:rounds.flow4'), _t('codexRules:rounds.flow4Text')),
          (Icons.healing, _t('codexRules:rounds.flow5'), _t('codexRules:rounds.flow5Text')),
          (Icons.flag_outlined, _t('codexRules:rounds.flow6'), _t('codexRules:rounds.flow6Text')),
        ]));
    _block(
        _t('codexRules:rounds.actionsTitle'),
        RuleBullets([
          _t('codexRules:rounds.actions1'),
          _t('codexRules:rounds.actions2'),
          _t('codexRules:rounds.actions3'),
        ]));
    _block(
        _t('codexRules:rounds.resourcesTitle'),
        RuleBullets([
          _t('codexRules:rounds.resources1'),
          _t('codexRules:rounds.resources2'),
          _t('codexRules:rounds.resources3'),
        ]));
    _block(
        _t('codexRules:rounds.foodTitle'),
        RuleBullets([
          _t('codexRules:rounds.food1'),
          _t('codexRules:rounds.food2'),
          _t('codexRules:rounds.food3'),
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
              factor: _note('×${m.factor}'),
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

  void _sight() {
    _block(
        _t('codexRules:sight.sightTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CodexStatGrid(columns: 2, stats: [
            (Icons.visibility_outlined, '${_numbers['sight']}', _t('codexRules:sight.tiles')),
            (Icons.cloud_outlined, '${_numbers['fogSight']}', _t('codexRules:sight.tilesFog')),
          ]),
          const SizedBox(height: 10),
          RuleBullets([
            _t('codexRules:sight.see1'),
            _t('codexRules:sight.see2'),
            _t('codexRules:sight.see3'),
          ]),
        ]));
    _block(_t('codexRules:sight.stealthTitle'),
        RuleBullets([_t('codexRules:sight.stealth1'), _t('codexRules:sight.stealth2')]));
    _block(
        _t('codexRules:sight.detectTitle'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RuleTable([
            for (final d in RuleCodex.detectors)
              _buildingRow(
                d.building,
                text: _t('codexRules:sight.detect', {
                  'medium': _t(switch (d.medium) {
                    StealthMedium.submerged => 'codexRules:sight.submerged',
                    StealthMedium.lowObservable => 'codexRules:sight.lowObservable',
                    StealthMedium.infiltrator => 'codexRules:sight.infiltrator',
                  }),
                  'range': d.range,
                }),
              ),
          ]),
          const SizedBox(height: 8),
          RuleBullets([_t('codexRules:sight.detectNote')]),
        ]));
  }

  void _seaAir() {
    _block(
        _t('codexRules:seaAir.seaTitle'),
        RuleBullets([
          _t('codexRules:seaAir.sea1'),
          _t('codexRules:seaAir.sea2'),
          _t('codexRules:seaAir.sea3'),
        ]));
    _block(
        _t('codexRules:seaAir.carriersTitle'),
        RuleTable([
          for (final t in RuleCodex.transports)
            _unitRow(t.unit, value: _t('codexRules:seaAir.places', const {}, t.places)),
        ]));
    _block(
        _t('codexRules:seaAir.airTitle'),
        RuleBullets([
          _t('codexRules:seaAir.air1'),
          _t('codexRules:seaAir.air2'),
          _t('codexRules:seaAir.air3'),
          _t('codexRules:seaAir.air4'),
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
          _t('codexRules:victory.lose3'),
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
        RuleArticle.rounds => 'codexRules:rounds.title',
        RuleArticle.cities => 'codexRules:cities.title',
        RuleArticle.borders => 'codexRules:borders.title',
        RuleArticle.combat => 'codexRules:combat.title',
        RuleArticle.veterans => 'codexRules:veterans.title',
        RuleArticle.eras => 'codexRules:eras.title',
        RuleArticle.diplomacy => 'codexRules:diplomacy.title',
        RuleArticle.events => 'codexRules:events.title',
        RuleArticle.sight => 'codexRules:sight.title',
        RuleArticle.seaAir => 'codexRules:seaAir.title',
        RuleArticle.missiles => 'codexRules:missiles.title',
        RuleArticle.victory => 'codexRules:victory.title',
      };
}
