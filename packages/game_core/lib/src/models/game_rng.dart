import 'dart:math';

/// Central source of randomness for the game.
///
/// Without [seed] everything stays random as before. With [seed] the map,
/// unit/building IDs and start positions are reproducible, which simulation,
/// AI development and later tests rely on.
class GameRng {
  GameRng._();

  static int? _worldSeed;
  static Random _idRandom = Random();
  static Random _miscRandom = Random();

  /// Makes the game reproducible from now on.
  static void seed(int seed) {
    _worldSeed = seed;
    _idRandom = Random(seed ^ 0x1D5);
    _miscRandom = Random(seed ^ 0x5EED);
  }

  /// Back to true randomness.
  static void unseed() {
    _worldSeed = null;
    _idRandom = Random();
    _miscRandom = Random();
  }

  /// Seed for a new map (fixed once [seed] has been set).
  static int nextWorldSeed() => _worldSeed ?? Random().nextInt(0x7fffffff);

  /// General randomness for game setup (e.g. start angle).
  static Random get misc => _miscRandom;

  /// Creates a UUID-v4-shaped ID from the game's random source.
  static String nextId() {
    final b = List<int>.generate(16, (_) => _idRandom.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int from, int to) => b
        .sublist(from, to)
        .map((v) => v.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${h(0, 4)}-${h(4, 6)}-${h(6, 8)}-${h(8, 10)}-${h(10, 16)}';
  }
}
