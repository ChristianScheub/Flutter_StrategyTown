# Open questions and known issues

## Known issues

- **Siege size.** `AiView.siegeNeed` counts every known tower on the map as if it felled a parked stack
  per shot; the need grows to 700-8000 and big armies keep arming instead of attacking. Counting only
  towers near the target did not help with fog and was slightly worse against the network, probably
  because it underestimates towers on the way and towers built later. Idea: count towers within fire
  range of the target and along the approach, with a safety margin and a cap. Needs a real saved game
  with the stand-still. See `tool/siege_ns/README.md` on the branch `claude/ai-siege`.
- **Medium against Easy** is 97.5 % at 1000 rounds; the target was 70-80 %.
- **Very hard against Hard** is only 62.5 % at 1000 rounds (the head start fades). Untested lever:
  ambition above 1.0 or a lasting advantage.
- **Early end by alliance.** About a quarter of the fog games end at round 110-250 by a three-player
  alliance; the late game is not reached there.
- **Build.** `ipa` (and sometimes `apk`) fail in CI on main; not caused by the AI work.
- **Network.** The built-in network was trained on old rules and trails hard; it needs retraining.
- **Offer forecast.** Before the first played round the forecast shows "their plan is not known".

- **A player across water is nearly safe among several players.** 4 player ring map with one island: the island loses 0.4 to
  1.1 cities a game, the mainland players 7 to 10. The hunt over water only runs while no rival at war can be reached by land,
  and war targets are picked by reach and distance.
- **With fog a rival across the sea** is, on Hard and Very hard, now first seen around round 95 to 97 (median of 79
  `overseas_sim` games, was 205 to 214). Its city still falls late or never in some seeds where it fell early before (about
  one seed in eight is over 50 rounds later). Among several players the hunt still only goes over water while no rival at
  war can be reached by land.

## Ideas not tried

- A fallback with empty memory for the offer forecast.
- Sky and sea does not yet build more ships than the other styles in the six-style run; look at a real
  game to see whether its crossings and settling happen. The rusher is the weakest style; decide
  whether that is wanted.
- Style menu bars (attack/defence/growth) are hand-set and may not match the new behaviour.
