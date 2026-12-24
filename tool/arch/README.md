# Architecture checks

The rules of the pure Dart packages (`packages/*`, `backend_service`) as tests. CI runs them in the job `architecture`
of `.github/workflows/tests.yml`.

```bash
cd tool/arch
dart pub get
dart test
```

| Rule | What it keeps |
|---|---|
| pure Dart | no Flutter; platform libraries (`dart:io` and the like) only in the named files; no public barrel leads to code a browser cannot run; the barrels compile to JavaScript |
| package boundaries | `game_world` <- `game_core` <- `game_scenarios` (each may use those before it), the backend uses `game_core`; no new external dependency in the game packages; no `src/` of another package; scenarios do not import each other |
| engine | no upward imports between `models`, `rules`, `commands` and the layers above (the directions that are clean today); no Riverpod below `services` and `agents`; no wall clock, `HashMap` or `HashSet`, and no timer or delay below `services` |

The tables at the top of `lib/rules.dart` are the architecture. A red test is fixed in the code; a table is changed only
when the architecture is meant to change.

**Not covered yet**, because the code does not hold them today: `models`/`rules`/`commands` importing `services` (and
`rules` importing `agents` and `commands`), an unseeded `Random()` in `commands/game_recorder.dart`, and the layers
inside `flutter_app`.
