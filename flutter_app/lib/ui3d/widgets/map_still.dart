import 'package:flutter/widgets.dart';

/// The map stands still: while rounds run on their own it is drawn once per round, so nothing on it glides, grows or glitters
/// and no clock asks for frames between. The camera is not concerned: the player can look around as ever.
class MapStill extends InheritedWidget {
  const MapStill({super.key, required this.still, required super.child});

  final bool still;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MapStill>()?.still ?? false;

  @override
  bool updateShouldNotify(MapStill old) => old.still != still;
}
