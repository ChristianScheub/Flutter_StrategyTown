import 'dart:math';

import '../agents/rule_based/ai_difficulty.dart';
import '../agents/rule_based/doctrine.dart';
import 'start/ai_seat.dart';

/// How strong a level is, as far as the names of the opponents go.
enum LeaderTier {
  /// Very easy and Easy.
  mild,

  /// Medium.
  middle,

  /// Hard, Very hard and the Adaptive AI.
  strong,
}

/// A commander or ruler of history, myth or saga, after whom a computer player of the free game is called. [name] is the English
/// name; the app translates it by [id] (`leader:<id>`). [style] is the play style the person fits.
final class Leader {
  const Leader(this.id, this.name, this.style, this.tier);

  final String id;
  final String name;
  final Doctrine style;
  final LeaderTier tier;
}

/// Who the computer players of a free game are called, chosen by level and play style from the world seed. Two per
/// style and tier; when all are of one kind, the others are called after the same style in another tier, then after
/// anyone, so no name comes twice.
abstract final class Leaders {
  static const List<Leader> all = [
    // Rusher: early and hard.
    Leader('achilles', 'Achilles', Doctrine.rusher, LeaderTier.mild), // the hero of the Iliad, straight into the fight
    Leader('siegfried', 'Siegfried', Doctrine.rusher, LeaderTier.mild), // the dragon slayer of the Nibelungs
    Leader('richard', 'Richard Lionheart', Doctrine.rusher, LeaderTier.middle), // the king who led the charge
    Leader('boudica', 'Boudica', Doctrine.rusher, LeaderTier.middle), // her revolt burned the Roman towns in Britain
    Leader('alexander', 'Alexander', Doctrine.rusher, LeaderTier.strong), // a vast empire in little more than a decade
    Leader('caesar', 'Julius Caesar', Doctrine.rusher, LeaderTier.strong), // conquered Gaul, came, saw and won
    // Turtle: holds and fortifies.
    Leader('hector', 'Hector', Doctrine.turtle, LeaderTier.mild), // held the walls of Troy
    Leader('penelope', 'Penelope', Doctrine.turtle, LeaderTier.mild), // held out in Ithaca for twenty years
    Leader('leonidas', 'Leonidas', Doctrine.turtle, LeaderTier.middle), // held the pass of Thermopylae
    Leader('brunhild', 'Brunhild', Doctrine.turtle, LeaderTier.middle), // the queen of the sagas in her castle
    Leader('arthur', 'King Arthur', Doctrine.turtle, LeaderTier.strong), // held Camelot and the land against the invaders
    Leader('frederick', 'Frederick the Great', Doctrine.turtle, LeaderTier.strong), // held Prussia against a coalition
    // Boomer: cities and growth.
    Leader('romulus', 'Romulus', Doctrine.boomer, LeaderTier.mild), // founded Rome
    Leader('cleopatra', 'Cleopatra', Doctrine.boomer, LeaderTier.mild), // kept rich Egypt trading and alive
    Leader('ramses', 'Ramses', Doctrine.boomer, LeaderTier.middle), // the great builder of Egypt
    Leader('victoria', 'Queen Victoria', Doctrine.boomer, LeaderTier.middle), // an age of industry and growth
    Leader('augustus', 'Augustus', Doctrine.boomer, LeaderTier.strong), // built up and ordered the Roman empire
    Leader('charlemagne', 'Charlemagne', Doctrine.boomer, LeaderTier.strong), // built an empire and its schools
    // Sky and sea: ships and aircraft.
    Leader('odysseus', 'Odysseus', Doctrine.skyAndSea, LeaderTier.mild), // ten years at sea
    Leader('jason', 'Jason', Doctrine.skyAndSea, LeaderTier.mild), // the voyage of the Argo
    Leader('leif', 'Leif Erikson', Doctrine.skyAndSea, LeaderTier.middle), // sailed to America
    Leader('wilhelm', 'Kaiser Wilhelm II', Doctrine.skyAndSea, LeaderTier.middle), // built a battle fleet
    Leader('redBaron', 'Red Baron', Doctrine.skyAndSea, LeaderTier.strong), // Manfred von Richthofen, the flying ace of 1914-18
    Leader('nelson', 'Lord Nelson', Doctrine.skyAndSea, LeaderTier.strong), // won at Trafalgar
    // Raider: quick strikes.
    Leader('robinHood', 'Robin Hood', Doctrine.raider, LeaderTier.mild), // strikes from the forest
    Leader('spartacus', 'Spartacus', Doctrine.raider, LeaderTier.mild), // his band ranged through Italy
    Leader('ragnar', 'Ragnar', Doctrine.raider, LeaderTier.middle), // the raiding Viking of the sagas
    Leader('stoertebeker', 'Störtebeker', Doctrine.raider, LeaderTier.middle), // the pirate of the northern seas
    Leader('hannibal', 'Hannibal', Doctrine.raider, LeaderTier.strong), // over the Alps into Italy
    Leader('arminius', 'Arminius', Doctrine.raider, LeaderTier.strong), // the ambush in the Teutoburg Forest
    // Balanced.
    Leader('marcus', 'Marcus Aurelius', Doctrine.balanced, LeaderTier.mild), // a level-headed ruler
    Leader('theoderic', 'Theoderic', Doctrine.balanced, LeaderTier.mild), // kept Goths and Romans in balance
    Leader('saladin', 'Saladin', Doctrine.balanced, LeaderTier.middle), // general and statesman
    Leader('elizabeth', 'Elizabeth I', Doctrine.balanced, LeaderTier.middle), // careful, weighed both sides
    Leader('napoleon', 'Napoleon', Doctrine.balanced, LeaderTier.strong), // war and law alike
    Leader('otto', 'Otto the Great', Doctrine.balanced, LeaderTier.strong), // battles and alliances built his realm
  ];

