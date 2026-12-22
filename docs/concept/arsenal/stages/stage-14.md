# Stage 14 — Modernisation, main battle tank and space programme

See [ConceptArsenal.md](../ConceptArsenal.md), sections 6.2.11, 6.8 and 16, and the [local evidence](../analysis/stage-14-exit.md).

- [x] Ten era VI technologies, main battle tank and SAM launcher. The integrated roster pins 82 unit types, 19 roles, 120 technologies and thresholds 9/10/8/11/13.
- [x] Technology effects, prerequisites, training, mastery, veteran groups and the three modern-era scenario fit rows.
- [x] The new units pass the engagement and both reach gates. D-95 records the tank defence change.
- [x] The space centre is a technology-gated wonder, saves normally and reveals the map to its owner in rounds divisible by 20. Ordinary sight and visible-rival queries continue to use local vision.
- [x] Rogue AI removes two turns of research savings for three rounds. Firewalls protect the owner and the schedule before round 60 matches the base.
- [x] Stride-2 land units walk twice as far and pay whole actions per move, including odd-step moves. Research loss, the reach cache, civilians, boats, aircraft, the 16-tile light tank raid, the partisan capture restriction and the stealth bump have focused coverage.
- [x] The fixed-call stride ratio is 3.33×, below 4.5×. The open-field reach is 685 tiles including the start. The mid and late saves produce the same counters and results as the base.
- [x] AI research and training use the new content. The route and threat callers use the stride, with a source audit for direct distance comparisons and route cuts.
- [x] Run the Flutter overlay widget test and exercise the space centre, SAM launcher and event presentation in the app.
- [x] Exercise every audited route caller with an explicit stride-1 and stride-2 fixture, including a complete AI turn and a border prompt.
- [x] Full determinism, golden, tournament and hosted CI runs.

## Review disposition

The stride overlay widget passed with cached package metadata and --no-pub. The independent review questioned even-distance rounding. In PathFinder the parent distance c is zero-based, so the neighbour is c + 1 and ceil((c + 1) / stride) is (c + stride) ~/ stride. modernisation_test checks distances 2, 3 and 4 at costs 1, 2 and 2.

## Acceptance evidence (D-101)

Flutter stride_overlay_test exercised the stride-2 overlay. action_panel_test selected the space centre and SAM launcher. events_ui_test rendered an actual forced Rogue AI effect with a three-round duration and two rounds of lost research savings.

## Combined acceptance (D-107–111)

Both strides passed a complete Hard builder turn and the Flutter border prompt. The source audit and six fixed workloads passed. Exhaustive route and tournament checks remain open. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.

## Validation follow-up (D-112)

MovementRules.legEnd now handles stopping short of the target as well as reserving work actions. arsenal_stride_test, border_passage_test and Flutter auto_harvest/march_test exercise both strides for builders, raids, event responses, ruins, border exits and harvesting. The focused core group passed 62 checks and the Flutter group passed 11. Individual route coverage remains under audit.

## Integrated exit checks (D-114 and D-115)

The 12 tests in arsenal_stride_test passed including wounded troops returning home during plague and approaching occupied targets with one action at both strides. See the [integration evidence](../analysis/stage-12-exit.md) for golden and CI results. This does not certify every call site.

## Victory option off (D-116)

Six additional explicit stride cases cover an unfunded research builder and a one-action guard approaching a threatened city or library with the victory option off. All 18 arsenal_stride_test cases passed.

## Initial comparison (D-119, superseded)

The [caller matrix](../analysis/stage-14-exit.md) records both strides, the complete turn and the border prompt. The [paired sample](../analysis/tournament/arsenal-sample.md) does not certify the full tournament.

## Final acceptance, 2026-12-22

[Section 17 results and raw data](../analysis/tournament/arsenal-sample.md) cover 100 paired seeds per difficulty comparison. All four pairings passed (minimum L −2.2 pp). See the [golden and CI record](../analysis/stage-12-exit.md) and [route audit](../analysis/stage-14-exit.md). Hosted determinism, core, Flutter and web also passed on #422.
