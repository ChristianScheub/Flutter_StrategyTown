import 'dart:typed_data';
import 'dart:math';

/// Central source of randomness for the game.
///
/// Without [seed] everything stays random as before. With [seed] the map,
/// unit/building IDs and start positions are reproducible, which simulation,
/// AI development and later tests rely on.
class GameRng {
  GameRng._();

  static int? _worldSeed;
  static int _idCalls = 0;
  static int? _idSeed;
  static Random _idRandom = Random();
  static Random _miscRandom = Random();

  /// Makes the game reproducible from now on.
  static void seed(int seed) {
    _worldSeed = seed;
    _idSeed = null;
    _idCalls = 0;
    _idRandom = Random(seed ^ 0x1D5);
    _miscRandom = Random(seed ^ 0x5EED);
  }

  /// Back to true randomness.
  static void unseed() {
    _worldSeed = null;
    _idSeed = null;
    _idRandom = Random();
    _miscRandom = Random();
  }

  /// Makes only the ids reproducible from here on and counts them anew: what a
  /// recording of an unseeded game needs. Maps and starts of later games stay
  /// random.
  static void seedIds(int seed) {
    _idSeed = seed;
    _idCalls = 0;
    _idRandom = Random(seed ^ 0x1D5);
  }

  /// The seed set with [seedIds] (null: none).
  static int? get idSeed => _idSeed;

  /// [seedIds] and then skips the first [calls] ids (for a replay).
  static void restoreIdStream(int seed, int calls) {
    seedIds(seed);
    advanceIdsTo(calls);
  }

  /// Seed for a new map (fixed once [seed] has been set).
  static int nextWorldSeed() => _worldSeed ?? Random().nextInt(0x7fffffff);

  /// General randomness for game setup (e.g. start angle).
  static Random get misc => _miscRandom;

  /// How many ids have been drawn since [seed] (a recording stores it, so a
  /// replay can continue the same stream of ids).
  static int get idCalls => _idCalls;

  /// The seed set with [seed] (null: true randomness).
  static int? get worldSeed => _worldSeed;

  /// Seeds the ids as [seed] does and then skips the first [calls] ids, so the
  /// next id is the one a recorded game drew next.
  static void restoreIds(int seed, int calls) {
    GameRng.seed(seed);
    for (var i = 0; i < calls; i++) {
      nextId();
    }
  }

  /// Draws ids until [calls] have been drawn in all (forward only): a replay
  /// uses it to stand where the recorded game stood before each command.
  static void advanceIdsTo(int calls) {
    while (_idCalls < calls) {
      nextId();
    }
  }

  /// Draws what [nextId] draws without making the text: the stream of ids is
  /// in the same state afterwards (for a caller that made a unit only to learn
  /// what it already knows of a unit of that type, and so must not change the
  /// ids of the units made later).
  static void skipId() {
    _idCalls++;
    final rng = _idRandom;
    for (var i = 0; i < 16; i++) {
      rng.nextInt(256);
    }
  }

  /// Creates a UUID-v4-shaped ID from the game's random source.
  static String nextId() {
    _idCalls++;
    final rng = _idRandom;
    final out = _idChars;
    var at = 0;
    // Two lowercase hex digits per byte, a dash after bytes 4, 6, 8 and 10;
    // bytes 6 and 8 carry the version and variant bits.
    // The bytes in four groups of 4, 2, 2, 2 and one of 6, a dash between.
    for (var i = 0; i < 4; i++) {
      at = _hex(out, at, rng.nextInt(256));
    }
    out[at++] = 0x2d;
    at = _hex(out, at, rng.nextInt(256));
    at = _hex(out, at, rng.nextInt(256));
    out[at++] = 0x2d;
    at = _hex(out, at, (rng.nextInt(256) & 0x0f) | 0x40);
    at = _hex(out, at, rng.nextInt(256));
    out[at++] = 0x2d;
    at = _hex(out, at, (rng.nextInt(256) & 0x3f) | 0x80);
    at = _hex(out, at, rng.nextInt(256));
    out[at++] = 0x2d;
    for (var i = 0; i < 6; i++) {
      at = _hex(out, at, rng.nextInt(256));
    }
    return String.fromCharCodes(out);
  }

  /// Writes [b] as two lowercase hex digits at [at]; the place after them.
  static int _hex(Uint8List out, int at, int b) {
    out[at] = _hexDigits[b >> 4];
    out[at + 1] = _hexDigits[b & 0x0f];
    return at + 2;
  }

  static const List<int> _hexDigits = [
    0x30, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, //
    0x38, 0x39, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66,
  ];

  static final Uint8List _idChars = Uint8List(36);
}