  static LeaderTier tierOf(String? level) => switch (AiDifficulty.byName(level ?? '')) {
        AiDifficulty.veryEasy || AiDifficulty.easy => LeaderTier.mild,
        AiDifficulty.hardRules || AiDifficulty.mediumEnhanced || AiDifficulty.hard => LeaderTier.strong,
        _ => LeaderTier.middle,
      };

  /// One leader for every seat (its level and fixed play style), none twice and none whose [nameOf] is in [taken]. A
  /// seat with a fixed play style gets a leader of that style while there is one left, of its own tier first; a seat that chooses
  /// its style itself one of its tier. The same [seed] gives the same leaders; the generators of the game are not touched.
  static List<Leader> pick(List<({String? level, String? style})> seats,
      {required int seed, Set<String> taken = const {}, String Function(Leader)? nameOf}) {
    final used = {for (final name in taken) name.toLowerCase()};
    final pool = [...all]..shuffle(Random(seed));
    final styles = [
      for (final s in seats) s.style != null && AiSeat.allowsPlaystyle(s.level ?? '') ? s.style : null,
    ];
    final picked = List<Leader?>.filled(seats.length, null);
    // The seats with a fixed style first: the others can do with any.
    for (final fixed in [true, false]) {
      for (var i = 0; i < seats.length; i++) {
        if ((styles[i] != null) != fixed) continue;
        final tier = tierOf(seats[i].level);
        Leader? best;
        var bestMiss = 0;
        for (final l in pool) {
          if (used.contains((nameOf?.call(l) ?? l.name).toLowerCase())) continue;
          final miss = (styles[i] == null || styles[i] == l.style.name ? 0 : 10) + (tier.index - l.tier.index).abs();
          if (best == null || miss < bestMiss) {
            best = l;
            bestMiss = miss;
          }
        }
        picked[i] = best!;
        used.add((nameOf?.call(best) ?? best.name).toLowerCase());
      }
    }
    return picked.cast<Leader>();
  }
}
