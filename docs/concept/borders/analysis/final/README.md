# Numbers of the end of the border work (2026-12-20)

The head of PR 10 (commit `6b7064ba`, merged as #286) measured with `analysis/measure.sh` (60 games a set, the same seeds as the baseline),
and compared with the baseline of PR 0 (`../baseline`) by `analysis/compare.py` (the output is `compare_vs_baseline.txt`; the numbers after
"+-" are one standard error, a gap is flagged above two). Later pull requests (the map layer, the passage offer in the crossing question)
change no rule and no computer player. `border_incidents.txt` is the output of `packages/game_core/tool/border_incidents.dart` with its
defaults. The determinism lines differ from the baseline by design (the rule PRs); two runs of the head gave equal lines.
