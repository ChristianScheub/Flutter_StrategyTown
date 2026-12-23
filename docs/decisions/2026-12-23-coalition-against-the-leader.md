# Decision: computer players join forces against a runaway leader

- **Date:** 2026-12-23
- **Status:** accepted and implemented

## Rules (`CoalitionRules`)

- A player can **pledge** to stand against a leader from round 40 on, with at least three players still in. The leader
  holds at least 1.3 times as many cities as the one who pledges and 3 more, and is ahead of everybody else by 25 %
  and at least 2 cities. An ally cannot be pledged against.
- A pledge is public: the leader is told, with the round from which war may follow (5 rounds later).
- It ends by itself at the end of a round once the leader is no longer well ahead of that member (1.15 times and 2
  cities), is no longer first, or the two are allied.
- A match option, on by default for new games. Saves from before it load with it off.

## What the computer players do (levels with `AiProfile.coalitions`)

- They pledge as soon as the rules allow, except against a player they think of as a friend.
- Members make peace with each other and ally; a human player who trails the same leader is offered an alliance.
- They give the leader no pact, alliance, deal or technology.
- After the warning they declare war on the leader, when somebody stands with them, their own army is at least 40 %
  of the leader's and all who stand together are not weaker than it. They start no other war meanwhile.
- They give that war up only when the leader's army is 1.3 times that of all members, or four times their own.

## Levels

Hard, Very hard and the Adaptive AI. Very easy makes no alliances at all; Easy is where a beginner learns to win by
growing; Medium does not join its allies' wars, so a coalition of Medium players would be half-hearted. It is one
column in `ai_levels.dart`.

## Limits

- The lead is counted in cities only, not in army or research.
- The leader is a single player; an alliance that leads together does not count.
- Coalition members who ally share the victory, as any alliance does.
