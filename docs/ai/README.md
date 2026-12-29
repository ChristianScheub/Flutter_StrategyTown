# Computer players: working notes

Short, factual notes for anyone who works on the rule-based computer players. Read these before
starting a measurement or an idea; most cheap ideas have already been tried.

| File | What is in it |
|---|---|
| [measuring.md](measuring.md) | tools, flags, statistics, the measurement protocol and its traps |
| [findings.md](findings.md) | what was merged and what was measured and dropped, with numbers |
| [mechanics.md](mechanics.md) | which mechanics every level really uses, counted in played games |
| [levels-and-styles.md](levels-and-styles.md) | the level ladder, the six styles, how they map to the menu |
| [counter-picker.md](counter-picker.md) | what the computer players train against what they see: the counter table, `CounterPicker`, `matchupPower`, the levels |
| [covert-module.md](covert-module.md) | what the computer players do with stealth units and detectors: the covert move at `advanced`, the destroyer wish and the research wishes from `basic` |
| [open-questions.md](open-questions.md) | known issues and ideas not yet tried |
| [log-combat.md](log-combat.md), [log-research.md](log-research.md) | running logs of the combat and research levers: lever, test, result, decision |
| [../ai_levels.md](../ai_levels.md) | every level switch of `ai_levels.dart`: what it does and its value per level |

## Rules of the project

- The judge is the hard facts at round 1000: wins, players knocked out, cities held. Fog of war is
  the favourite mode and weighs most; a change must not get worse with fog.
- One brain for all levels. Levels differ only by the dials in `ai_levels.dart`. A fix or an
  improvement applies to every level and is on directly, not behind a trial switch.
- Do not change the economy formulas. Do not touch `packages/game_ai/lib/src/agents/network/`, `packages/game_ai/lib/src/learning/`, `tool/train_es.dart`,
  `tool/saves/*` or the training watchdog. The interface of the network stays as it is.
- Winners are merged when CI (`dart test` in `packages/game_core`) is green. The app tests
  (`flutter test`) are not part of CI on purpose. After a merge a confirmation run may follow; revert
  if it is clearly worse (|z| > 2.5).
- Commit messages, code, comments and PR text describe the change only.
