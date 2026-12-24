import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/l10n/engine_sentences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';

/// The engine writes English and names each sentence with a [TextRef]; the app shows the text of that name from the
/// translations file. In English the two must be the same, letter for letter, for what real game states produce.
void main() {
  var compared = 0;

  void same(String? english, TextRef? ref) {
    if (english == null || english.isEmpty) {
      expect(ref, isNull);
      return;
    }
    expect(ref, isNotNull, reason: english);
    // A key that is in no language gives the fallback, so the fallback here is not the English.
    expect(sentence(ref, '<no text for ${ref!.key}>'), english, reason: ref.key);
    compared++;
  }

  void factors(List<DiplomacyFactor> list) {
    for (final f in list) {
      same(f.label, f.labelRef);
      same(f.hint, f.hintRef);
    }
  }

  void answer(DiplomacyAnswer a) {
    same(a.why, a.whyRef);
    for (final v in a.vetoes) {
      same(v.label, v.labelRef);
      same(v.hint, v.hintRef);
    }
    factors(a.factors);
    expect(chanceWord(a), a.chance);
  }

  setUp(() {
    GameRng.seed(1);
    compared = 0;
  });

  test('every key the engine names has an English text', () {
    final english = (jsonDecode(File(AppTexts.asset).readAsStringSync()) as Map<String, dynamic>)['en'] as Map;
    final key = RegExp(
        r"'(opinionFactor|diplomacyFactor|diplomacyWhy|dealFactor|tradeReason|eventForecast|eventAdvice):(\w+)'");
    final asked = <(String, String)>{};
    for (final f in Directory('../packages/game_core/lib/src').listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('.dart')) asked.addAll(key.allMatches(f.readAsStringSync()).map((m) => (m[1]!, m[2]!)));
    }
    expect(asked.length, greaterThan(50));
    expect([for (final (s, k) in asked) if ((english[s] as Map?)?[k] == null) '$s:$k'], isEmpty);
  });

  test('the factors of an opinion, and its word', () {
    final states = [
      // Every kind of incident: once with rounds left, once in its last round, and twice.
      for (final kind in IncidentKind.values) ...[
        _world(incidents: [Incident(kind, 'h', 'a', 99)]),
        _world(incidents: [Incident(kind, 'h', 'a', 100 - kind.rounds + 1)]),
        _world(incidents: [Incident(kind, 'h', 'a', 99), Incident(kind, 'h', 'a', 99)]),
      ],
      _world(incidents: const [Incident(IncidentKind.treatyBroken, 'h', 'c', 99)]), // reputation
      _world(soldiers: {'h': 10}), // respect for the army
      _world(soldiers: {'h': 2}), // weak army
      _world(soldiers: {'a': 0}), // no army of their own
      _world(relations: _war([('a', 'c'), ('h', 'c')])), // common enemy
      _world(relations: _war([('a', 'h'), ('a', 'c')], since: 20)), // stretched thin, war weariness
      _world(at: {'a': _pos(0, 100), 'h': _pos(5, 100)}), // close and crowded
    ];
    for (final s in states) {
      final o = DiplomacyOpinion.of(s, 'a', 'h');
      factors(o.factors);
      expect(opinionWord(o), o.word);
    }
    expect(compared, greaterThan(100));
  });

  test('the factors of a deal', () {
    const trade = DealTerms(
        tradeGive: ResourceType.wood,
        tradeGiveAmount: 10,
        tradeGet: ResourceType.iron,
        tradeGetAmount: 8,
        sight: true,
        guarantee: true,
        passage: true,
        rounds: 15);
    for (final terms in const [
      trade,
      DealTerms(give: {ResourceType.wood: 100}),
      DealTerms(get: {ResourceType.food: 100}),
      DealTerms(techGive: 'gunpowder'),
      DealTerms(techGet: 'gunpowder'),
    ]) {
      factors(DealWeights.factors(terms));
      factors(DealWeights.factors(terms, stock: {ResourceType.wood: 10, ResourceType.iron: 9000}));
      factors(DealWeights.factors(terms, stock: {ResourceType.wood: 9000, ResourceType.iron: 10}));
    }
    expect(compared, greaterThan(30));
  });

  test('the answers to an offer: why, hard reasons, factors and chance', () {
    final full = AiProfile.balanced.copyWith(diplomacy: DiplomacyLevel.full);
    final smart = AiProfile.balanced.copyWith(diplomacy: DiplomacyLevel.smart, arsenal: ArsenalSkill.basic);
    void ask(GameState s, ProposalKind kind, {AiProfile? profile, DealTerms? terms, StrategyKnobs? knobs}) {
      final memory = AiMemory();
      if (knobs != null) memory.knobs = knobs;
      answer(DiplomacyModule.prognosis(s, 'a', 'h', kind, profile: profile ?? smart, memory: memory, terms: terms));
    }

    const sight = DealTerms(sight: true, rounds: 10);
    final atWar = _war([('a', 'h')]);

    ask(_world(), ProposalKind.deal, profile: AiProfile.balanced, terms: const DealTerms(give: {ResourceType.wood: 2000}));
    ask(_world(), ProposalKind.deal, profile: full, terms: sight);
    ask(_world(), ProposalKind.deal, profile: full, terms: const DealTerms(techGet: 'gunpowder'));
    ask(_world(), ProposalKind.deal, terms: const DealTerms(get: {ResourceType.wood: 900000000}));
    ask(_world(), ProposalKind.deal, terms: const DealTerms(get: {ResourceType.wood: 500}));
    ask(_world(soldiers: {'h': 30}), ProposalKind.deal, terms: const DealTerms(get: {ResourceType.wood: 500}));
    ask(_world(), ProposalKind.deal, terms: const DealTerms(guarantee: true, rounds: 10));
    ask(_world(research: {'a': {..._upToEra(2), 'gunpowder'}}), ProposalKind.deal,
        terms: const DealTerms(techGet: 'gunpowder', give: {ResourceType.wood: 1}));

    ask(_world(relations: _war([('a', 'h')], since: 97)), ProposalKind.peace); // too young
    ask(_world(relations: _war([('a', 'h'), ('a', 'c')])), ProposalKind.peace); // two fronts
    ask(_world(relations: atWar, cities: {'a': 5}), ProposalKind.peace);
    ask(_world(ids: ['h', 'a'], relations: atWar), ProposalKind.peace);
    ask(_world(ids: ['h', 'a'], relations: atWar, soldiers: {'h': 20}), ProposalKind.peace);
    ask(_world(relations: atWar, soldiers: {'h': 10}), ProposalKind.peace);
    ask(_world(relations: atWar, soldiers: {'a': 0}), ProposalKind.peace);
    ask(_world(relations: atWar, soldiers: {'h': 1, 'a': 10}), ProposalKind.peace); // they are winning

    ask(_world(), ProposalKind.pact, profile: AiProfile.balanced);
    ask(_world(traitors: {'h'}), ProposalKind.pact);
    ask(_world(ids: ['h', 'a']), ProposalKind.pact);
    ask(_world(), ProposalKind.pact, knobs: const StrategyKnobs(pacts: -1));
    ask(_world(), ProposalKind.alliance, knobs: const StrategyKnobs(alliances: -1));
    ask(_world(relations: {
      Diplomacy.key('a', 'c'): const Relation(DiplomaticStatus.alliance, since: 70),
      ..._war([('h', 'c')]),
    }), ProposalKind.pact); // you fight their ally
    ask(_world(turn: 30, soldiers: {'h': 1, 'a': 10}), ProposalKind.pact, profile: smart.copyWith(aggressiveness: 0.9));

    ask(_world(), ProposalKind.alliance, profile: AiProfile.balanced);
    ask(_world(relations: _war([('a', 'c'), ('h', 'c')])), ProposalKind.alliance);
    ask(_world(turn: 30, soldiers: {'h': 20}), ProposalKind.alliance);
    ask(_world(turn: 30), ProposalKind.alliance);
    ask(_world(turn: 30, soldiers: {'a': 0}), ProposalKind.alliance);
    ask(_world(researchVictory: true, research: {'h': {..._upToEra(2), 'agi_1'}}), ProposalKind.alliance);
    ask(_world(soldiers: {'h': 20}, research: {'a': {..._upToEra(2), 'gunpowder'}}), ProposalKind.deal,
        terms: const DealTerms(techGet: 'gunpowder')); // no arms for a stronger rival

    // Every word for what it thinks of the one who asks.
    for (final (kind, n) in [
      (IncidentKind.cityTaken, 3),
      (IncidentKind.cityTaken, 1),
      (IncidentKind.sharedWar, 3),
      (IncidentKind.sharedWar, 8),
    ]) {
      ask(_world(incidents: [for (var i = 0; i < n; i++) Incident(kind, 'h', 'a', 100)]), ProposalKind.pact);
      ask(_world(turn: 30, incidents: [for (var i = 0; i < n; i++) Incident(kind, 'h', 'a', 30)]), ProposalKind.alliance);
    }
    expect(compared, greaterThan(80));
  });

  test('the answers where computer players stand against a runaway leader', () {
    final hard = AiDifficulty.hardRules.profile;
    final said = <String>{};
    void ask(GameState s, ProposalKind kind, [DealTerms? terms]) {
      final a = DiplomacyModule.prognosis(s, 'a', 'h', kind, profile: hard, memory: AiMemory(), terms: terms);
      said.add(a.why);
      answer(a);
    }

    // 'h' trails the leader 'c' as 'a' does.
    ask(_world(cities: {'c': 8}), ProposalKind.alliance);
    ask(_world(cities: {'c': 8}, relations: _war([('a', 'h')])), ProposalKind.peace);
    // 'h' is the leader.
    final leading = _world(cities: {'h': 8});
    ask(leading, ProposalKind.pact);
    ask(leading, ProposalKind.alliance);
    ask(leading, ProposalKind.deal, const DealTerms(sight: true, rounds: 10));
    ask(_world(cities: {'h': 8}, relations: _war([('a', 'h')])), ProposalKind.peace);
    expect(said, {'you stand against the same leader', 'you are too far ahead: they side against you'});
  });

  test('why a technology cannot change hands', () {
    const gunpowder = 'gunpowder';
    const take = DealTerms(techGet: gunpowder);
    final both = {'a': {..._upToEra(2), gunpowder}};
    final closed = TechTree.standard.technologies.firstWhere((t) => t.implemented && !t.tradable).id;
    void trade(GameState s, [DealTerms terms = take]) {
      final p = TechTradeRules.problem(s, 'h', 'a', terms);
      expect(p, isNotNull);
      same(p!.reason, p.reasonRef);
    }

    trade(_world(), const DealTerms(techGive: 'milling', techGet: gunpowder));
    trade(_world(), const DealTerms(techGet: 'no_such_technology'));
    trade(_world(), DealTerms(techGet: closed));
    trade(_world()); // the giver does not know it
    trade(_world(research: {...both, 'h': _upToEra(3)..add(gunpowder)}));
    trade(_world(research: both, active: {
      'h': {'u': const ActiveResearch(gunpowder, 3)}
    }));
    trade(_world(research: both, noLibrary: {'h'}));
    trade(_world(research: {...both, 'h': const {}})); // era too high
    trade(_world(research: both, transfers: const [TechTransfer(99, 'a', 'h', 'milling')]));
    trade(_world(research: both, transfers: const [TechTransfer(99, 'c', 'a', gunpowder)]));
    for (final t in TechTree.standard.technologies) {
      if (t.requires.isEmpty) continue;
      final s = _world(research: {'a': {..._upToEra(2), t.id}, 'h': _upToEra(2)..removeAll([t.id, t.requires.first])});
      same(EspionageRules.problem(s, 'h', 'a', t.id), EspionageRules.problemRef(s, 'h', 'a', t.id));
    }
    expect(compared, greaterThan(20));
  });

  test('the advice and the forecasts of events', () {
    void advice(GameState s, EventForecast f) {
      for (final a in EventRules.advice(s, 'h', f)) {
        same(a.text, a.textRef);
        same(a.reason, a.reasonRef);
      }
    }

    void forecasts(GameState s) {
      for (final f in EventRules.upcoming(s, 'h')) {
        same(f.why, f.whyRef);
      }
    }

    final drought = _coming(EventKind.drought);
    advice(_alone(city: false), drought);
    advice(_alone(research: {'trade'}), drought);
    advice(_alone(cityLevel: 5, extra: [_own(BuildingType.barracks, 3)]), drought);
    advice(_alone(extra: [_own(BuildingType.granary, 2), _own(BuildingType.market, 4)]), drought);
    advice(_alone(extra: [_own(BuildingType.market, 4), _own(BuildingType.barracks, 3)]), _coming(EventKind.richHarvest));
    advice(_alone(), _coming(EventKind.plague));
    advice(_alone(city: false, research: {'medicine'}), _coming(EventKind.plague));
    for (final kind in [EventKind.fog, EventKind.rogueAi, EventKind.find, EventKind.sword]) {
      advice(_alone(), _coming(kind));
    }

    // Meteorites: nobody in a ring, one unit, two units; and rings far from everything.
    final meteor = _coming(EventKind.meteor);
    for (var n = 0; n <= 2; n++) {
      advice(_alone(effects: [_strike('h', 50, 50)], units: [for (var i = 0; i < n; i++) _soldier(_pos(50, 50 + i))]),
          meteor);
    }
    forecasts(_alone(effects: [_strike('other', 900, 900)]));

    // Flood: the dam, and the units on the land that will flood.
    final flood = _coming(EventKind.flood);
    for (var seed = 1; seed <= 40; seed++) {
      final plan = TerrainEvents.planFor(_alone(seed: seed), 'h', flood.start);
      if (plan.tiles.length < 2) continue;
      advice(_alone(seed: seed), flood);
      advice(_alone(seed: seed, research: {'hydraulics'}), flood);
      advice(_alone(seed: seed, extra: [_own(BuildingType.dam, 500)]), flood);
      for (var n = 1; n <= 2; n++) {
        advice(_alone(seed: seed, units: [for (var i = 0; i < n; i++) _soldier(plan.tiles[i].$1)]), flood);
      }
      break;
    }

    // Why a flood cannot touch the player: too early, or no water near.
    var early = false, dry = false;
    for (var seed = 1; seed <= 60 && !(early && dry); seed++) {
      for (var round = 2; round < 300; round++) {
        final s = _alone(seed: seed, turn: round - 1);
        if (EventRules.plan(s, round)?.kind != EventKind.flood) continue;
        forecasts(s);
        final why = EventRules.upcoming(s, 'h').where((f) => f.kind == EventKind.flood && f.why.isNotEmpty);
        early = early || why.any((f) => f.start < EventRules.fullFromRound);
        dry = dry || why.any((f) => f.start >= EventRules.fullFromRound);
      }
    }
    expect((early, dry), (true, true));
    expect(compared, greaterThan(40));
  });

  test("the rivals' one-liners", () {
    for (final doctrine in Doctrine.values) {
      for (final occasion in SayOccasion.values) {
        for (var turn = 0; turn < 2; turn++) {
          same(DiplomacyTexts.say(doctrine, occasion, turn, 'a'), DiplomacyTexts.sayRef(doctrine, occasion, turn, 'a'));
        }
      }
    }
  });

  test('the names of statuses, offers, incidents, events and errors', () {
    // Asked without a fallback that could hide a missing key: tr() gives the key itself then.
    for (final s in DiplomaticStatus.values) {
      expect(tr('diplomaticStatus:${s.name}'), s.label);
      expect(tr('diplomaticStatusInline:${s.name}'), s.label.toLowerCase());
      expect((s.title, s.inSentence), (s.label, s.label.toLowerCase()));
    }
    for (final k in ProposalKind.values) {
      expect(tr('proposalKind:${k.name}'), k.label);
      expect(tr('proposalKindInline:${k.name}'), k.label.toLowerCase());
      expect((k.title, k.inSentence), (k.label, k.label.toLowerCase()));
    }
    for (final k in IncidentKind.values) {
      expect(tr('incidentKind:${k.name}'), k.label);
    }
    for (final k in EventKind.values) {
      expect(tr('eventKind:${k.name}'), k.label);
    }
    // The errors a diplomacy command can answer.
    for (final e in const [
      ActionError.diplomacyInvalid,
      ActionError.peaceLock,
      ActionError.groupTooBig,
      ActionError.allianceEndsGame,
      ActionError.allianceLocked,
      ActionError.alreadyProposed,
      ActionError.noProposal,
      ActionError.notEnoughResources,
      ActionError.techTradeInvalid,
      ActionError.gameOver,
      ActionError.eliminated,
    ]) {
      expect(tr('engineActionError:${e.name}'), e.name);
    }
  });
}

