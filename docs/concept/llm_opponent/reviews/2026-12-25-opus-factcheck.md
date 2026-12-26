# Review of `ConceptLlmOpponent.md` (first draft), 2026-12-25

Reviewer: an independent AI reviewer (read only; it read the code, it did not run anything or look anything up online).
Scope: the whole concept against the repository. Raw report as delivered; the resolution of every finding is in section 18 of the concept.

**Verdict:** the seam exists, but "doctrine + tweaks" double-counts doctrines, rung 3 of the fallback ladder is wrong, and the Android build has no internet permission. Fix 1-6 before asking for a Go. Paths under `agents/` and `services/` are in `packages/game_core/lib/src/`.

## Wrong

**1. Doctrine double-count (6.2, D-04, D-09, ADR-001).**
- `hard` = `AiLevels.hard.copyWith(neural: true)` with `StyleMode.adaptive` (`ai_levels.dart`), so `profile.doctrines` is true.
- `NeuralAgent` sets `inner.dialOffset` (`neural_agent.dart:62`). `RuleBasedAgent` then plays `clamp(ownDoctrine.knobs + offset)` (`rule_based_agent.dart:114-133`), and `inner.knobs` is overwritten.
- Model "turtle" while the engine picked rusher gives a mix. "turtle" on turtle gives doubled, clamped dials.
- `FortifyModule` runs only if the engine's own `memory.doctrine == turtle` (`:245`), so a model "turtle" builds no wall rings.
- Options:
  - (a) Compensate, no profile change. Write `target - engineDoctrine.knobs`, reading the doctrine from the public `allRuleLogic[seat].memory.doctrine`. Use the const constructor, because `fromList` clamps the difference. It is one turn off when the engine changes doctrine (looked at every 10 rounds). Walls still follow the engine.
  - (b) Use `fixedDoctrine: 'balanced'`. Base becomes neutral and dials absolute. But `setAiPlayerProfile` writes `aiStyles` into the save, load drops the style for neural levels (`ai_seat.dart:21`), and the `adoptGame` assert then fails in debug. Each profile change also discards the agent's memory (`setPlayerProfile`), and rung 2 is no longer the true Adaptive AI.
  - (c) Tweaks only, as the network does; drop "style".
- Recommended: (a), with a test on effective `inner.knobs`.

**2. Rung 3 "no network: neutral dials" (6.2, 12.5, R-04).** With no network, removing `externalKnobs[seat]` leaves `lastKnobs` at the last LLM dials indefinitely (`neural_agent.dart:54-63`). Write `StrategyKnobs.neutral` explicitly. Rung 2 is right: the external path never updates `_lastDecision`, so after 6 rounds the network decides at once. If the network decided under 3 rounds earlier, the old external dials linger until the interval ends.

**3. The fallback profile in 6.2.**
- `hardRules.profile.copyWith(neutral...)` is not "the trick the training environment uses". `game_env.dart:75` uses `AiProfile.balanced` (style neutral, doctrines off), where dials are absolute. `tool/training/environment.dart` uses `hard`.
- The proposed profile has the same dials as `AiLevels.adaptive`, so it is saved as `hard`. Without a network, `hard.available` is false, `AiSeat.tableOf` skips it on load, and the seat gets the game's default profile. D-10 therefore holds only while the network is built in.

**4. Android has no INTERNET permission in release builds.** Only the debug and profile manifests have it. `docs/store/play-store.md` bases its "no data collected" answer on that. Add the manifest change, the privacy text (web page and in-app) and the data-safety form to sections 11.3, 13, 14 and stage 2.

**5. K-06 "Today the apps are sideloaded" omits a plan.** `docs/store/play-store.md` plans a paid Play Store release as an app bundle. Raise K-06 and check Play's rules on AI-generated content (the "voice") and large downloads.

**6. No desktop target exists.** `flutter_app` has only `android`, `ios` and `web`; there is no `linux`, `macos` or `windows`. Stage 1's "desktop game", N-02's desktop latency and stage 5 "desktop (native)" assume one. Either run stage 1 in a desktop browser (the local server must allow CORS, and an HTTPS page calling HTTP may be blocked) or from a Dart tool, or add creating a desktop target as work.

**7. Smaller factual errors in 2.1.**
- It is `DoctrineChooser.every`, not `Doctrine.every` (also 6.3). `agents.dart` exports only `Doctrine`.
- Four app services use the implementation import, not three: add `worker_autopilot.dart` (also D-17).
- The built-in weights come from `tool/training/install.dart`, run lauf4 (`hard_weights.dart` header), not directly from `train_es.dart`. "Against Medium and its styles" is incomplete: the `train_es.dart` defaults also include Very easy and Easy.
- `slice` (50 ms) is the work budget between pauses, not the pause; `breath` is zero (`turn_service.dart`).
- The recorder quote "behaviour of the computer players is not part of it" is about `rulesVersion`. For recordings, cite "a recording holds everybody's moves".
- "Not exported": the names are not, but `StrategyKnobs` values are reachable through `Doctrine.knobs` and `RuleBasedAgent.knobs`. Only `externalKnobs` and naming the type need the import.

