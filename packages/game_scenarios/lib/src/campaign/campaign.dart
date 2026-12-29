import 'package:game_core/game_core.dart';

import 'alexander/a01.dart';
import 'alexander/a02.dart';
import 'alexander/a03.dart';
import 'alexander/a04.dart';
import 'alexander/a05.dart';
import 'alexander/a06.dart';
import 'alexander/a07.dart';
import 'alexander/a08.dart';
import 'alexander/a09.dart';
import 'alexander/a10.dart';
import 'caesar/c01.dart';
import 'caesar/c02.dart';
import 'caesar/c03.dart';
import 'caesar/c06.dart';
import 'caesar/c07.dart';
import 'caesar/c08.dart';
import 'caesar/c09.dart';
import 'caesar/c10.dart';
import 'caesar/m05.dart';
import 'caesar/m19.dart';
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
import 'frederick/f01.dart';
import 'frederick/f02.dart';
import 'frederick/f03.dart';
import 'frederick/f04.dart';
import 'frederick/f05.dart';
import 'frederick/f06.dart';
import 'frederick/f07.dart';
import 'frederick/f08.dart';
import 'frederick/f09.dart';
import 'frederick/f10.dart';
import 'genghis/g01.dart';
import 'genghis/g02.dart';
import 'genghis/g03.dart';
import 'genghis/g04.dart';
import 'genghis/g05.dart';
import 'genghis/g06.dart';
import 'genghis/g07.dart';
import 'genghis/g08.dart';
import 'genghis/g09.dart';
import 'genghis/g10.dart';
import 'hannibal/h01.dart';
import 'hannibal/h02.dart';
import 'hannibal/h03.dart';
import 'hannibal/h04.dart';
import 'hannibal/h05.dart';
import 'hannibal/h06.dart';
import 'hannibal/h07.dart';
import 'hannibal/h08.dart';
import 'hannibal/h09.dart';
import 'hannibal/h10.dart';
import 'modern/modern.dart';
import 'napoleon/n01.dart';
import 'napoleon/n02.dart';
import 'napoleon/n03.dart';
import 'napoleon/n04.dart';
import 'napoleon/n05.dart';
import 'napoleon/n06.dart';
import 'napoleon/n07.dart';
import 'napoleon/n08.dart';
import 'napoleon/n09.dart';
import 'napoleon/n10.dart';
import 'ww1/ww1.dart';
import 'ww2/ww2.dart';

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
    Chapter('alexander', [
      alexanderChaeronea, alexanderGranicus, alexanderIssus, alexanderTyre, alexanderGaugamela, alexanderGates,
      alexanderJaxartes, alexanderSpitamenes, alexanderForts, alexanderHydaspes,
    ]),
    Chapter('hannibal', [
      hannibalOath, hannibalSaguntum, hannibalGaul, hannibalRhone, hannibalAlps, hannibalTicinus, hannibalTrebia,
      hannibalTrasimene, hannibalOxen, hannibalCannae,
    ]),
    Chapter('caesar', [
      caesarPirates, caesarBibracte, caesarCliffs, gergovia, alesia,
      caesarRubicon, caesarPharsalus, caesarAlexandria, caesarThapsus, caesarMunda,
    ]),
    Chapter('genghis', [
      genghisBride, genghisGorge, genghisTatars, genghisNight, genghisFires, genghisXia, genghisPass, genghisGrain,
      genghisSamarkand, genghisIndus,
    ]),
    Chapter('frederick', [
      frederickMollwitz, frederickChotusitz, frederickHohenfriedberg, frederickSoor, frederickLobositz, frederickPrague,
      frederickKolin, frederickRossbach, frederickNeumarkt, frederickLeuthen,
    ]),
    Chapter('napoleon', [
      napoleonToulon, napoleonLodi, napoleonPyramids, napoleonMarengo, napoleonAusterlitz, napoleonJena,
      napoleonBorodino, napoleonBerezina, napoleonLeipzig, napoleonWaterloo,
    ]),
    Chapter('ww1', ww1Missions),
    Chapter('ww2', ww2Missions),
    Chapter('modern', modernMissions),
  ];

  /// A rebuilt mission takes over the stars of the one it replaces (new id to old id); the app shows the better of
  /// the two.
  static const Map<String, String> formerIds = {'caesar_05': 'caesar_20', 'varga_01b': 'varga_01'};

  /// The players of [mission] that are directed (see `SeatRole.directed`): computer sides are numbered in the order of
  /// the sides, as the start of the game does.
  static Set<String> directedPlayers(Scenario mission) {
    var ai = 0;
    return {
      for (final side in (mission.start as PlacedStart).sides)
        if (side.seat.isAi)
          if ((PlayerIds.ai(++ai), side.role) case (final id, SeatRole.directed)) id,
    };
  }

  /// Whether [savedScenario] (the `scenario` of a saved game, as its JSON reads) is a game of a mission that has been
  /// removed or rebuilt since: a side is directed in the save and not in the mission, or the other way round. Such a
  /// save no longer loads: the script and the computer player do not play each other's sides.
  static bool isOutdated(Object? savedScenario) {
    if (savedScenario is! Map<String, dynamic> || savedScenario['objectives'] == null) return false;
    final mission = byId(savedScenario['id'] as String);
    if (mission == null) return true;
    final saved = {
      for (final MapEntry(:key, :value) in (savedScenario['seats'] as Map<String, dynamic>? ?? const {}).entries)
        if (value == SeatRole.directed.name) key,
    };
    final now = directedPlayers(mission);
    return saved.length != now.length || !saved.containsAll(now);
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
