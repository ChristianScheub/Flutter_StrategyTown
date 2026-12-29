# The table of the missions

`mission_report.dart` plays every mission with three test players (the model solution of `test/support/solutions.dart`,
`blunt` and `idle`) and writes one CSV line per mission and player; its `compare` mode turns two such files into one
Markdown table per chapter. It is the "table for each chapter" of the central AI
([concept](../../../docs/concept/central_ai/ConceptCentralAi.md), section 16). The columns are explained at the top of
the program.

From `packages/game_scenarios`:

```
dart run tool/mission_report.dart --chapters alexander --out /tmp/after.csv
dart run tool/mission_report.dart compare ../../docs/concept/central_ai/analysis/missions_before.csv /tmp/after.csv --out /tmp/table.md
```

- Without `--chapters` or `--missions` all missions are played: about 15 seconds on 4 cores. `--jobs N` sets how many
  missions run at once (default: one per core); each mission has an isolate of its own, so the number changes no result.
- The same code gives the same file apart from the column `ms`, which the comparison ignores.
- The stored state before the rebuild is
  [`missions_before.csv`](../../../docs/concept/central_ai/analysis/missions_before.csv). It holds all missions, so a
  comparison with a file of a few chapters lists the others as "only in the first file".
- The comparison marks with ⚠ and lists on top: a model solution that no longer wins or has fewer stars, an idle player
  that wins, errors of the agent, and wins of the blunt player that moved by more than 2 in a chapter.
- "Units/orders per side" counts the mission's definition at the start; what arrives later through a trigger is not in
  it. Tests changed or deleted (also asked for in section 16) come from the diff of the pull request, not from this tool.
