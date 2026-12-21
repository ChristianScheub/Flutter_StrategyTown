import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';

/// The balance tool of the arsenal concept (section 17, 6.3): it fights stacks of equal cost against each other and prints
/// the matrix and the cross-checks that the stages gate on.
///
///   dart run tool/counter_matrix.dart [--pass engagement|reach|all] [--types a,b,c] [--format table|json] [--out file]
///       [--prices]
///
/// **This is the skeleton of stage 0 (PR 0.3e):** the arguments, the unit list with the prices from the trainer tables
/// and the output format. The passes are built by later pull requests and are refused here, with exit code 2:
///
///  * `--pass engagement` and `--pass reach`: PR 1.0 (alternating first strikes of cost-equal stacks, both starting orders
///    averaged; the reach pass at stride 1 and 2; checks (a), (b) and (d) of 6.3);
///  * the stealth strike and check (c): PR 2.0; the building-strike table: PR 7.0; `--prices` (the price share of every
///    upgrade link): PR 16.6.
///
/// Without a pass it prints the **unit list**: every armed unit type (the definition of 6.2.1 rule 7: the unit that
/// `UnitFactory.createUnit` makes has an attack above 0, except the commander and the virtual tower) with its role, domain,
/// stats and price, and the price in one number (`cost`, the sum of the per-resource prices at level 1 of the building that
/// trains it) that "of equal cost" means. The JSON has the same fields.
const passes = {
  'engagement': 'PR 1.0',
  'reach': 'PR 1.0',
  'all': 'PR 1.0',
};

/// One armed unit type of the list.
class UnitRow {
  final UnitType type;
  final CombatRole role;
  final UnitDomain domain;
  final int attack, defense, health, range, actions;

  /// The price per resource at the trainer of level 1, and where it is trained.
  final Map<ResourceType, int> price;
  final String? trainer;

  const UnitRow(this.type, this.role, this.domain, this.attack, this.defense, this.health, this.range, this.actions, this.price,
      this.trainer);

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
    rows.add(UnitRow(type, spec.role, spec.domain, cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, unit.maxActions, price, at));
  }
  return rows;
}

String renderTable(List<UnitRow> rows) {
  final head = ['type', 'role', 'domain', 'attack', 'defence', 'health', 'range', 'actions', 'trainer', for (final r in ResourceType.values) r.name, 'cost'];
  final body = [
    for (final r in rows)
      [
        r.type.name, r.role.name, r.domain.name, '${r.attack}', '${r.defense}', '${r.health}', '${r.range}', '${r.actions}',
        r.trainer ?? '-',
        for (final res in ResourceType.values) '${r.price[res] ?? 0}',
        '${r.cost}',
      ],
  ];
  final widths = [for (var c = 0; c < head.length; c++) [head[c], ...body.map((b) => b[c])].map((s) => s.length).reduce((a, b) => a > b ? a : b)];
  String line(List<String> cells) => '| ${[for (var c = 0; c < cells.length; c++) cells[c].padRight(widths[c])].join(' | ')} |';
  return [line(head), '|${widths.map((w) => '-' * (w + 2)).join('|')}|', ...body.map(line)].join('\n');
}

void main(List<String> args) {
  exit(run(args));
}

int run(List<String> args) {
  TurnOrchestrator.verbose = false;
  String? opt(String name) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  if (args.contains('--help') || args.contains('-h')) {
    print('dart run tool/counter_matrix.dart [--pass engagement|reach|all] [--types a,b,c] [--format table|json] [--out file] [--prices]');
    return 0;
  }
  final pass = opt('pass');
  if (pass != null) {
    final by = passes[pass];
    stderr.writeln(by == null ? 'unknown pass "$pass" (engagement, reach, all)' : 'the $pass pass is not built yet: $by builds it');
    return by == null ? 64 : 2;
  }
  if (args.contains('--prices')) {
    stderr.writeln('--prices is not built yet: PR 16.6 builds it');
    return 2;
  }
  final format = opt('format') ?? 'table';
  if (format != 'table' && format != 'json') {
    stderr.writeln('unknown format "$format" (table, json)');
    return 64;
  }
  final types = opt('types');
  final only = types?.split(',').where((s) => s.isNotEmpty).toSet();
  if (only != null) {
    final unknown = only.where((n) => !UnitType.values.any((t) => t.name == n));
    if (unknown.isNotEmpty) {
      stderr.writeln('unknown unit types: ${unknown.join(', ')}');
      return 64;
    }
  }
  final rows = unitRows(only: only);
  final text = format == 'json'
      ? const JsonEncoder.withIndent(' ').convert({
          'tool': 'counter_matrix',
          'stage': 'skeleton (PR 0.3e): the passes are built by PRs 1.0, 2.0, 7.0 and 16.6',
          'units': [for (final r in rows) r.toJson()],
        })
      : '${renderTable(rows)}\n\n${rows.length} armed unit types; cost = the sum of the prices at the trainer (level 1). '
          'The engagement and the reach pass are built by PR 1.0.';
  final out = opt('out');
  if (out != null) {
    File(out).writeAsStringSync('$text\n');
    stderr.writeln('wrote $out');
  } else {
    print(text);
  }
  return 0;
}
