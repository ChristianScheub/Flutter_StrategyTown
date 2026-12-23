import 'package:game_core/game_core.dart';

extension PickedBuilding on ResolvedSelection {
  /// [selectedBuilding], without going through all buildings when none is selected: the screen asks many times in every
  /// build, and a big game has some ten thousand of them.
  Building? get pickedBuilding => selectedBuildingId == null ? null : selectedBuilding;
}
