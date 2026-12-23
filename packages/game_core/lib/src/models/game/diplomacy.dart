import 'package:equatable/equatable.dart';

import 'deal.dart';

/// How two players stand to each other. Everybody starts at peace.
enum DiplomaticStatus {
  /// Nobody attacks; the default.
  peace('Peace'),

  /// Units, towers and mines fight each other.
  war('War'),

  /// A non-aggression pact: peace that cannot be ended for [Diplomacy.pactRounds] rounds.
  pact('Non-aggression pact'),

  /// An alliance: cannot be left for [Diplomacy.allianceRounds] rounds, then
  /// either side may leave (and is remembered as a traitor).
  alliance('Alliance');

  final String label;
  const DiplomaticStatus(this.label);
}

/// What a proposal asks for.
enum ProposalKind {
  peace('Peace'),
  pact('Non-aggression pact'),
  alliance('Alliance'),

  /// An agreement of its own (payments, trade, shared sight,
  /// a border guarantee), see [DealTerms]. Peace may carry a payment too.
  deal('Deal');

  final String label;
  const ProposalKind(this.label);
}

/// The state between two players.
class Relation extends Equatable {
  final DiplomaticStatus status;

  /// The round it began.
  final int since;

  /// No war may be declared before this round (after a peace treaty).
  final int lockUntil;

  const Relation(this.status, {this.since = 0, this.lockUntil = 0});

  Map<String, dynamic> toJson() => {'status': status.name, 'since': since, 'lockUntil': lockUntil};

  factory Relation.fromJson(Map<String, dynamic> json) => Relation(
        DiplomaticStatus.values.firstWhere((s) => s.name == json['status'], orElse: () => DiplomaticStatus.peace),
        since: json['since'] as int? ?? 0,
        lockUntil: json['lockUntil'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [status, since, lockUntil];
}

/// An offer from one player to another. An alliance needs the yes of every
/// member of both groups, so it makes one proposal per player asked.
class Proposal extends Equatable {
  final String from;
  final String to;
  final ProposalKind kind;

  /// The round it was made.
  final int turn;

  /// What it offers besides, or null.
  final DealTerms? terms;

  const Proposal(this.from, this.to, this.kind, this.turn, [this.terms]);

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        'kind': kind.name,
        'turn': turn,
        if (terms != null) 'terms': terms!.toJson(),
      };

  factory Proposal.fromJson(Map<String, dynamic> json) => Proposal(
        json['from'] as String,
        json['to'] as String,
        ProposalKind.values.firstWhere((k) => k.name == json['kind']),
        json['turn'] as int? ?? 0,
        json['terms'] is Map<String, dynamic> ? DealTerms.fromJson(json['terms'] as Map<String, dynamic>) : null,
      );

  @override
  List<Object?> get props => [from, to, kind, turn, terms];
}

/// What happened between two players that others remember.
///
/// Each kind has a weight and a time over which it fades out linearly: an
/// incident counts its full [weight] in the round it happens and nothing from
/// [rounds] rounds on. A kind that also shapes the actor's reputation among
/// everybody else has a [repWeight] and [repRounds] of its own (slower).
enum IncidentKind {
  /// [actor] took a city of [victim].
  cityTaken('City conquered', -25, 60),

  /// [actor] declared war on [victim].
  warDeclared('War declared', -12, 40),

  /// [actor] declared war on [victim] soon after a peace treaty with them.
  treatyBroken('Treaty broken', -20, 60, repWeight: -10, repRounds: 120),

  /// [actor] left an alliance with [victim] (a betrayal).
  allianceLeft('Alliance left', -30, 100, repWeight: -20, repRounds: 160),

  /// [actor] turned down an offer of peace from [victim].
  peaceRefused('Peace refused', -4, 12),

  /// [actor] broke an agreement about the border with [victim]: its troops stood at the border of a border guarantee, or stayed
  /// in the land of the other after a right of passage ended.
  borderViolation('Border agreement broken', -8, 20),

  /// Troops of one of [actor] and [victim] stand at the border of the other while the two are at peace or in a pact (counts both
  /// ways): a sign that either side may attack.
  borderTension('Troops at the border', -4, 10, symmetric: true),

