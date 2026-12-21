import 'package:game_core/game_core.dart';

/// The unit list of `tool/counter_matrix.dart` (the skeleton of stage 0, PR 0.3e): every armed unit type with its stats and the
/// price of the building that trains it. The passes (`counter_matrix_passes.dart`) fight these rows against each other.

/// What makes a unit a stealth unit in the tool (6.2.2 rule 1): the medium it hides in and its signature (a higher value is
/// harder to detect). The medium is its name (`submerged`, `lowObservable`, `infiltrator`), so the tool needs no enum of its own.
class RowStealth {
  final String medium;
  final int signature;
  const RowStealth(this.medium, this.signature);
}

/// One armed unit type of the list.
class UnitRow {
  final UnitType type;
  final CombatRole role;
  final UnitDomain domain;
  final int attack, defense, health, range, actions;

  /// The price per resource at the trainer of level 1, and where it is trained.
  final Map<ResourceType, int> price;
  final String? trainer;

  /// Stealth data (PR 2.0): null for an ordinary unit. [detects] holds the base detection range of the unit per medium (6.2.2
  /// rule 2: no technology bonus, which the tool leaves out of every fight).
  final RowStealth? stealth;
  final Map<String, int> detects;

  const UnitRow(this.type, this.role, this.domain, this.attack, this.defense, this.health, this.range, this.actions, this.price,
      this.trainer,
      {this.stealth, this.detects = const {}});

  /// The same row with other stealth data (the cases of the tests build their stealth stacks this way).
  UnitRow withStealth({RowStealth? stealth, Map<String, int>? detects}) =>
      UnitRow(type, role, domain, attack, defense, health, range, actions, price, trainer,
          stealth: stealth ?? this.stealth, detects: detects ?? this.detects);

  /// The same row as an ordinary unit.
  UnitRow withoutStealth() => UnitRow(type, role, domain, attack, defense, health, range, actions, price, trainer, detects: detects);

  /// The price in one number: the sum of the amounts (what "equal cost" means in the engagements).
  int get cost => price.values.fold(0, (a, b) => a + b);

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'role': role.name,
        'domain': domain.name,
        'attack': attack,
        'defense': defense,
        'health': health,
        'range': range,
        'actions': actions,
        'trainer': trainer,
        if (stealth != null) 'stealth': {'medium': stealth!.medium, 'signature': stealth!.signature},
        if (detects.isNotEmpty) 'detects': detects,
        'price': {for (final r in ResourceType.values) if ((price[r] ?? 0) > 0) r.name: price[r]},
        'cost': cost,
      };
}

/// The trainers, level 1, in the order that a type is looked up: the first that lists it gives its price. The knight is
/// listed from barracks level 3 only (its price there carries the level discount of about 11 %, `trainer` says `barracks3`).
List<(String, UnitTrainer)> _trainers() => [
      ('barracks', Barracks(id: 'barracks', position: const Position(x: 0, y: 0), level: 1, ownerID: 'p')),
      ('barracks3', Barracks(id: 'barracks3', position: const Position(x: 0, y: 1), level: 3, ownerID: 'p')),
      ('harbour', Building.create(BuildingType.harbour, const Position(x: 1, y: 0), ownerID: 'p') as UnitTrainer),
      ('missileSilo', MissileSilo(id: 'silo', position: const Position(x: 4, y: 0), ownerID: 'p')),
      ('airfield', Building.create(BuildingType.airfield, const Position(x: 2, y: 0), ownerID: 'p') as UnitTrainer),
      ('cityCenter', Building.create(BuildingType.cityCenter, const Position(x: 3, y: 0), ownerID: 'p') as UnitTrainer),
    ];

/// Armed, as 6.2.1 rule 7 defines it.
bool isArmed(UnitType type) =>
    type != UnitType.commander &&
    type != UnitType.virtualTower &&
    (UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'p').combatCapability?.attackValue ?? 0) > 0;

/// The armed unit types in the order of [UnitType], with the stats of the unit that is made and the price of its trainer.
/// [only] limits the list to those names.
List<UnitRow> unitRows({Set<String>? only}) {
  final trainers = _trainers();
  final rows = <UnitRow>[];
  for (final type in UnitType.values) {
    if (only != null && !only.contains(type.name)) continue;
    if (!isArmed(type)) continue;
    final unit = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'p');
    final cap = unit.combatCapability!;
    String? at;
    Map<ResourceType, int> price = {ResourceType.food: UnitSpecs.of(type).foodCost};
    for (final (name, t) in trainers) {
      if (t.trainableUnits.contains(type)) {
        at = name;
        price = t.getTrainingCost(type);
        break;
      }
    }
    final spec = UnitSpecs.of(type);
    rows.add(UnitRow(type, spec.role, spec.domain, cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, unit.maxActions, price, at,
        stealth: spec.stealth == null ? null : RowStealth(spec.stealth!.medium.name, spec.stealth!.signature),
        detects: {for (final e in spec.detects.entries) e.key.name: e.value}));
  }
  return rows;
}

