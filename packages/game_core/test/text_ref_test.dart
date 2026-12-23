import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';
import 'package:test/test.dart';

/// Every English sentence of the diplomacy, deal, technology trade and event families comes with a [TextRef], so that
/// the app can show it in another language. The scenarios below walk through the branches that write such a sentence.

/// One English sentence as the engine wrote it, with the ref that stands beside it.
typedef Written = ({String family, String english, TextRef? ref});

Position pos(int x, int y) => Position(x: x, y: y);

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// 'h' asks, the computer player 'a' answers, 'c' is a third one. Cities lie far apart unless [at] says otherwise;
/// everybody has a library, plenty of resources, five soldiers and the technologies of the first two eras.
GameState world({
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
  final rich = ResourcesCollection.initial()
      .add(ResourceType.wood, 500000)
      .add(ResourceType.stone, 500000)
      .add(ResourceType.iron, 500000)
      .add(ResourceType.food, 500000);
  Position home(int i) => at[ids[i]] ?? pos(i * 100, 100);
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
          Building.create(BuildingType.cityCenter, pos(home(i).x, home(i).y + n * 3), ownerID: ids[i]),
        if (!noLibrary.contains(ids[i]))
          Building.create(BuildingType.library, pos(home(i).x + 1, home(i).y), ownerID: ids[i]),
      ],
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < (soldiers[ids[i]] ?? 5); n++)
          UnitFactory.createUnit(UnitType.soldierTroop, pos(i * 100 + n, 60), ownerID: ids[i]),
    ],
    research: {
      for (final id in ids) id: PlayerResearch(completed: research[id] ?? upToEra(2), active: active[id] ?? const {}),
    },
    diplomacy: Diplomacy(relations: relations, traitors: traitors, incidents: incidents, techTransfers: transfers),
  );
}

Map<String, Relation> between(List<(String, String)> pairs, DiplomaticStatus status, {int since = 70}) =>
    {for (final (a, b) in pairs) Diplomacy.key(a, b): Relation(status, since: since)};

Map<String, Relation> war(List<(String, String)> pairs, {int since = 70}) =>
    between(pairs, DiplomaticStatus.war, since: since);

/// Collects the sentences of everything given to it.
class Sentences {
  final List<Written> all = [];

  void add(String family, String? english, TextRef? ref) =>
      all.add((family: family, english: english ?? '', ref: ref));

  void factors(String family, List<DiplomacyFactor> factors) {
    for (final f in factors) {
      add(family, f.label, f.labelRef);
      add(family, f.hint, f.hintRef);
    }
  }

  void answer(DiplomacyAnswer a) {
    add('answer', a.why, a.whyRef);
    for (final v in a.vetoes) {
      add('answer', v.label, v.labelRef);
      add('answer', v.hint, v.hintRef);
    }
    factors('answer', a.factors);
  }

  void trade(GameState s, String from, String to, DealTerms terms) {
    final p = TechTradeRules.problem(s, from, to, terms);
    if (p != null) add('trade', p.reason, p.reasonRef);
  }

  void forecasts(List<EventForecast> forecasts) {
    for (final f in forecasts) {
      add('forecast', f.why, f.whyRef);
    }
  }

  void advice(GameState s, EventForecast f) {
    for (final a in EventRules.advice(s, 'h', f)) {
      add('advice', a.text, a.textRef);
      add('advice', a.reason, a.reasonRef);
    }
  }
}

void _opinions(Sentences out) {
  void opinion(GameState s) => out.factors('opinion', DiplomacyOpinion.of(s, 'a', 'h').factors);

  // Every kind of incident: once with rounds left, once in its last round, and twice.
  for (final kind in IncidentKind.values) {
    final once = Incident(kind, 'h', 'a', 99);
    opinion(world(incidents: [once]));
    opinion(world(incidents: [Incident(kind, 'h', 'a', 100 - kind.rounds + 1)]));
    opinion(world(incidents: [once, once]));
  }
  opinion(world(incidents: const [Incident(IncidentKind.treatyBroken, 'h', 'c', 99)])); // reputation
  opinion(world(soldiers: {'h': 10})); // respect
  opinion(world(soldiers: {'h': 2})); // weak army
  opinion(world(soldiers: {'a': 0})); // no army of their own
  opinion(world(relations: war([('a', 'c'), ('h', 'c')]))); // common enemy
  opinion(world(relations: war([('a', 'h'), ('a', 'c')], since: 20))); // stretched thin, war weariness
  opinion(world(at: {'a': pos(0, 100), 'h': pos(5, 100)})); // close and crowded
}

