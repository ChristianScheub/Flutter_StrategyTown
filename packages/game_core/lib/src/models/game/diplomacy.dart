import 'package:equatable/equatable.dart';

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
  alliance('Alliance');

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

  const Proposal(this.from, this.to, this.kind, this.turn);

  Map<String, dynamic> toJson() => {'from': from, 'to': to, 'kind': kind.name, 'turn': turn};

  factory Proposal.fromJson(Map<String, dynamic> json) => Proposal(
        json['from'] as String,
        json['to'] as String,
        ProposalKind.values.firstWhere((k) => k.name == json['kind']),
        json['turn'] as int? ?? 0,
      );

  @override
  List<Object?> get props => [from, to, kind, turn];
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

  const Diplomacy({
    this.defaultStatus = DiplomaticStatus.peace,
    this.relations = const {},
    this.proposals = const [],
    this.consent = const {},
    this.traitors = const {},
  });

  static String key(String a, String b) =>
      (_keys[a] ??= {})[b] ??= a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

  /// Keys already made: asked for at every war check, and building the string
  /// each time was a noticeable part of the AI's work.
  static final Map<String, Map<String, String>> _keys = {};

  Relation relation(String a, String b) =>
      relations[key(a, b)] ?? Relation(defaultStatus);

  DiplomaticStatus status(String a, String b) => relation(a, b).status;

  /// Everybody [id] has an alliance with.
  Set<String> alliesOf(String id) => {
        for (final e in relations.entries)
          if (e.value.status == DiplomaticStatus.alliance && e.key.split('|').contains(id))
            e.key.split('|').firstWhere((p) => p != id),
      };

  /// [id] and its allies.
  Set<String> groupOf(String id) => {id, ...alliesOf(id)};

  Diplomacy copyWith({
    DiplomaticStatus? defaultStatus,
    Map<String, Relation>? relations,
    List<Proposal>? proposals,
    Set<String>? consent,
    Set<String>? traitors,
  }) =>
      Diplomacy(
        defaultStatus: defaultStatus ?? this.defaultStatus,
        relations: relations ?? this.relations,
        proposals: proposals ?? this.proposals,
        consent: consent ?? this.consent,
        traitors: traitors ?? this.traitors,
      );

  Diplomacy withRelation(String a, String b, Relation r) =>
      copyWith(relations: {...relations, key(a, b): r});

  Map<String, dynamic> toJson() => {
        'defaultStatus': defaultStatus.name,
        'relations': {for (final e in relations.entries) e.key: e.value.toJson()},
        'proposals': [for (final p in proposals) p.toJson()],
        'consent': consent.toList(),
        'traitors': traitors.toList(),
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
    );
  }

  @override
  List<Object?> get props => [defaultStatus, relations, proposals, consent, traitors];
}
