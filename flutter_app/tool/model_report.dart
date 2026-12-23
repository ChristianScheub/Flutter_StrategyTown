// Lists every building and unit kind with the model the table gives it, and
// which kinds have no model. Plain Dart: no Flutter, no GPU.
//
// Run from flutter_app/:  dart run tool/model_report.dart
// Optional argument: path to the manifest (default assets/models/manifest.json).
import 'dart:io';

import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:flutter_city_frontend/ui_scene/models/model_table.dart';
import 'package:game_core/game_core.dart';

void main(List<String> args) {
  final path = args.isNotEmpty ? args.first : 'assets/models/manifest.json';
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('manifest not found: $path (run from flutter_app/)');
    exitCode = 1;
    return;
  }

  final ModelManifest manifest;
  try {
    manifest = ModelManifest.parse(file.readAsStringSync());
  } on ModelManifestException catch (e) {
    stderr.writeln(e);
    exitCode = 1;
    return;
  }
  final table = ModelTable.fromManifest(manifest);

  // The report asks for the wildcard era, the one every kind uses today.
  final rows = <List<String>>[];
  final missing = <String>[];
  var drafts = 0;
  var finals = 0;

  void addKind(String category, String kind) {
    final entry = table.lookup(kind);
    if (entry == null) {
      missing.add('$category $kind');
      rows.add([category, kind, '-', 'MISSING', '-']);
      return;
    }
    if (entry.isDraft) {
      drafts++;
    } else {
      finals++;
    }
    rows.add([category, kind, entry.id, entry.status, entry.file]);
  }

  for (final type in BuildingType.values) {
    addKind('building', type.name);
  }
  for (final type in UnitType.values) {
    addKind('unit', type.name);
  }

  final header = ['category', 'kind', 'model id', 'status', 'file'];
  final widths = List<int>.generate(
      header.length, (i) => [header[i], ...rows.map((r) => r[i])].map((s) => s.length).reduce((a, b) => a > b ? a : b));

  void printRow(List<String> cells) {
    stdout.writeln([for (var i = 0; i < cells.length; i++) cells[i].padRight(widths[i])].join('  ').trimRight());
  }

  printRow(header);
  for (final row in rows) {
    printRow(row);
  }

  final usedIds = rows.map((r) => r[2]).toSet();
  final unused = [for (final e in manifest.entries) if (e.era == null && !usedIds.contains(e.id)) e.id];
  final eraModels = <String, List<int>>{};
  for (final e in manifest.entries) {
    if (e.era != null) eraModels.putIfAbsent('${e.kind} tier ${e.tier}', () => []).add(e.era!);
  }

  stdout
    ..writeln()
    ..writeln('kinds with a model: ${drafts + finals} (draft $drafts, final $finals)')
    ..writeln('missing: ${missing.length}${missing.isEmpty ? '' : ' -> ${missing.join(', ')}'}')
    ..writeln('manifest entries not used by any building or unit: '
        '${unused.isEmpty ? 'none' : unused.join(', ')}');
  for (final MapEntry(key: kind, value: eras) in eraModels.entries) {
    stdout.writeln('models of single eras: $kind -> ${(eras..sort()).join(', ')}');
  }
}
