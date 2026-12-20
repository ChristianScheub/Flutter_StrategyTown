/// A start alliance of a scenario: every pair of these factions (by id) is allied from the first round. Any number of
/// members: the limit of an alliance is only checked when a pact is PROPOSED in play (`Scenario.allianceLimit`), not by data.
final class Alliance {
  const Alliance(this.members);

  final List<String> members;
}

/// A start war of a scenario: every pair of these factions (by id) is at war from the first round.
final class War {
  const War(this.members);

  final List<String> members;
}
