# Stage 14 local evidence

Integrated base `a3335316` includes the stage 7 factory fix, stage 8 strategic missiles and stage 13 aircraft. Local Dart was 3.14.0. All 155 focused tests passed. The run covers modernisation, reach audit, partisan capture, era counts, unit specs, research priority, roster, mastery, technology effects, conventional strikes, counter table, stealth attacks and scenario fit.

## Balance

`tool/counter_matrix.dart --pass all --new mainBattleTank,samLauncher` passed (a), (b) and (c), including reach at both strides. Defence 20 made the main battle tank beat 32 of 32 land peers with at least the margin of the test. Defence 14 still beat 25 of 32. Defence 13 beat 19 of 32 and retains the original attack of 36 and health of 240. The SAM launcher passed with no wins over land peers at the gate's margin. It can engage a concealed aircraft only after a detector finds it.

## Stride

The benchmark save comes from `tool/ai_duel.dart --players 4 --seed 7 --turns 30 --levels medium --start-era 6 --tech exoskeletons --save-at 30 --save <file>`. Both comparison variants use the same save. The off variant strips the completed technology from every player's research when loading.

| Fixed calls | Reach searches | Reach nodes | Nodes per reach |
| --- | ---: | ---: | ---: |
| Stride 2 | 34 | 2,391 | 70.324 |
| Stride 1 | 34 | 718 | 21.118 |

Both variants issued 276 queries and 100 accepted moves and drew zero IDs. The 3.33× ratio is below the 4.5× cap. The open-field test checks exactly 181 and 685 nodes for the same light tank. Five ten-round benchmark runs per variant recorded median round-end totals of 536 ms with stride and 705 ms without, advisory only. The comparison on `calls-mid` and `calls-late` against `a3335316` matched all counters, result fields and final checksums.

## Event schedule

The rogue-AI test exercises 200 scheduled starts over four seeds. Both eligible and ineligible players have data centres, and only the player with AI research receives the effect. A separate base comparison found 3,686 identical schedule entries across 200 seeds through round 59.

## Outstanding verification

Dart parsed the touched Flutter sources and the overlay widget test. Automatic approval rejected the Flutter offline dependency-resolution command because it could modify dependencies and generated project files. There is no local Flutter test, platform build or rendered verification. The tactical source audit covers direct route cuts and distance comparisons. Full per-caller fixtures, the whole-turn AI and border prompt examples, golden and replay determinism runs, tournaments and hosted CI remain open.
