# Decision: there is only one diplomacy (the former "deep diplomacy")

- **Date:** 2026-12-22
- **Status:** accepted and implemented
- **Decided by:** project owner

## Context

The game had a set-up switch "Diplomacy: Classic / Deep" (`GameSetup.diplomacy`, default **Classic**), stored as
`GameState.diplomacyDeep`. Deep was not a second system: it added a layer on top of the classic war, peace, pact
and alliance rules. Every rule, the computer players, the window and the tools had to handle both cases.

| | Classic | Deep |
|---|---|---|
| Computer players answer offers by | army strength (only a left alliance is remembered) | the same, plus their opinion of the asker |
| Incidents (conquests, broken treaties, troops at the border, ...) | not recorded | recorded, fading over time |
| Reputation, reason for war | no | yes |
| Deals (payments, trade, shared sight, border guarantee, right of passage, technology) | no | yes |
| Nuclear retaliation of the computer players | never | possible |
| A detected stealth unit | only expelled | expelled and remembered |

## Decision

Remove the switch. Every game plays with what was called deep diplomacy. The option, the enum `DiplomacyMode`, the
state flag `diplomacyDeep`, `setDiplomacyDeep`, the `--deep` argument of the tools and every branch on them are
deleted, not just fixed to `true`.

## Reasons

- Deep diplomacy is the game that is wanted; most of the diplomacy work (deals, borders, covert and cyber
  incidents, strategic strikes) only took effect there, and players did not get it by default.
- One code path less to build, test and measure. Most of the measuring tools and 75 % of the training games already
  ran with deep diplomacy.

## Alternatives

- **Keep the switch, change the default to Deep:** keeps both code paths and their tests.
- **Keep the flag in the state, always `true`:** smaller change, but leaves dead branches behind.

## Consequences

- **Saved games:** they load. The keys `diplomacyDeep` (state) and `diplomacy` (set-up) are ignored. A former
  classic game continues with the full diplomacy; it starts without incidents, but the computer players can act
  differently from that round on.
- **Recordings:** `rulesVersion` went from 3 to 4, so older recordings are refused instead of replaying
  differently.
- **Difficulty levels:** unchanged. Very easy still keeps no opinions and takes no deals, Easy remembers only
  conquests and betrayal and takes only simple payments.
- **Backend:** it starts games with the default options, so it now plays with the full diplomacy too.
- **Neural network:** the size of its inputs is unchanged; the input "deep diplomacy on" is now always 1.
- **Determinism and benchmarks:** fixed AI games that ran in classic mode play differently now, so the
  base-against-head determinism check differs for this change (intended). Games that were already deep should play
  the same but have other checksums, because the flag is no longer part of the saved state.
  The behaviour lock and baseline in `packages/game_core/tool/bench/baseline/` cannot be used until they are taken
  again (`golden --suite full --update`, `baseline`): the description of every game lost its `deep=` part, so the
  lock reports a changed scenario and `tool/bench/selftest.dart` fails.

## Open

- The weights of opinion and deals are largely first values (see `STATUS.md`, "Deep diplomacy"); with every player
  now meeting them, they are worth a balancing round.
- The runtime cost of the change was not measured.

Older documents in `docs/` and `STATUS.md` still say "deep diplomacy" and "classic"; they describe the state at the
time they were written.
