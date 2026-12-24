import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_details.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  test('one round and one thing are written in the singular', () {
    expect(tr('diplomacy:runningDeal', count: 1, args: {'terms': 'Trade'}), 'Trade · 1 round left');
    expect(tr('diplomacy:runningDeal', count: 2, args: {'terms': 'Trade'}), 'Trade · 2 rounds left');
    expect(tr('diplomacy:pactUntil', count: 1, args: {'round': 9}), 'Pact until round 9 (1 round left), then peace.');
    expect(tr('hudNav:needYou', count: 1), '1 needs you');
    expect(tr('roundReport:needChip', count: 2), '2 need you');
  });

  test('"you" takes its own verb when it is the taker', () {
    const terms = DealTerms(
      get: {ResourceType.wood: 5},
      tradeGive: ResourceType.stone,
      tradeGiveAmount: 1,
      tradeGet: ResourceType.wood,
      tradeGetAmount: 2,
      rounds: 5,
      techGet: 'gunpowder',
    );
    final lines = termsLines(terms, giver: 'Rival', taker: 'you').join('\n');
    expect(lines, contains('You pay 5 wood once'));
    expect(lines, contains('you give 2 wood'));
    expect(lines, contains('You give the technology Gunpowder'));
    expect(lines, isNot(anyOf(contains('gives 2 wood'), contains('You pays'), contains('You gives'))));
  });
}
