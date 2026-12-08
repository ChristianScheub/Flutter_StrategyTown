# medium-quality: status

Stage: first behaviour changes behind the flag, measuring.

Committed:
- `mediumNext` level (not offered in the UI): Medium plus the `AiProfile.advanced` flag, so new and
  old Medium can play each other in one tournament. Behind the flag nothing differs yet.
- `tool/ai_duel.dart`: one game with a timeline (diplomacy changes, city captures, eliminations,
  per-player army, kills and losses to units / towers).

Baseline observations (Medium self-play, 4 games, 2/3/4 players):
- Armies grow to 200-300 land units; wars turn into long stand-offs (2-player far game still
  undecided at turn 200 with ~270 soldiers each).
- Combat has no counter-attack, so first strike decides. The army walks toward its target each turn
  and units arrive one by one inside enemy reach without striking (suspected main tactical weakness).
- 4-player diplomacy is incoherent at times (allied with A while A's enemy holds a pact with me).

Changes behind the flag so far (`tactics.dart`, `military_module.dart`):
- battlefield arithmetic (damage by the rules' formula, expected damage on a tile next enemy turn)
- kill-first target choice, ranged units fire from the tile with the least return fire
- safe advance: no walking into reach of a stronger group without striking; strike when locally 1.5x
- force allocation: only as many defenders as the local threat needs, the rest keeps the campaign
- evade: units that did not strike and stand in a lethal spot step out of reach

Tournament tables (new vs old Medium, 2 players, near+medium, seat-swapped):
- v1 (safe advance + kill-first only): 1 won, 5 lost of 6 finished -> worse, stopped.
  Diagnosis: non-striking units left standing inside enemy reach; defenders only held.
- v4 (all of the above): running.

- v7 (tactics + campaign target + local defence, 2 players near/medium, 11 of 16 games before stopping):
  mediumNext 2 won, old Medium 2 won, 7 draws at 400 rounds -> not better yet; draws dominate.

Findings from long timelines (tool/ai_duel.dart, fixed: the event log is bounded, so stats after
round ~200 were wrong before):
- 2-player wars are a meat grinder: 1500-2500 units lost per side over 300 rounds, cities change
  hands back and forth, kill ratio near 1:1. Both sides train at most 10 units per round (the AI's
  own limit) and lose ~8 per round, so neither breaks through.
- Stalemate rule: after 80 rounds of war a peace offer is made and accepted, war follows 2-3
  rounds later (cycle).
- Seed 7 (3 players): one start is an emergency position in the map corner, reachable only over
  water/air; that game cannot be decided by land. Map/start problem, not AI: excluded from tuning.
- Resources grow to billions late; the market only matters early.

Human-seat play (tool/play.dart, two test games by a scripted human player, seed 5): both old and
new Medium won (round 58 / 68). The players noted: the AI keeps a large stacked army with archers in
front, strikes first, captures empty cities; little army in the first 40 rounds.

Push to GitHub worked after the GitHub App was installed.

Environment: 4 cores; one 2-player game ~1.5 min (AOT), 3-4 players several minutes.

Next: threat-aware advance and kill-first target choice in the army (behind the flag), then
tournaments new vs old Medium.
