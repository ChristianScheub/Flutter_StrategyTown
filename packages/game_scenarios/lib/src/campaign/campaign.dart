import 'package:game_core/game_core.dart';
import 'package:game_world/game_world.dart';

import 'caesar/m11.dart';
import 'caesar/m12.dart';
import 'caesar/m13.dart';
import 'caesar/m14.dart';
import 'caesar/m15.dart';
import 'caesar/m16.dart';
import 'caesar/m17.dart';
import 'caesar/m18.dart';
import 'caesar/m19.dart';
import 'caesar/m20.dart';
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
    Chapter('caesar', [
      bibracte, ariovistus, sabis, veneti, rhineCrossing,
      acrossTheOcean, winterCamp, avaricum, gergovia, alesia,
    ]),
  ];

  /// A mission opens when the one before it is won; a later chapter opens with the sixth mission of the first.
  static bool isUnlocked(String id, Set<String> won) {
    for (final (c, chapter) in chapters.indexed) {
      final i = chapter.missions.indexWhere((m) => m.id == id);
      if (i < 0) continue;
      if (i > 0) return won.contains(chapter.missions[i - 1].id) || won.contains(id);
      return c == 0 || won.contains(chapters.first.missions[5].id) || won.contains(id);
    }
    return false;
  }

  /// The mission played after [id] in its chapter, or the first of the next chapter.
  static Scenario? after(String id) {
    final all = missions.toList();
    final i = all.indexWhere((m) => m.id == id);
    return i < 0 || i + 1 >= all.length ? null : all[i + 1];
  }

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