  /// [actor] and [victim] fought the same enemy (counts both ways).
  sharedWar('Common war', 10, 40, symmetric: true),

  /// [actor] and [victim] kept peace for a long time (counts both ways).
  peaceKept('Peace kept', 6, 30, symmetric: true),

  /// [actor] ended a running deal with [victim] before its time.
  dealEnded('Deal ended early', -3, 20),

  /// [actor] hacked the research of [victim], who had `cryptography` and so saw who did it (only then is there an incident).
  cyberAttack('Cyber attack', -10, 30),

  /// A stealth unit of [actor] crossed or stayed on land of [victim] (closed to it at peace) and the victim's side found it. Directed (one per pair
  /// of players and [covertWindow] rounds, so a squadron costs one incident), no reputation weight: a detected intruder is a matter of the two.
  covertIntrusion('Covert intrusion', -8, 20),
  chemicalAttack('Chemical attack', -10, 60, repWeight: -10, repRounds: 100),
  espionage('Espionage', -6, 20),

  /// The actor-to-self entry records the worldwide cost once for each launch.
  /// The other entries record each affected player's direct grievance.
  nuclearStrike('Nuclear strike', -40, 300, repWeight: -30, repRounds: 300);

  final String label;

  /// Opinion of the victim towards the actor at the moment it happens
  /// (negative: dislike).
  final double weight;

  /// Rounds until it has faded out of the opinion.
  final int rounds;

  /// Reputation of the actor among all others at the moment it happens.
  final double repWeight;

  /// Rounds until it has faded out of the reputation.
  final int repRounds;

  /// Whether it counts the same for both players of the pair.
  final bool symmetric;

  const IncidentKind(this.label, this.weight, this.rounds,
      {this.repWeight = 0, this.repRounds = 0, this.symmetric = false});

  /// A war with a reason (the other side did harm first) counts for half.
  static const double justifiedFactor = 0.5;

  /// The window of the covert intrusion (6.2.3 rule 3): at most one incident of the directed pair (actor, victim) in this many rounds.
  static const int covertWindow = 3;
}

/// One thing that happened: [kind], who did it, to whom, in which round.
class Incident extends Equatable {
  final IncidentKind kind;
  final String actor;
  final String victim;
  final int turn;

  /// A war declared for a reason (see `DiplomacyRules.hasCause`): its weight is halved.
  final bool justified;

  const Incident(this.kind, this.actor, this.victim, this.turn, {this.justified = false});

  double get _scale => justified ? IncidentKind.justifiedFactor : 1.0;

  /// How much of the opinion weight is left in round [now] (0 once faded).
  double influence(int now) {
    final age = now - turn;
    if (age < 0 || age >= kind.rounds) return 0;
    return kind.weight * _scale * (1 - age / kind.rounds);
  }

  /// How much of the reputation weight is left in round [now] (0 once faded).
  double reputation(int now) {
    if (kind == IncidentKind.nuclearStrike && actor != victim) return 0;
    final age = now - turn;
    if (kind.repRounds == 0 || age < 0 || age >= kind.repRounds) return 0;
    return kind.repWeight * _scale * (1 - age / kind.repRounds);
  }

  /// Whether nothing of it is left in round [now].
  bool fadedAt(int now) => now - turn >= (kind.rounds > kind.repRounds ? kind.rounds : kind.repRounds);

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'actor': actor,
        'victim': victim,
        'turn': turn,
        if (justified) 'justified': true,
      };

  /// Null for a kind this version does not know (a save of a later version).
  static Incident? fromJson(Map<String, dynamic> json) {
    final kind = IncidentKind.values.where((k) => k.name == json['kind']).firstOrNull;
    if (kind == null) return null;
    return Incident(kind, json['actor'] as String, json['victim'] as String, json['turn'] as int? ?? 0,
        justified: json['justified'] == true);
  }

  @override
  List<Object?> get props => [kind, actor, victim, turn, justified];
}

