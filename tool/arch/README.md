# Architecture checks

The rules of the pure Dart packages (`packages/*`, `backend_service`), and a few about the whole repository, as tests. CI runs them in the job `architecture`
of `.github/workflows/tests.yml`.

```bash
cd tool/arch
dart pub get
dart test
```

| Rule | What it keeps |
|---|---|
| pure Dart | no Flutter; platform libraries (`dart:io` and the like) only in the named files of the game packages; no public barrel leads to code a browser cannot run; the barrels compile to JavaScript |
| package boundaries | `game_world` <- `game_core` <- `game_scenarios` (each may use those before it), the backend uses `game_core`; no import of a new external package in the `lib/` of the game packages; no `src/` of another package; scenarios do not import each other. Direction and `src/` are checked in `lib/` and `bin/`, not in tests and tools |
| engine | `models`, `rules` and `commands` import nothing from the layers above, the scenario kit not the services; outside `agents/` only `default_players.dart` and the barrels import the computer players; no Riverpod below `services` and `agents`; no `DateTime.now`/`timestamp`, `HashMap` or `HashSet`, and no `Timer`, `Future.delayed`, `Stream.periodic` or `.timeout()` below `services` |
| computer players | inside `game_core/lib/src/agents` every file has a layer and imports none above it (`orders` and `empire` not each other either), there is no import cycle, and every static variable that can be assigned again is named |
| nothing unseen | a new package under `packages/`, a new folder in `game_core/lib/src` or a new library in the `lib/` of a game package fails until the tables name it |
| CI | `ci-ok` needs every job of `tests.yml`, so none can fail without holding up a merge; `tool/check.sh` has every job and command of it |
| texts | no new text is written into the code of the app (`lib/ui_texts.dart`; `docs/i18n.md`) |

The tables at the top of `lib/rules.dart` and `lib/repo.dart` are the architecture. A red test is fixed in the code; a
table is changed only when the architecture is meant to change.

**Not covered yet:** `rules` importing `commands`,
`Stopwatch`, an unseeded `Random()` (`models/game_rng.dart` has some on purpose, `commands/game_recorder.dart` one of its
own), unused entries in the `pubspec.yaml` files, and the layers inside `flutter_app`.