Position _pos(int x, int y) => Position(x: x, y: y);

Set<String> _upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// 'h' asks, the computer player 'a' answers, 'c' is a third one. Cities lie far apart unless [at] says otherwise;
/// everybody has a library, plenty of resources, five soldiers and the technologies of the first two eras.
GameState _world({
  List<String> ids = const ['h', 'a', 'c'],
  int turn = 100,
  Map<String, int> soldiers = const {},
  Map<String, int> cities = const {},
  Map<String, Position> at = const {},
  Map<String, Set<String>> research = const {},
  Map<String, Map<String, ActiveResearch>> active = const {},
  Set<String> noLibrary = const {},
  Map<String, Relation> relations = const {},
  Set<String> traitors = const {},
  List<Incident> incidents = const [],
  List<TechTransfer> transfers = const [],
  bool researchVictory = false,
}) {
  var rich = ResourcesCollection.initial();
  for (final r in ResourceType.values) {
    rich = rich.add(r, 500000);
  }
  Position home(int i) => at[ids[i]] ?? _pos(i * 100, 100);
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids)
        id: id == 'h' ? Player.human(id: id, name: id, resources: rich) : Player.ai(id: id, name: id, resources: rich),
    }),
    currentPlayerId: 'h',
    turn: turn,
    researchVictory: researchVictory,
    buildings: [
      for (var i = 0; i < ids.length; i++) ...[
        for (var n = 0; n < (cities[ids[i]] ?? 1); n++)
          Building.create(BuildingType.cityCenter, _pos(home(i).x, home(i).y + n * 3), ownerID: ids[i]),
        if (!noLibrary.contains(ids[i]))
          Building.create(BuildingType.library, _pos(home(i).x + 1, home(i).y), ownerID: ids[i]),
      ],
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < (soldiers[ids[i]] ?? 5); n++)
          UnitFactory.createUnit(UnitType.soldierTroop, _pos(i * 100 + n, 60), ownerID: ids[i]),
    ],
    research: {
      for (final id in ids) id: PlayerResearch(completed: research[id] ?? _upToEra(2), active: active[id] ?? const {}),
    },
    diplomacy: Diplomacy(relations: relations, traitors: traitors, incidents: incidents, techTransfers: transfers),
  );
}

