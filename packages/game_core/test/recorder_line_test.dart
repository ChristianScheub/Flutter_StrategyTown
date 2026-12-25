import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// A recorded command is the text `jsonEncode` writes for it, to the letter, whatever its strings hold.
void main() {
  /// Plain ids, and what JSON escapes or a shortcut could get wrong: quotes, backslashes, control characters, a pair and
  /// a lone half of a surrogate pair, the line separators.
  final odd = [
    'u_1',
    '',
    'a "quoted" \\ name',
    'line\nbreak\ttab\u0000\u001f',
    'Zoë  \u007f \u2028 \u2029',
    'face \u{1F600}',
    'half \ud800',
    '\udc00 half',
    '\ufffd',
  ];

  List<GameCommand> all(String a, String b) {
    const at = Position(x: -16383, y: 0);
    return [
      MoveUnit(a, b, at),
      MoveUnit(a, b, at, covert: true),
      FoundCity(a, b),
      BuildWithUnit(a, b, BuildingType.farm),
      BuildAt(a, BuildingType.wall, at),
      Harvest(a, b),
      TrainUnit(a, b, UnitType.settler),
      UpgradeBuilding(a, b),
      UpgradeUnit(a, b),
      RepairWall(a, b),
      SetAutoRepair(a, b, true),
      Attack(a, b, at),
      LayMine(a, b),
      Demolish(a, b),
      MoveCapital(a, b),
      BuildOnWater(a, b, BuildingType.wall, at),
      Embark(a, b, b),
      Disembark(a, b, at),
      Exchange(a, b, ResourceType.wood, ResourceType.food, 40),
      StartResearch(a, b, b),
      BuyMastery(a, b),
      BuyMastery(a, b, level: 3),
      ChooseEraGift(a, b),
      DeclareWar(a, b),
      Propose(a, b, ProposalKind.values.first),
      EndDeal(a, b),
      ChooseEventOption(a, b, b),
      Respond(a, b, false),
      LeaveAlliance(a),
      StealTechnology(a, b, b),
      Hack(a, b),
    ];
  }

  test('every command type, with odd strings, is written as jsonEncode writes it', () {
    for (final text in odd) {
      for (final command in [...all(text, 'id'), ...all('p', text)]) {
        expect(
          GameRecorder.commandLine(7, 12345, command),
          jsonEncode({'e': 'cmd', 't': 7, 'i': 12345, 'c': CommandCodec.toJson(command)}),
          reason: '${command.type} with ${jsonEncode(text)}',
        );
      }
    }
  });
}
