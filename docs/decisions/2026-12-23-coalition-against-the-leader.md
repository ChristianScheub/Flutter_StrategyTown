# Decision: computer players join forces against a runaway leader

- **Date:** 2026-12-23
- **Status:** accepted and implemented

## Scope

Only the computer players change (`diplomacy_module.dart`). No rule of the game, no scenario, no save format and
no screen: they use the offers and declarations every player has.

## When a player is a runaway, to one computer player

From round 40 on, with at least three players in: the leader holds at least 1.3 times its cities and 3 more, and is
ahead of everybody else by 25 % and at least 2 cities. An ally or a player it thinks of as a friend is none. It goes
on standing against it while the leader is first with 1.15 times its cities and 2 more.

## What it does then (levels with `AiProfile.coalitions`)

- It offers an alliance to the others who trail the same leader, computer or human, and accepts theirs.
- It gives the leader no pact, alliance, deal or technology; asked, it says why.
- With an ally, once that alliance has stood for 5 rounds (the warning everybody can see in the diplomacy window),
  it declares war on the leader, when its own army is at least 40 % of the leader's and all who stand together are
  not weaker. It starts no other war meanwhile and makes peace with others who keep its army. The exception is an
  army that cannot walk to any enemy of the wars it is in: that one is used as before (`idle_army.dart`).
- It declares no war on another who trails the same leader, unless that one is nearly beaten, and does not refuse it
  a pact as somebody it means to attack. The idle army is never sent against it.
- It gives that war up only when the leader's army is 1.3 times that of all of them, or four times its own, also when
  its army cannot walk to the leader.

## Levels

Hard, Very hard and the Adaptive AI. Very easy makes no alliances at all; Easy is where a beginner learns to win by
growing; Medium does not join its allies' wars, so a coalition of Medium players would be half-hearted. It is one
column in `ai_levels.dart`, which is also the switch.

## Limits

- Whoever allied with the leader before it pulled ahead stays its ally: leaving an alliance marks a player as a
  traitor for good. In 24 test games (4 players, Hard, 300 rounds) that was about a third of the others (a fifth
  without the coalition; why it is more with it was not examined).
- The same games, the players not allied with the leader, without and with the coalition: pairs allied 50 % and 88 %,
  pairs at war with each other 26 % and 5 %, at war with the leader 53 % and 62 % of the time. Rounds with a runaway
  1099 and 850. New declarations of war on a runaway did not rise (17 and 12). The sample is small.
- The lead is counted in cities only, not in army or research.
- The leader is a single player; an alliance that leads together does not count.
- There is no message of its own: a leader sees the alliance and the refusals, not an announcement.
- Allies who beat the leader share the victory, as any alliance does.