void _deals(Sentences out) {
  const trade = DealTerms(
      tradeGive: ResourceType.wood,
      tradeGiveAmount: 10,
      tradeGet: ResourceType.iron,
      tradeGetAmount: 8,
      sight: true,
      guarantee: true,
      passage: true,
      rounds: 15);
  const terms = [
    trade,
    DealTerms(give: {ResourceType.wood: 100}),
    DealTerms(get: {ResourceType.food: 100}),
    DealTerms(techGive: 'gunpowder'),
    DealTerms(techGet: 'gunpowder'),
    DealTerms(techGet: 'no_such_technology'),
  ];
  for (final t in terms) {
    out.factors('deal', DealWeights.factors(t));
    // By need: more of what it gets than of what it gives, and the other way round.
    out.factors('deal', DealWeights.factors(t, stock: {ResourceType.wood: 10, ResourceType.iron: 9000}));
    out.factors('deal', DealWeights.factors(t, stock: {ResourceType.wood: 9000, ResourceType.iron: 10}));
  }
}

void _technologies(Sentences out) {
  const gunpowder = 'gunpowder';
  const take = DealTerms(techGet: gunpowder);
  final both = {'a': {...upToEra(2), gunpowder}};
  final closed = TechTree.standard.technologies.firstWhere((t) => t.implemented && !t.tradable).id;
  out.trade(world(), 'h', 'a', const DealTerms(techGive: 'milling', techGet: gunpowder));
  out.trade(world(), 'h', 'a', const DealTerms(techGet: 'no_such_technology'));
  out.trade(world(), 'h', 'a', DealTerms(techGet: closed));
  out.trade(world(), 'h', 'a', take); // the giver does not know it
  out.trade(world(research: {...both, 'h': upToEra(3)..add(gunpowder)}), 'h', 'a', take);
  out.trade(
      world(research: both, active: {
        'h': {'u': const ActiveResearch(gunpowder, 3)}
      }),
      'h',
      'a',
      take);
  out.trade(world(research: both, noLibrary: {'h'}), 'h', 'a', take);
  out.trade(world(research: {...both, 'h': const {}}), 'h', 'a', take); // era too high
  out.trade(world(research: both, transfers: const [TechTransfer(99, 'a', 'h', 'milling')]), 'h', 'a', take);
  out.trade(world(research: both, transfers: const [TechTransfer(99, 'c', 'a', gunpowder)]), 'h', 'a', take);

  // Espionage passes the trade's reason on, and asks for the technologies before it.
  final s = world(research: both, noLibrary: {'h'});
  out.add('espionage', EspionageRules.problem(s, 'h', 'a', gunpowder), EspionageRules.problemRef(s, 'h', 'a', gunpowder));
  for (final t in TechTree.standard.technologies) {
    if (t.requires.isEmpty) continue;
    final s = world(research: {'a': {...upToEra(2), t.id}, 'h': upToEra(2)..removeAll([t.id, t.requires.first])});
    out.add('espionage', EspionageRules.problem(s, 'h', 'a', t.id), EspionageRules.problemRef(s, 'h', 'a', t.id));
  }
}

