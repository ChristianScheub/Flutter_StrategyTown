/// How the world is generated.
enum WorldStyle {
  /// Seas with coasts, bays and islands, and long rivers that flow into them
  /// (see `WorldGen`). Mountains and forests are the same as in [classic].
  realistic('Realistic'),

  /// The first generator: many small ponds and lakes, no rivers worth the
  /// name, no seas.
  classic('Classic');

  final String label;
  const WorldStyle(this.label);
}
