# medium-quality: status

Stage: setup and baseline study (no behaviour change yet).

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

Tournament tables: none yet.

Environment: 4 cores; one 2-player game ~1.5 min (AOT), 3-4 players several minutes.

Next: threat-aware advance and kill-first target choice in the army (behind the flag), then
tournaments new vs old Medium.