void _answers(Sentences out) {
  const basic = AiProfile.balanced;
  final full = AiProfile.balanced.copyWith(diplomacy: DiplomacyLevel.full);
  final smart = AiProfile.balanced.copyWith(diplomacy: DiplomacyLevel.smart, arsenal: ArsenalSkill.basic);

  void ask(GameState s, ProposalKind kind, {AiProfile? profile, DealTerms? terms, StrategyKnobs? knobs}) {
    final memory = AiMemory();
    if (knobs != null) memory.knobs = knobs;
    out.answer(DiplomacyModule.prognosis(s, 'a', 'h', kind,
        profile: profile ?? smart, memory: memory, terms: terms));
  }

  const sight = DealTerms(sight: true, rounds: 10);
  const gift = DealTerms(give: {ResourceType.wood: 2000});
  const demand = DealTerms(get: {ResourceType.wood: 500});
  final knowsGunpowder = {'a': {...upToEra(2), 'gunpowder'}};

  // Terms.
  ask(world(), ProposalKind.deal, profile: basic, terms: gift);
  ask(world(), ProposalKind.deal, profile: full, terms: sight);
  ask(world(), ProposalKind.deal, profile: full, terms: const DealTerms(techGet: 'gunpowder'));
  ask(world(), ProposalKind.deal, terms: const DealTerms(techGet: 'no_such_technology'));
  ask(world(), ProposalKind.deal, terms: const DealTerms(get: {ResourceType.wood: 900000000}));

  // Peace.
  final atWar = war([('a', 'h')]);
  ask(world(relations: war([('a', 'h')], since: 97)), ProposalKind.peace);
  ask(world(relations: war([('a', 'h'), ('a', 'c')])), ProposalKind.peace);
  ask(world(relations: atWar, cities: {'a': 5}), ProposalKind.peace);
  ask(world(ids: ['h', 'a'], relations: atWar), ProposalKind.peace);
  ask(world(ids: ['h', 'a'], relations: atWar, soldiers: {'h': 20}), ProposalKind.peace);
  ask(world(relations: atWar, soldiers: {'h': 10}), ProposalKind.peace);
  ask(world(relations: atWar, soldiers: {'h': 1, 'a': 10}), ProposalKind.peace);
  ask(world(relations: atWar, soldiers: {'a': 0}), ProposalKind.peace);

  // Pact.
  ask(world(), ProposalKind.pact, profile: basic);
  ask(world(traitors: {'h'}), ProposalKind.pact);
  ask(world(), ProposalKind.pact, knobs: const StrategyKnobs(pacts: -1));
  ask(world(relations: {
    ...between([('a', 'c')], DiplomaticStatus.alliance),
    ...war([('h', 'c')]),
  }), ProposalKind.pact);
  ask(world(ids: ['h', 'a']), ProposalKind.pact);
  ask(world(turn: 30, soldiers: {'h': 1, 'a': 10}), ProposalKind.pact,
      profile: smart.copyWith(aggressiveness: 0.9));
  ask(world(), ProposalKind.pact);

  // Alliance.
  ask(world(), ProposalKind.alliance, profile: basic);
  ask(world(researchVictory: true, research: {'h': {...upToEra(2), 'agi_1'}}), ProposalKind.alliance);
  ask(world(traitors: {'h'}), ProposalKind.alliance);
  ask(world(), ProposalKind.alliance, knobs: const StrategyKnobs(alliances: -1));
  ask(world(ids: ['h', 'a']), ProposalKind.alliance);
  ask(world(relations: war([('a', 'c'), ('h', 'c')])), ProposalKind.alliance);
  ask(world(turn: 30, soldiers: {'h': 20}), ProposalKind.alliance);
  ask(world(turn: 30), ProposalKind.alliance);
  ask(world(turn: 30, soldiers: {'a': 0}), ProposalKind.alliance);

  // Deal.
  ask(world(traitors: {'h'}), ProposalKind.deal);
  ask(world(ids: ['h', 'a']), ProposalKind.deal, terms: sight);
  ask(world(), ProposalKind.deal, terms: const DealTerms(guarantee: true, rounds: 10));
  ask(world(soldiers: {'h': 20}, research: knowsGunpowder), ProposalKind.deal,
      terms: const DealTerms(techGet: 'gunpowder'));
  ask(world(research: knowsGunpowder), ProposalKind.deal,
      terms: const DealTerms(techGet: 'gunpowder', give: {ResourceType.wood: 1}));
  ask(world(), ProposalKind.deal, terms: gift);
  ask(world(), ProposalKind.deal, terms: demand);
  ask(world(soldiers: {'h': 30}), ProposalKind.deal, terms: demand); // a demand backed by an army

  // What it thinks of the one who asks: every word for it, and an answer that the opinion turns round.
  List<Incident> many(IncidentKind kind, int n) => [for (var i = 0; i < n; i++) Incident(kind, 'h', 'a', 100)];
  for (final incidents in [
    many(IncidentKind.cityTaken, 3),
    many(IncidentKind.cityTaken, 1),
    <Incident>[],
    many(IncidentKind.sharedWar, 3),
    many(IncidentKind.sharedWar, 8),
  ]) {
    ask(world(turn: 100, incidents: incidents), ProposalKind.pact);
    ask(world(turn: 30, incidents: [for (final i in incidents) Incident(i.kind, 'h', 'a', 30)]), ProposalKind.alliance);
  }
}