## Should-fix

**8. Voice (6.2, stage 6).** `OfferForecast.voice` reads `ruleAgents[ai]` (`diplomacy_forecast.dart:110`), which excludes `NeuralAgent` seats. An LLM seat always speaks as "Strategist", even in the canned fallback. Take the style from the strategist.

**9. Stale global map (K-17).** `externalKnobs` is keyed by ids like `ai_player_1` and survives a new game. Also clear it on new start, restart, replay, a seat's level change and elimination. Test "new game after an LLM game".

**10. Late answers contradict.** 6.2 keeps late answers; N-02 drops them. Define one rule, plus a game-generation check so an old game's answer never lands in a new one.

**11. Fog.** `Perception.of` is public through `rules.dart`, so C-04 is feasible. But:
- Threat and phase live in agent memory (`allRuleLogic`), which is empty after a load. Specify a fallback.
- Rival strength is a sum over *seen* units, so an unseen rival looks weakest. Prompt "seen so far" and "unknown".
- 6.4 always shows the current style; D-14 hides only the reason. The style also reveals plans: hide both under fog.

**12. Download.**
- State that a `200` reply to a Range request means restart, not append. Use `If-Range`/ETag. Re-request the original address on resume, since redirects can expire.
- `crypto` offers no saved hash state that the reviewer knows of: plan to rehash after an app restart. Recheck size at load.
- iOS suspends background transfers unless a background session is used.
- Exclude the file from iCloud backup and Android auto-backup. A 1 GB file may exceed Android's backup quota and stop *saves* being backed up.

**13. Web.**
- WebLLM uses its own compiled model format, not GGUF. One manifest entry cannot serve both, and C-10's hash check may not be possible in its cache. Use per-platform artefacts and state the web integrity rule.
- As far as the reviewer knows, GitHub release assets send no CORS headers, so a browser cannot fetch them. Q-03's recommendation would not cover web.

**14. Native build.** `pubspec.yaml` deliberately holds `path_provider` platform parts back to avoid native build steps. The llama.cpp hook and `connectivity_plus` go against that; address it in K-01 and Q-10. Current llama.cpp Apple builds may need more than iOS 13.0, and Play requires 16 KB page support for native libraries. Verify both.

**15. Models.** Sizes and licences in 6.3 match the reviewer's memory, as does the release-asset limit (under 2 GiB per file). The list looks dated for December 2026: check Qwen3 0.6B/1.7B and newer Gemma licences. No alternative row covers MediaPipe / LiteRT-LM, although section 20 cites it; add A-13. Hedge "a few hundred tokens per second" prefill; mid-range CPUs may be well below. The 2-minute unload also discards the cached system prompt.

**16. Seat marker.** `RivalChoice` is `{level, style}` and `GameSetup.levels` holds level names. Say where the marker lives between setup and start, and for remembered setups. `AutoHarvestSave` is a sound pattern, but `deleteFor` must remove the marker too. Any level display must check the marker: `AiLevelLabel` feeds the stats, country card and game screen, not only `foreign_card_3d.dart`.

**17. Missing cases.**
- Human autopilot (`playSide`) with `hard`: state that it is never an LLM seat.
- Scripted scenario seats bypass the agent (`turn_orchestrator.dart`, `scriptedAgentFor`): disable the option there.
- Autopilot "full" mode ends turns quickly, so answers rarely arrive.
- Accessibility labels for progress and "thinking"; translations of all new texts.
- Licence text readable offline, before download.

**18. Tests and stages.** No test or exit criterion covers R-11 (background pause), R-12 (test button), N-04 (idle unload) or N-05 (RAM gate). The flag is lifted "until stage 4" (stage 3 row) but "until stage 3" (slicing and flags). Choose stage 4, otherwise players see a model page with no on-device runtime.

## Nits

- R-12 cites Q-07 (minimum device), which is unrelated; R-03 cites D-03 (download).
- D-26 belongs to the borders concept; link it.
- `say` is in the stage 1 schema, but voice is stage 6. Drop it until then to save tokens.
- The 0.6 change limit means a style switch takes two or more decisions; say so.
- The example prompt's round 47 is not on the 1, 4, 7... cadence.
- D-01 quotes "ein lokales"; the owner wrote "n lokales". The conversation dates could not be verified.

## Verified

- `PlayerAgent` and its comment; the agent factory and noise wrapper; `interval = 3`.
- 54 inputs, layers `[54, 32, 14]`, about 23 KB; 14 dials and the named vectors (the source comment says "Thirteen"; the document is right).
- Six doctrines and menu names; 51.2 % +/- 7.9, 24 of 24, turtle strongest, rusher weakest; the quoted README rules.
- `aiLevels` saved and restored; five occasions with two lines each; `path_provider` direct, `crypto` and `ffi` transitive.
- The hook file, iOS 13.0, `minSdk`, workflows, storage split and `supportFolder`.
- Determinism (6.6, 11.4): correct. Recordings hold AI commands, level changes and round checksums, so replay needs no model.
- Structure: all 21 sections in order, banner and history present. Every ID used is defined except D-26. No Mermaid syntax errors by reading (not rendered).