/// The pledge of [member] to stand with others against [target], a player who pulls ahead of everybody (see
/// `CoalitionRules`). Public: everybody sees it.
class CoalitionPledge extends Equatable {
  final String member;
  final String target;

  /// The round it was given.
  final int since;

  const CoalitionPledge(this.member, this.target, this.since);

  Map<String, dynamic> toJson() => {'member': member, 'target': target, 'since': since};

  factory CoalitionPledge.fromJson(Map<String, dynamic> json) =>
      CoalitionPledge(json['member'] as String, json['target'] as String, json['since'] as int? ?? 0);

  @override
  List<Object?> get props => [member, target, since];
}

/// Who stands how to whom, the open proposals, and who broke an alliance.
class Diplomacy extends Equatable {
  /// Rounds a non-aggression pact lasts (then it becomes peace).
  static const int pactRounds = 10;

  /// Rounds an alliance cannot be left.
  static const int allianceRounds = 15;

  /// Rounds after a peace treaty in which war cannot be declared again.
  static const int peaceLockRounds = 2;

  /// Players in one alliance, at most.
  static const int maxAlliance = 3;

  /// How long a proposal stays open (the round it was made and the next).
  static const int proposalRounds = 1;

  /// What a pair without an entry stands at: peace in a normal game, war in a
  /// scenario where everybody fights everybody (tests, tools).
  final DiplomaticStatus defaultStatus;

  /// "a|b" (sorted) -> relation. A pair without an entry stands at [defaultStatus].
  final Map<String, Relation> relations;
  final List<Proposal> proposals;

  /// Alliance proposals already said yes to ("from|to").
  final Set<String> consent;

  /// Players who left an alliance: everybody remembers.
  final Set<String> traitors;

  /// What happened between players, oldest first.
  final List<Incident> incidents;

  /// Running deals (trade, shared sight, border guarantee).
  final List<Deal> deals;

  /// Technologies that changed hands lately, oldest first (see [TechTransfer]).
  final List<TechTransfer> techTransfers;

  /// Who has pledged to stand against a leader, oldest first; at most one pledge per player.
  final List<CoalitionPledge> pledges;

  const Diplomacy({
    this.defaultStatus = DiplomaticStatus.peace,
    this.relations = const {},
    this.proposals = const [],
    this.consent = const {},
    this.traitors = const {},
    this.incidents = const [],
    this.deals = const [],
    this.techTransfers = const [],
    this.pledges = const [],
  });

  /// The pledge [member] has given, or null.
  CoalitionPledge? pledgeOf(String member) {
    for (final p in pledges) {
      if (p.member == member) return p;
    }
    return null;
  }

  static String key(String a, String b) =>
      (_keys[a] ??= {})[b] ??= a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

  /// Keys already made: asked for at every war check, and building the string
  /// each time was a noticeable part of the AI's work.
  static final Map<String, Map<String, String>> _keys = {};

  /// The relations asked for, by both ids (a diplomacy never changes): asked at every war check, so no key is put
  /// together or looked up again. Kept per diplomacy; the one asked last is found by identity.
  Relation relation(String a, String b) {
    if (!identical(this, _askedLast)) {
      _askedPairs = _pairsKept[this] ??= {};
      _askedLast = this;
      _askedFirst = null;
    }
    // Most questions come in a row for one player: its row is at hand.
    if (!identical(a, _askedFirst)) {
      _askedRow = _askedPairs[a] ??= {};
      _askedFirst = a;
    }
    return _askedRow[b] ??= relations[key(a, b)] ?? Relation(defaultStatus);
  }

  static final Expando<Map<String, Map<String, Relation>>> _pairsKept = Expando();
  static Diplomacy? _askedLast;
  static Map<String, Map<String, Relation>> _askedPairs = {};
  static String? _askedFirst;
  static Map<String, Relation> _askedRow = {};

  DiplomaticStatus status(String a, String b) => relation(a, b).status;

  /// Everybody [id] has an alliance with. The set is worked out once for each
  /// diplomacy and player (a diplomacy never changes) and shared: do not change it.
  Set<String> alliesOf(String id) {
    final kept = (_alliesKept[this] ??= {});
    return kept[id] ??= {
      for (final e in relations.entries)
        if (e.value.status == DiplomaticStatus.alliance && e.key.split('|').contains(id))
          e.key.split('|').firstWhere((p) => p != id),
    };
  }