/// A forecast of [kind], as far as the advice reads it.
EventForecast _coming(EventKind kind, {int start = 102}) => EventForecast(
    kind: kind,
    start: start,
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

void _events(Sentences out) {
  GameState base({
    int turn = 100,
    int seed = 3,
    int cityLevel = 1,
    bool city = true,
    Set<String> research = const {},
    List<Building> extra = const [],
    List<Unit> units = const [],
    List<ActiveEffect> effects = const [],
  }) {
    final s = world(ids: ['h'], turn: turn, soldiers: {'h': 0}, noLibrary: {'h'}, research: {'h': research});
    return s.copyWith(
      map: TileMap(seed: seed),
      eventFrequency: EventFrequency.wild,
      events: GameEvents(effects: effects),
      buildings: [
        if (city)
          (Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'h') as CityCenter).copyWith(level: cityLevel),
        ...extra,
      ],
      units: units,
    );
  }

  Building own(BuildingType type, int x) => Building.create(type, pos(x, 1), ownerID: 'h');
  Unit soldier(Position p) => UnitFactory.createUnit(UnitType.soldierTroop, p, ownerID: 'h');

  // Drought, rich harvest, plague.
  final drought = _coming(EventKind.drought);
  out.advice(base(city: false), drought);
  out.advice(base(research: {'trade'}), drought);
  out.advice(base(cityLevel: 5, extra: [own(BuildingType.barracks, 3)]), drought);
  out.advice(base(extra: [own(BuildingType.granary, 2), own(BuildingType.market, 4)]), drought);
  out.advice(base(extra: [own(BuildingType.market, 4), own(BuildingType.barracks, 3)]), _coming(EventKind.richHarvest));
  out.advice(base(), _coming(EventKind.plague));
  out.advice(base(city: false, research: {'medicine'}), _coming(EventKind.plague));

  // The sentences that never change.
  for (final kind in [EventKind.fog, EventKind.rogueAi, EventKind.find, EventKind.sword]) {
    out.advice(base(), _coming(kind));
  }

  // Meteorites: nobody in a ring, one unit, two units; and rings far from everything.
  final meteor = _coming(EventKind.meteor);
  out.advice(base(effects: [_strike('h', 50, 50)]), meteor);
  for (final n in [1, 2]) {
    out.advice(base(effects: [_strike('h', 50, 50)], units: [for (var i = 0; i < n; i++) soldier(pos(50, 50 + i))]),
        meteor);
  }
  out.forecasts(EventRules.upcoming(base(effects: [_strike('other', 900, 900)]), 'h'));

  // Flood: the dam, and the units on the land that will flood.
  final flood = _coming(EventKind.flood);
  for (var seed = 1; seed <= 40; seed++) {
    final s = base(seed: seed);
    final plan = TerrainEvents.planFor(s, 'h', flood.start);
    if (plan.tiles.length < 2) continue;
    out.advice(s, flood);
    out.advice(base(seed: seed, research: {'hydraulics'}), flood);
    out.advice(base(seed: seed, extra: [own(BuildingType.dam, 500)]), flood);
    for (final n in [1, 2]) {
      out.advice(base(seed: seed, units: [for (var i = 0; i < n; i++) soldier(plan.tiles[i].$1)]), flood);
    }
    break;
  }

  // Why a flood cannot touch the player: too early, or no water near.
  var early = false, dry = false;
  for (var seed = 1; seed <= 60 && !(early && dry); seed++) {
    for (var round = 2; round < 300; round++) {
      final s = base(seed: seed, turn: round - 1);
      if (EventRules.plan(s, round)?.kind != EventKind.flood) continue;
      final forecasts = EventRules.upcoming(s, 'h');
      out.forecasts(forecasts);
      final f = forecasts.where((f) => f.kind == EventKind.flood && f.why.isNotEmpty);
      early = early || f.any((f) => f.start < EventRules.fullFromRound);
      dry = dry || f.any((f) => f.start >= EventRules.fullFromRound);
    }
  }
}

/// Every sentence the scenarios produce.
List<Written> written() {
  final out = Sentences();
  _opinions(out);
  _deals(out);
  _technologies(out);
  _answers(out);
  _events(out);
  return out.all;
}

void main() {
  setUp(() => GameRng.seed(1));

  test('every sentence has its ref, and no ref stands without a sentence', () {
    final all = written();
    for (final w in all) {
      expect(w.ref != null, w.english.isNotEmpty, reason: '${w.family}: "${w.english}"');
    }
    final families = {for (final w in all) if (w.english.isNotEmpty) w.family};
    expect(families, {'opinion', 'deal', 'trade', 'espionage', 'answer', 'forecast', 'advice'});
  });
}
