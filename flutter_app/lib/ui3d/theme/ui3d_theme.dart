import 'dart:math' as math;
import 'dart:ui';

/// Colours and light of the 3D map. Everything that decides how the map
/// looks (but not its geometry) lives here.
class Ui3dTheme {
  Ui3dTheme._();

  /// Background behind the map (outside of every tile).
  static const Color background = Color(0xFF0E1A22);

  // Terrain ----------------------------------------------------------------

  static const Color grass = Color(0xFF7FB04A);
  static const Color grassDry = Color(0xFFA7B65A);
  static const Color forestFloor = Color(0xFF4E7F35);
  static const Color rock = Color(0xFF8C8276);
  static const Color rockDark = Color(0xFF6B635A);
  static const Color snow = Color(0xFFEDEFF2);
  static const Color sand = Color(0xFFD9C48C);
  static const Color waterShallow = Color(0xFF4FA6C8);
  static const Color waterDeep = Color(0xFF1F5F8F);

  // Trees ------------------------------------------------------------------

  static const Color trunk = Color(0xFF5B3A1E);
  static const Color pine = Color(0xFF2F6B32);
  static const Color pineLight = Color(0xFF4C8D45);
  static const Color leaf = Color(0xFF3F8A3A);
  static const Color leafLight = Color(0xFF6DB255);

  // Resources --------------------------------------------------------------

  static const Color stone = Color(0xFFB9B3AA);
  static const Color iron = Color(0xFFA0583A);
  static const Color berry = Color(0xFFB0283C);
  static const Color fish = Color(0xFFDDE8EE);

  // Overlays ---------------------------------------------------------------

  static const Color selection = Color(0xFFFFE14D);
  static const Color moveTarget = Color(0xFF6CFF8E);
  static const Color attack = Color(0xFFFF3B30);

  /// Move tiles an enemy tower can shoot at: amber stripes (red stays the
  /// colour of what one can attack).
  static const Color towerFire = Color(0xFFFFB020);
  static const Color foam = Color(0xFFF4FBFF);

  /// How bright unexplored land still is (0 black, 1 unchanged).
  static const double fogBrightness = 0.32;

  // Owners -----------------------------------------------------------------

  /// The colour of the player whose turn it is.
  static const Color ownColor = Color(0xFF2E6BE6);

  /// Colours of the opponents, in the order of their sorted ids.
  static const List<Color> enemyColors = [
    Color(0xFFD7322B),
    Color(0xFFE88A1A),
    Color(0xFF8E3CC8),
    Color(0xFFE3C21C),
    Color(0xFF1AA39A),
    Color(0xFFC2417F),
    Color(0xFF6E7B1E),
    Color(0xFF6D4C41),
  ];

  // Light ------------------------------------------------------------------

  /// Direction towards the sun in world space (x right-down, y left-down on
  /// screen, z up). The sun stands to the left of the screen, a bit high.
  static final Light light = Light(-0.55, 0.45, 0.75);

  /// Brightness without direct sun.
  static const double ambient = 0.55;

  /// Brightness added by full sun.
  static const double diffuse = 0.55;

  /// Brightness of a flat surface (used to normalise the terrain colours).
  static double get flatBrightness => ambient + diffuse * light.z;

  /// Shadows fall to this side (screen units per pixel of height).
  static const Offset shadowDirection = Offset(0.9, 0.18);

  static const Color shadow = Color(0x55000000);
}

/// A normalised direction towards the light.
class Light {
  final double x, y, z;

  factory Light(double x, double y, double z) {
    final l = math.sqrt(x * x + y * y + z * z);
    return Light._(x / l, y / l, z / l);
  }

  const Light._(this.x, this.y, this.z);
}

/// Colour helpers that work on plain ARGB integers (vertex colours).
class ColorMath {
  ColorMath._();

  static int argb(Color c) => c.toARGB32();

  /// [c] with alpha [a] (0..255).
  static int withAlpha(int c, int a) => (c & 0x00FFFFFF) | (a << 24);

  /// [c] with every channel multiplied by [f] (clamped), alpha kept.
  static int shade(int c, double f) {
    final a = (c >> 24) & 0xFF;
    final r = (((c >> 16) & 0xFF) * f).round().clamp(0, 255);
    final g = (((c >> 8) & 0xFF) * f).round().clamp(0, 255);
    final b = ((c & 0xFF) * f).round().clamp(0, 255);
    return (a << 24) | (r << 16) | (g << 8) | b;
  }

  /// Linear mix of two ARGB colours, t = 0 gives [a].
  static int mix(int a, int b, double t) {
    int ch(int shift) {
      final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
      return (x + (y - x) * t).round().clamp(0, 255);
    }

    return (ch(24) << 24) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  /// Dark, slightly blue and grey: how unexplored land looks. [seen] is
  /// 0 (unexplored) to 1 (explored).
  static int fog(int c, double seen) {
    if (seen >= 1) return c;
    final r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, b = c & 0xFF;
    final grey = (r * 0.3 + g * 0.59 + b * 0.11);
    // A calm night blue: only a faint trace of how bright the land is
    // (relief and coasts), none of its colour or small-scale noise.
    const k = Ui3dTheme.fogBrightness;
    final fr = 12 + grey * k * 0.42;
    final fg = 18 + grey * k * 0.46;
    final fb = 30 + grey * k * 0.55;
    final dark = (c & 0xFF000000) |
        (fr.round().clamp(0, 255) << 16) |
        (fg.round().clamp(0, 255) << 8) |
        fb.round().clamp(0, 255);
    return mix(dark, c, seen);
  }
}
