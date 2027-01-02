# Sweep: every listed guard gets `garrison` (a picture of work, never merged)

`lib/src/campaign/sweep.dart` turns each `Stand` of an enemy side into a garrison when `GARRISON=1`.
Crude posts: the box of the group and the forts within 4 tiles; leash = the player's longest range - 1, 1 at walls,
2 for ships. The model plays were written against still guards.

    cd packages/game_scenarios
    dart compile exe tool/garrison_sweep/run.dart -o /tmp/sweep
    GARRISON=0 /tmp/sweep > tool/garrison_sweep/before.txt
    GARRISON=1 /tmp/sweep > tool/garrison_sweep/after.txt
    python3 tool/garrison_sweep/table.py > tool/garrison_sweep/table.txt

Columns of the table: model, sensible, charge (Medium), sensible on Very easy and Hard, silent hits. `a > b` is
before > after.