Map<String, Relation> _war(List<(String, String)> pairs, {int since = 70}) =>
    {for (final (a, b) in pairs) Diplomacy.key(a, b): Relation(DiplomaticStatus.war, since: since)};

/// 'h' alone with a city at the corner of a map, for the events.
GameState _alone({
  int turn = 100,
  int seed = 3,
  int cityLevel = 1,
  bool city = true,
  Set<String> research = const {},
  List<Building> extra = const [],
  List<Unit> units = const [],
  List<ActiveEffect> effects = const [],
}) =>
    _world(ids: ['h'], turn: turn, soldiers: {'h': 0}, noLibrary: {'h'}, research: {'h': research}).copyWith(
      map: TileMap(seed: seed),
      eventFrequency: EventFrequency.wild,
      events: GameEvents(effects: effects),
      buildings: [
        if (city)
          (Building.create(BuildingType.cityCenter, _pos(0, 0), ownerID: 'h') as CityCenter).copyWith(level: cityLevel),
        ...extra,
      ],
      units: units,
    );

Building _own(BuildingType type, int x) => Building.create(type, _pos(x, 1), ownerID: 'h');

Unit _soldier(Position p) => UnitFactory.createUnit(UnitType.soldierTroop, p, ownerID: 'h');

/// A forecast of [kind], as far as the advice reads it.
EventForecast _coming(EventKind kind) => EventForecast(
    kind: kind,
    start: 102,
    rounds: 3,
    chance: 0.6,
    certain: false,
    happens: true,
    mild: false,
    value: 60,
    affected: true,
    cityIds: const []);

ActiveEffect _strike(String player, int x, int y) => ActiveEffect(
    id: 'strike', kind: EventKind.meteor, player: player, start: 102, end: 102, x: x, y: y, radius: 2, value: 0);
