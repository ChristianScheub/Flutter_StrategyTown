import 'dart:convert';

import 'package:game_core/game_core.dart' show EraRules;

/// Thrown for a manifest that cannot be read or does not follow the format.
class ModelManifestException implements Exception {
  ModelManifestException(this.message);

  final String message;

  @override
  String toString() => 'ModelManifestException: $message';
}

/// One model: a glb file plus how it is placed in the world.
///
/// Units are world units (one tile is one unit); the model is placed with its
/// origin on the ground at the tile centre.
class ModelEntry {
  ModelEntry({
    required this.id,
    required this.file,
    required this.kind,
    required this.era,
    required this.tier,
    required this.scale,
    required this.groundOffset,
    required this.yawDegrees,
    required this.ownerMaterial,
    required this.attachments,
    required this.status,
  });

  /// Unique id, used by the loader and by the report.
  final String id;

  /// File name inside `assets/models/`, for example `tower.glb`.
  final String file;

  /// Game kind this model is for: a `BuildingType` or `UnitType` name, or a free
  /// string for other objects.
  final String kind;

  /// An era of `EraRules.eras` (1 to the last), or `null` for the wildcard "every era".
  final int? era;

  /// Level tier (1 is the base level).
  final int tier;

  /// Uniform scale applied to the model.
  final double scale;

  /// Shift along the up axis, in world units, after scaling.
  final double groundOffset;

  /// Rotation around the up axis, in degrees.
  final double yawDegrees;

  /// Name of the material tinted with the owner colour, or `null`.
  final String? ownerMaterial;

  /// Named points in model units, `[x, y, z]`, for example `flag`, `smoke`, `door`.
  final Map<String, List<double>> attachments;

  /// `draft` (made from scripts) or `final` (art).
  final String status;

  /// True when this entry applies to every era.
  bool get isWildcardEra => era == null;

  /// True for a draft model.
  bool get isDraft => status == 'draft';

  @override
  String toString() => 'ModelEntry($id, $kind, era ${era ?? '*'}, tier $tier, $status)';
}

/// The parsed `assets/models/manifest.json`.
class ModelManifest {
  ModelManifest._(this.entries, {Map<String, Map<String, Map<String, String>>> textures = const {}, this.sharedTextures})
      : _byId = {for (final e in entries) e.id: e},
        _textures = textures;

  /// Format version this code reads.
  static const int supportedVersion = 1;

  static const Set<String> _statuses = {'draft', 'final'};

  /// Entries in file order.
  final List<ModelEntry> entries;

  final Map<String, ModelEntry> _byId;

  final Map<String, Map<String, Map<String, String>>> _textures;

  /// The glb file that holds the textures of all models once (`share_textures.py`), or null when the models carry their own.
  final String? sharedTextures;

  /// For a model [file] the ids of the images behind its materials: material name, slot (`base` or `normal`), id. Null when
  /// the file carries its own textures.
  Map<String, Map<String, String>>? texturesOf(String file) => _textures[file];

  /// Entry with [id], or null.
  ModelEntry? byId(String id) => _byId[id];

  /// Parses manifest [json] text. Throws [ModelManifestException] on bad input.
  static ModelManifest parse(String json) {
    final Object? root;
    try {
      root = jsonDecode(json);
    } on FormatException catch (e) {
      throw ModelManifestException('not valid JSON: ${e.message}');
    }
    if (root is! Map<String, dynamic>) {
      throw ModelManifestException('top level must be an object');
    }
    final version = root['version'];
    if (version != supportedVersion) {
      throw ModelManifestException(
          'unsupported manifest version $version (expected $supportedVersion)');
    }
    final models = root['models'];
    if (models is! List) {
      throw ModelManifestException('"models" must be a list');
    }

    final entries = <ModelEntry>[];
    final ids = <String>{};
    final keys = <String>{};
    for (var i = 0; i < models.length; i++) {
      final raw = models[i];
      if (raw is! Map<String, dynamic>) {
        throw ModelManifestException('models[$i] must be an object');
      }
      final entry = _entryFrom(raw, i);
      if (!ids.add(entry.id)) {
        throw ModelManifestException('duplicate id "${entry.id}"');
      }
      final key = '${entry.kind}|${entry.era ?? '*'}|${entry.tier}';
      if (!keys.add(key)) {
        throw ModelManifestException(
            'duplicate kind/era/tier "${entry.kind}" era ${entry.era ?? '*'} tier ${entry.tier}');
      }
      entries.add(entry);
    }
    final shared = root['sharedTextures'];
    final textures = <String, Map<String, Map<String, String>>>{};
    final rawTextures = root['textures'];
    if (shared is String && rawTextures is Map) {
      for (final file in rawTextures.entries) {
        final materials = file.value;
        if (materials is! Map) continue;
        textures[file.key as String] = {
          for (final m in materials.entries)
            if (m.value is Map) m.key as String: {for (final s in (m.value as Map).entries) s.key as String: s.value as String},
        };
      }
    }
    return ModelManifest._(List.unmodifiable(entries), textures: textures, sharedTextures: shared is String ? shared : null);
  }

