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

/// A commander or ruler of history, after whom a computer player of the free game is called. [name] is the English
/// name; the app translates it by [id] (`leader:<id>`). [style] is the play style the person fits.
final class Leader {
  const Leader(this.id, this.name, this.style, this.tier);

  final String id;
  final String name;
  final Doctrine style;
  final LeaderTier tier;
}

/// Who the computer players of a free game are called, chosen by level and play style from the world seed. Two per
/// style and tier, so that the most opponents there are (`GameSetup.maxOpponents`) always find a name of their tier.
abstract final class Leaders {
  static const List<Leader> all = [
    // Rusher: early and hard.
    Leader('pyrrhus', 'Pyrrhus', Doctrine.rusher, LeaderTier.mild), // stormy campaigns, victories dearly bought
    Leader('harald', 'Harald Hardrada', Doctrine.rusher, LeaderTier.mild), // the quick strike at England, 1066
    Leader('tomyris', 'Tomyris', Doctrine.rusher, LeaderTier.middle), // beat Cyrus in open battle (Herodotus)
    Leader('trungTrac', 'Trưng Trắc', Doctrine.rusher, LeaderTier.middle), // led the quick rising against the Han, AD 40
    Leader('alexander', 'Alexander', Doctrine.rusher, LeaderTier.strong), // a vast empire in little more than a decade
    Leader('thutmose', 'Thutmose III', Doctrine.rusher, LeaderTier.strong), // the surprise advance on Megiddo
    // Turtle: holds and fortifies.
    Leader('antoninus', 'Antoninus Pius', Doctrine.turtle, LeaderTier.mild), // built the Antonine Wall; a largely peaceful reign
    Leader('chandBibi', 'Chand Bibi', Doctrine.turtle, LeaderTier.mild), // defended Ahmednagar
    Leader('matilda', 'Matilda', Doctrine.turtle, LeaderTier.middle), // of Tuscany: her castles held against Henry IV
    Leader('fabius', 'Fabius', Doctrine.turtle, LeaderTier.middle), // wore Hannibal down by waiting
    Leader('aethelflaed', 'Aethelflaed', Doctrine.turtle, LeaderTier.strong), // a net of fortified towns in Mercia
    Leader('vauban', 'Vauban', Doctrine.turtle, LeaderTier.strong), // the builder of fortresses
    // Boomer: cities and growth.
    Leader('hatshepsut', 'Hatshepsut', Doctrine.boomer, LeaderTier.mild), // trade and great buildings
    Leader('sejong', 'Sejong', Doctrine.boomer, LeaderTier.mild), // learning and development in Korea
    Leader('mansaMusa', 'Mansa Musa', Doctrine.boomer, LeaderTier.middle), // the rich and wide Mali
    Leader('pachacuti', 'Pachacuti', Doctrine.boomer, LeaderTier.middle), // made the Inca realm great
    Leader('cyrus', 'Cyrus', Doctrine.boomer, LeaderTier.strong), // founder of the Persian empire
    Leader('augustus', 'Augustus', Doctrine.boomer, LeaderTier.strong), // built up and ordered the Roman empire
    // Sky and sea: ships.
    Leader('zhengHe', 'Zheng He', Doctrine.skyAndSea, LeaderTier.mild), // the treasure fleets
    Leader('sayyida', 'Sayyida al-Hurra', Doctrine.skyAndSea, LeaderTier.mild), // ruled Tétouan and its corsairs
    Leader('artemisia', 'Artemisia', Doctrine.skyAndSea, LeaderTier.middle), // led her own ships for Persia at Salamis
    Leader('rajendra', 'Rajendra Chola', Doctrine.skyAndSea, LeaderTier.middle), // sent a fleet to Southeast Asia
    Leader('themistocles', 'Themistocles', Doctrine.skyAndSea, LeaderTier.strong), // built the fleet of Athens
    Leader('yiSunSin', 'Yi Sun-sin', Doctrine.skyAndSea, LeaderTier.strong), // undefeated at sea
    // Raider: quick strikes.
    Leader('grace', "Grace O'Malley", Doctrine.raider, LeaderTier.mild), // the Irish sea raider
    Leader('boudica', 'Boudica', Doctrine.raider, LeaderTier.mild), // her revolt burned the Roman towns in Britain
    Leader('viriathus', 'Viriathus', Doctrine.raider, LeaderTier.middle), // guerrilla war against Rome
    Leader('amanirenas', 'Amanirenas', Doctrine.raider, LeaderTier.middle), // queen of Kush, raided Roman Egypt and stood up to Rome
    Leader('hannibal', 'Hannibal', Doctrine.raider, LeaderTier.strong), // over the Alps into Italy
    Leader('zhengYiSao', 'Zheng Yi Sao', Doctrine.raider, LeaderTier.strong), // led the largest pirate fleet
    // Balanced.
    Leader('seondeok', 'Seondeok', Doctrine.balanced, LeaderTier.mild), // queen of Silla, held her own between stronger neighbours
    Leader('marcus', 'Marcus Aurelius', Doctrine.balanced, LeaderTier.mild), // a level-headed ruler
    Leader('zenobia', 'Zenobia', Doctrine.balanced, LeaderTier.middle), // ruler of Palmyra
    Leader('hammurabi', 'Hammurabi', Doctrine.balanced, LeaderTier.middle), // law code, alliances and war
    Leader('scipio', 'Scipio', Doctrine.balanced, LeaderTier.strong), // beat Hannibal
    Leader('saladin', 'Saladin', Doctrine.balanced, LeaderTier.strong), // general and statesman
  ];

  static LeaderTier tierOf(String? level) => switch (AiDifficulty.byName(level ?? '')) {
        AiDifficulty.veryEasy || AiDifficulty.easy => LeaderTier.mild,
        AiDifficulty.hardRules || AiDifficulty.mediumEnhanced || AiDifficulty.hard => LeaderTier.strong,
        _ => LeaderTier.middle,
      };

  /// One leader for every seat (its level and fixed play style), none twice and none whose [nameOf] is in [taken]. A
  /// seat with a fixed play style gets a leader of that style, of its own tier if there is one left; a seat that chooses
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
