import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_texts.dart';
import '../services/settings_service.dart';

/// How the map is drawn. A setting of the player, changeable in a running game
/// (More > Settings).
enum MapStyle {
  /// The tilted 3D map drawn with the canvas: light on the device.
  classic('Classic'),

  /// The map drawn by the 3D engine (flutter_scene): richer, needs a strong device.
  realistic('Realistic (beta)');

  final String _label;
  const MapStyle(this._label);

  /// The name of the style in the language of the app.
  String get label => tr('mapStyle:$name', fallback: _label);

  MapStyle get other => this == classic ? realistic : classic;

  static MapStyle byName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => classic);
}

/// The chosen map style; starts as [MapStyle.classic] and takes the saved choice
/// once it is read.
class MapStyleNotifier extends StateNotifier<MapStyle> {
  MapStyleNotifier({MapStyle? initial, bool load = true}) : super(initial ?? MapStyle.classic) {
    if (load && initial == null) _load();
  }

  Future<void> _load() async {
    final saved = MapStyle.byName(await SettingsService.loadMapStyle());
    if (mounted && saved != state) state = saved;
  }

  /// Sets the style and keeps it for the next start.
  void choose(MapStyle style) {
    if (style == state) return;
    state = style;
    SettingsService.saveMapStyle(style.name);
  }

  void toggle() => choose(state.other);
}

final mapStyleProvider = StateNotifierProvider<MapStyleNotifier, MapStyle>((ref) => MapStyleNotifier());