  static ModelEntry _entryFrom(Map<String, dynamic> raw, int index) {
    String where(String key) => 'models[$index].$key';

    String requiredString(String key) {
      final value = raw[key];
      if (value is! String || value.trim().isEmpty) {
        throw ModelManifestException('${where(key)} must be a non-empty string');
      }
      return value;
    }

    final id = requiredString('id');
    final file = requiredString('file');
    if (!file.endsWith('.glb')) {
      throw ModelManifestException('${where('file')} must end with .glb ("$file")');
    }
    if (file.contains('/') || file.contains('\\') || file.contains('..')) {
      throw ModelManifestException('${where('file')} must be a plain file name ("$file")');
    }
    final kind = requiredString('kind');

    final eraRaw = raw['era'];
    final int? era;
    if (eraRaw == '*') {
      era = null;
    } else if (eraRaw is int && eraRaw >= 1 && eraRaw <= EraRules.eras.length) {
      era = eraRaw;
    } else {
      throw ModelManifestException('${where('era')} must be 1..${EraRules.eras.length} or "*" (got $eraRaw)');
    }

    final tierRaw = raw['tier'];
    if (tierRaw is! int || tierRaw < 1) {
      throw ModelManifestException('${where('tier')} must be an integer >= 1 (got $tierRaw)');
    }

    final scale = _number(raw, 'scale', where('scale'));
    if (scale <= 0) {
      throw ModelManifestException('${where('scale')} must be > 0 (got $scale)');
    }
    final groundOffset = _number(raw, 'groundOffset', where('groundOffset'));
    final yawDegrees = _number(raw, 'yawDegrees', where('yawDegrees'));

    final owner = raw['ownerMaterial'];
    if (owner != null && (owner is! String || owner.trim().isEmpty)) {
      throw ModelManifestException('${where('ownerMaterial')} must be a string or null');
    }

    final attachments = <String, List<double>>{};
    final rawAttachments = raw['attachments'];
    if (rawAttachments is! Map<String, dynamic>) {
      throw ModelManifestException('${where('attachments')} must be an object');
    }
    rawAttachments.forEach((name, point) {
      if (point is! List || point.length != 3 || point.any((v) => v is! num)) {
        throw ModelManifestException(
            '${where('attachments')}.$name must be a list of three numbers [x, y, z]');
      }
      attachments[name] = [for (final v in point) (v as num).toDouble()];
    });

    final status = requiredString('status');
    if (!_statuses.contains(status)) {
      throw ModelManifestException('${where('status')} must be "draft" or "final" (got "$status")');
    }

    return ModelEntry(
      id: id,
      file: file,
      kind: kind,
      era: era,
      tier: tierRaw,
      scale: scale,
      groundOffset: groundOffset,
      yawDegrees: yawDegrees,
      ownerMaterial: owner as String?,
      attachments: Map.unmodifiable(attachments),
      status: status,
    );
  }

  static double _number(Map<String, dynamic> raw, String key, String where) {
    final value = raw[key];
    if (value is! num) {
      throw ModelManifestException('$where must be a number (got $value)');
    }
    return value.toDouble();
  }
}
