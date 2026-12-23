import '../../models/game/text_ref.dart';
import 'doctrine.dart';

/// What a computer player says on an occasion. Display only: it changes no
/// decision. The sentence is picked from a fixed table by the doctrine, the
/// occasion, the round and the speaker, so the same game says the same things.
enum SayOccasion { offerPeace, refuse, offerTrade, tribute, thanks }

class DiplomacyTexts {
  DiplomacyTexts._();

  /// The personality's name for a doctrine.
  static String personality(Doctrine? d) => switch (d ?? Doctrine.balanced) {
        Doctrine.rusher => 'Warlord',
        Doctrine.turtle => 'Bastion',
        Doctrine.boomer => 'Pioneer',
        Doctrine.skyAndSea => 'Admiral',
        Doctrine.raider => 'Raider',
        Doctrine.balanced => 'Strategist',
      };

  /// The sentence (two to choose from per doctrine and occasion).
  static String say(Doctrine? doctrine, SayOccasion occasion, int turn, String speaker) {
    final options = _table[doctrine ?? Doctrine.balanced]![occasion]!;
    return options[_pick(options.length, turn, speaker)];
  }

  /// The key of the sentence [say] gives for the same arguments, for an app that translates it.
  static TextRef sayRef(Doctrine? doctrine, SayOccasion occasion, int turn, String speaker) {
    final d = doctrine ?? Doctrine.balanced;
    return TextRef('rivalLine:${d.name}.${occasion.name}.${_pick(_table[d]![occasion]!.length, turn, speaker)}');
  }

  static int _pick(int count, int turn, String speaker) {
    var h = turn;
    for (final c in speaker.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h % count;
  }

  static const _table = <Doctrine, Map<SayOccasion, List<String>>>{
    Doctrine.rusher: {
      SayOccasion.offerPeace: ['Enough blood for now. Let us stop.', 'My army needs rest, not you. Peace?'],
      SayOccasion.refuse: ['No. Come and take it.', 'Your offer insults me.'],
      SayOccasion.offerTrade: ['Iron for food, and no tricks.', 'A fair swap keeps my soldiers fed.'],
      SayOccasion.tribute: ['Pay, and I will put the sword away.', 'Peace has a price. Pay it.'],
      SayOccasion.thanks: ['Accepted. Do not waste it.', 'Good. We understand each other.'],
    },
    Doctrine.turtle: {
      SayOccasion.offerPeace: ['Walls hold, but peace is cheaper.', 'Let us both keep what we have.'],
      SayOccasion.refuse: ['We need more than that.', 'Not on these terms.'],
      SayOccasion.offerTrade: ['Stone for wood, steady and for years.', 'A long trade suits us both.'],
      SayOccasion.tribute: ['A payment, and the gates stay shut.', 'Pay for the quiet.'],
      SayOccasion.thanks: ['Agreed. A sound arrangement.', 'Thank you. It will be kept.'],
    },
    Doctrine.boomer: {
      SayOccasion.offerPeace: ['There is land for everyone. Peace?', 'War wastes good fields. Let us end it.'],
      SayOccasion.refuse: ['Not this time, friend.', 'That does not help my cities grow.'],
      SayOccasion.offerTrade: ['Food for wood: both of us grow.', 'Let us trade and build.'],
      SayOccasion.tribute: ['A small payment and we are done.', 'Pay a little and the fields stay quiet.'],
      SayOccasion.thanks: ['Wonderful, thank you!', 'Gladly. Let us build.'],
    },
    Doctrine.skyAndSea: {
      SayOccasion.offerPeace: ['The seas are wide enough for both.', 'Let the war end where the shore begins.'],
      SayOccasion.refuse: ['The tide is against it.', 'No. The winds say no.'],
      SayOccasion.offerTrade: ['Cargo for cargo, by sea.', 'A steady trade, ship to ship.'],
      SayOccasion.tribute: ['Pay the harbour fee for peace.', 'A tribute, and the fleet turns away.'],
      SayOccasion.thanks: ['Fair winds to you.', 'Agreed. Smooth sailing.'],
    },
    Doctrine.raider: {
      SayOccasion.offerPeace: ['The loot is thin here. Peace.', 'I have richer targets. Let us stop.'],
      SayOccasion.refuse: ['Try again with more.', 'Ha. No.'],
      SayOccasion.offerTrade: ['Take my spoils, give me yours.', 'A quick swap, no questions.'],
      SayOccasion.tribute: ['Hand it over and I leave.', 'Pay, or I will take it.'],
      SayOccasion.thanks: ['Pleasure doing business.', 'Good. I will go elsewhere.'],
    },
    Doctrine.balanced: {
      SayOccasion.offerPeace: ['I propose we end this war.', 'Peace would serve us both.'],
      SayOccasion.refuse: ['I must decline.', 'That does not work for me.'],
      SayOccasion.offerTrade: ['I propose an even trade.', 'Let us exchange what we can spare.'],
      SayOccasion.tribute: ['Peace for a payment.', 'I will stop, for a price.'],
      SayOccasion.thanks: ['Accepted, thank you.', 'Agreed. Thank you.'],
    },
  };
}
