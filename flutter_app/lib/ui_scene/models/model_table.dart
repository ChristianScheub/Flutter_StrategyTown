import 'model_manifest.dart';

/// Maps `(kind, era, tier)` to a manifest entry.
///
/// Lookup order for a request `(kind, era, tier)`:
/// 1. the entry for the exact era at [tier];
/// 2. the wildcard entry (era `*`, every era) at [tier];
/// 3. the same two steps at each lower tier, nearest first, down to tier 1;
/// 4. null (the caller falls back to its own look).
///
/// A null [era] means the era is unknown: only wildcard entries match.
/// Pure Dart, no GPU.
class ModelTable {
  ModelTable(Iterable<ModelEntry> entries)
      : _entries = List.unmodifiable(entries) {
    for (final entry in _entries) {
      final byEra = _index.putIfAbsent(entry.kind, () => {});
      final key = _TierKey(entry.era, entry.tier);
      if (byEra.containsKey(key)) {
        throw ArgumentError(
            'duplicate table entry: kind "${entry.kind}", era ${entry.era ?? '*'}, tier ${entry.tier}');
      }
      byEra[key] = entry;
    }
  }

  /// Table built from every entry of [manifest].
  factory ModelTable.fromManifest(ModelManifest manifest) => ModelTable(manifest.entries);

  final List<ModelEntry> _entries;

  // kind -> (era, tier) -> entry; era null is the wildcard.
  final Map<String, Map<_TierKey, ModelEntry>> _index = {};

  /// All entries, in manifest order.
  List<ModelEntry> get entries => _entries;

  /// Kinds that have at least one entry.
  Iterable<String> get kinds => _index.keys;

  /// Model entry for [kind] at [era] (an era of the table, or null for unknown) and [tier], or
  /// null when no entry applies. See the class comment for the order.
  ModelEntry? lookup(String kind, {int? era, int tier = 1}) {
    final byKey = _index[kind];
    if (byKey == null) return null;
    for (var t = tier; t >= 1; t--) {
      if (era != null) {
        final exact = byKey[_TierKey(era, t)];
        if (exact != null) return exact;
      }
      final wildcard = byKey[_TierKey(null, t)];
      if (wildcard != null) return wildcard;
    }
    return null;
  }
}

class _TierKey {
  const _TierKey(this.era, this.tier);

  final int? era;
  final int tier;

  @override
  bool operator ==(Object other) => other is _TierKey && other.era == era && other.tier == tier;

  @override
  int get hashCode => Object.hash(era, tier);
}
