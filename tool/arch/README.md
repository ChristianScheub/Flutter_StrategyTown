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
| package boundaries | `game_world` <- `game_core` <- `game_scenarios` and `game_ai` (each may use those before it, the last two not each other), the backend uses `game_core` and `game_ai`; no import of a new external package in the `lib/` of the game packages; no `src/` of another package; scenarios do not import each other. Direction and `src/` are checked in `lib/` and `bin/`, not in tests and tools |
| engine | `models`, `rules` and `commands` import nothing from the layers above, the scenario kit not the services; no Riverpod below `services`; no `DateTime.now`/`timestamp`, `HashMap` or `HashSet`, and no `Timer`, `Future.delayed`, `Stream.periodic` or `.timeout()` below `services` |
| computer players | inside `game_ai/lib/src` the folder is the layer and a file imports none above it, there is no import cycle and no file outside the folders; the list of imports between topics of `modules/` only shrinks and `orders/` imports no module; of the engine only `ai_support.dart` and no Riverpod (but for `learning/`); no command and no state past the session; every static variable that can be assigned again is named |
| the app | only the start-up, the two autopilots and `services/computer_players.dart` import `game_ai` (in the backend only `bin/`); the services of the app import no screen, but for the listed imports |
| nothing unseen | a new package under `packages/`, a new folder in `game_core/lib/src` or a new library in the `lib/` of a game package fails until the tables name it |
| CI | `ci-ok` needs every job of `tests.yml`, so none can fail without holding up a merge; `tool/check.sh` has every job and command of it |
| texts | no new text is written into the code of the app (`lib/ui_texts.dart`; `docs/i18n.md`) |

The tables at the top of `lib/rules.dart` and `lib/repo.dart` are the architecture. A red test is fixed in the code; a
table is changed only when the architecture is meant to change.

**Not covered yet:** `rules` importing `commands`,
`Stopwatch`, an unseeded `Random()` (`models/game_rng.dart` has some on purpose, `commands/game_recorder.dart` one of its
own), unused entries in the `pubspec.yaml` files, and the layers inside `flutter_app`.
