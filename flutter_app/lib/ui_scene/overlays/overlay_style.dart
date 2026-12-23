import 'ground_shapes.dart';

/// Colours and sizes of the overlays in one place (0xAARRGGBB), so a look can be
/// changed without touching the shapes. They match the classic map.
abstract final class OverlayStyle {
  // Travel
  static const int routeLine = 0xFFFFD54F;
  static const int exploreLine = 0xFF4DD0E1;
  static const int flagCloth = 0xFFE53935;
  static const int shadow = 0xFF000000;

  // City zones and founding
  static const int zoneGold = 0xFFE3C27E;
  static const int foundingBlock = 0xFFE57373;
  static const int foundingFree = 0xFF81C784;

  // Defence and placement
  static const int ownColor = 0xFF2E6BE6;
  static const int towerFire = 0xFFFFB020;
  static const int good = 0xFF6CFF8E;
  static const int bad = 0xFFFF3B30;
  static const int selection = 0xFFFFE14D;

  // Wall plan
  static const int planGold = 0xFFE3C27E;
  static const int planGhost = 0xFFE6EEFA;
  static const int planBlue = 0xFF9AD3F0;
  static const int planRed = 0xFFFF8A7A;

  // Fog of war: what is out of sight lies under a slate veil, about a third
  // darker and greyer (land, water and woods stay readable), what was never explored under an almost closed
  // deep blue one. The engine blends a translucent surface a good deal less
  // strongly than its alpha says (about alpha^1.6 on what is behind it), so the
  // alphas are higher than they look.
  static const double fogUnexplored = 0.95;
  static const double fogOutOfSight = 0.64;
  static const int fogTint = 0xFF27303F;
  static const int fogDeep = 0xFF141C2B;

  /// The height of the fog sheet above the ground.
  static const double fogLift = 0.06;

  /// An owner colour as the ground and the rings show it: pulled a third of the way to its own grey, so that whose land or unit
  /// it is stays clear without looking painted on. Badges keep the full colour.
  static int muted(int argb) {
    final r = (argb >> 16) & 255, g = (argb >> 8) & 255, b = argb & 255;
    final grey = 0.3 * r + 0.59 * g + 0.11 * b;
    int mix(int v) => (v + (grey - v) * 0.32).round().clamp(0, 255);
    return (argb & 0xFF000000) | (mix(r) << 16) | (mix(g) << 8) | mix(b);
  }

  static OverlayColor c(int argb, double alpha) => OverlayColor.argb(argb, alpha: alpha);
}