  static final Expando<Map<String, Set<String>>> _alliesKept = Expando();

  /// The players [id] shares its sight with through a running deal in round [turn].
  Set<String> sightPartnersOf(String id, int turn) => {
        for (final d in deals)
          if (d.terms.sight && d.involves(id) && turn < d.until) d.otherOf(id),
      };

  /// [id] and its allies.
  Set<String> groupOf(String id) => {id, ...alliesOf(id)};

  /// Whether [a] and [b] have a right of passage through a running deal in round [turn] (each may cross the land of the other).
  bool hasPassage(String a, String b, int turn) {
    for (final d in deals) {
      if (d.terms.passage && turn < d.until && d.involves(a) && d.involves(b)) return true;
    }
    return false;
  }

  Diplomacy copyWith({
    DiplomaticStatus? defaultStatus,
    Map<String, Relation>? relations,
    List<Proposal>? proposals,
    Set<String>? consent,
    Set<String>? traitors,
    List<Incident>? incidents,
    List<Deal>? deals,
    List<TechTransfer>? techTransfers,
    List<CoalitionPledge>? pledges,
  }) =>
      Diplomacy(
        defaultStatus: defaultStatus ?? this.defaultStatus,
        relations: relations ?? this.relations,
        proposals: proposals ?? this.proposals,
        consent: consent ?? this.consent,
        traitors: traitors ?? this.traitors,
        incidents: incidents ?? this.incidents,
        deals: deals ?? this.deals,
        techTransfers: techTransfers ?? this.techTransfers,
        pledges: pledges ?? this.pledges,
      );

  Diplomacy withRelation(String a, String b, Relation r) =>
      copyWith(relations: {...relations, key(a, b): r});

  Map<String, dynamic> toJson() => {
        'defaultStatus': defaultStatus.name,
        'relations': {for (final e in relations.entries) e.key: e.value.toJson()},
        'proposals': [for (final p in proposals) p.toJson()],
        'consent': consent.toList(),
        'traitors': traitors.toList(),
        if (incidents.isNotEmpty) 'incidents': [for (final i in incidents) i.toJson()],
        if (deals.isNotEmpty) 'deals': [for (final d in deals) d.toJson()],
        if (techTransfers.isNotEmpty) 'techTransfers': [for (final t in techTransfers) t.toJson()],
        if (pledges.isNotEmpty) 'pledges': [for (final p in pledges) p.toJson()],
      };

  factory Diplomacy.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const Diplomacy();
    return Diplomacy(
      defaultStatus: DiplomaticStatus.values.firstWhere((s) => s.name == json['defaultStatus'], orElse: () => DiplomaticStatus.peace),
      relations: {
        for (final e in (json['relations'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: Relation.fromJson(e.value as Map<String, dynamic>),
      },
      proposals: [
        for (final p in (json['proposals'] as List? ?? const [])) Proposal.fromJson(p as Map<String, dynamic>),
      ],
      consent: {...(json['consent'] as List? ?? const []).cast<String>()},
      traitors: {...(json['traitors'] as List? ?? const []).cast<String>()},
      incidents: [
        for (final i in (json['incidents'] as List? ?? const []))
          if (Incident.fromJson(i as Map<String, dynamic>) case final incident?) incident,
      ],
      deals: [
        for (final d in (json['deals'] as List? ?? const [])) Deal.fromJson(d as Map<String, dynamic>),
      ],
      techTransfers: [
        for (final t in (json['techTransfers'] as List? ?? const [])) TechTransfer.fromJson(t as Map<String, dynamic>),
      ],
      pledges: [
        for (final p in (json['pledges'] as List? ?? const [])) CoalitionPledge.fromJson(p as Map<String, dynamic>),
      ],
    );
  }

  @override
  List<Object?> get props =>
      [defaultStatus, relations, proposals, consent, traitors, incidents, deals, techTransfers, pledges];
}
