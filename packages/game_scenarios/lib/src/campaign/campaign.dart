import 'package:game_core/game_core.dart';
import 'package:game_world/game_world.dart';

import 'foundations/m01.dart';
import 'foundations/m02.dart';
import 'foundations/m03.dart';
import 'foundations/m04.dart';
import 'foundations/m05.dart';
import 'foundations/m06.dart';
import 'foundations/m07.dart';
import 'foundations/m08.dart';
import 'foundations/m09.dart';
import 'foundations/m10.dart';

/// Missions that are played one after the other.
final class Chapter {
  const Chapter(this.id, this.missions);
  final String id;
  final List<Scenario> missions;
}

/// The campaign: chapters of missions. A new mission is one file and one line here.
abstract final class Campaign {
  static final List<Chapter> chapters = [
    Chapter('foundations', [
      firstHouses, fullStores, smokeInTheEast, rightWeapon, scholars, robbersKeep, threeNeighbours, acrossTheWater,
      brokenRealm, rivalHouse,
    ]),
  ];

  static Iterable<Scenario> get missions => chapters.expand((c) => c.missions);

  static Scenario? byId(String id) => missions.where((m) => m.id == id).firstOrNull;

  /// Registers the objectives and the sketched maps of every mission. Call it before a mission is started or a save
  /// is loaded (the app at start-up, tools and tests).
  static void install() {
    for (final m in missions) {
      ObjectiveLibrary.register(m.id, m.objectives!);
      final start = m.start as PlacedStart;
      Maps.register(start.mapId, SketchWorld(start.rows));
    }
  }
}
