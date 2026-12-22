# Stage 12 exit record

Stage 12 merged in #373, #374 and #392. See [the checklist](../stages/stage-12.md), [matrix and fixed workloads](acceptance.md) and [recruitment measurements](integration-checks.md). The integrated checks on 136a4257 exercised ai_carrier_test, carrier_air_test and carrier_hangar_test. All three suites passed. The carrier technology and hangar are documented in [era research](../../../era-research.md), [navy mastery](../../../military-mastery.md) and [AI priorities](../../../ai/counter-picker.md).

Hosted history checked on 2026-12-22. Core, Flutter, determinism and web passed for #392. One APK job failed and was ignored under the owner's rule. Core and Flutter failed on #402 and #405 while determinism and web passed. Core, Flutter, determinism, web and mobile passed on #414 and #415.

The full golden check on 136a4257 found 31 changed games relative to 8486ef14 (stage 2), two identical games and three new cases (stride on, stride off and stealth air). The integrated roster, movement, research, balance and AI intentionally changed gameplay. The full update used the same clean game library. All 36 game names, winners, rounds, command counts and command hashes agreed between those runs. The updated baseline contains no game logic changes.

No section 17 pairings for #392 were found in the repository. The stage 2 raw data, D-72 mirror and recruitment counts cannot serve as a paired base and head for stage 12. Reconstructing the historic gate would require at least 800 full games across four pairs and two revisions before any extensions. No such claim is made here.

## Historical comparison added under D-119

The [reconstructed sample](tournament/arsenal-sample.md) now records two seeds per pairing with the actual #392 head. The integrated #421 baseline passed hosted core, Flutter, world, scenarios, backend, web build and determinism checks. The historical CI results above are unchanged.
