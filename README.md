# Rivalburg

<img src="docs/store/icons/a1-night-512.png" alt="Rivalburg app icon" width="128">

Language: Dart / Flutter (Android, iOS, web)<br>
[![tests](https://github.com/ChristianScheub/Flutter_StrategyTown/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/ChristianScheub/Flutter_StrategyTown/actions/workflows/tests.yml)

A turn-based strategy game for the phone. Found cities, feed your people, research your way through six eras from
Antiquity to the Digital Age and hold your own against computer rivals: in a campaign with 20 missions, in two Europe
scenarios (today and around 1300), on your own maps or on random maps with up to eight computer players. No ads, no account, playable
without an internet connection.

The package id is `de.scheub.rivalburg`; the repository and the web address keep the working title StrategyTown.

Web version: <https://christianscheub.github.io/Flutter_StrategyTown/>

Deutsche Kurzbeschreibung: Rivalburg ist ein rundenbasiertes Aufbau-Strategiespiel fürs Handy. Gründe Städte,
versorge dein Volk, forsche dich durch sechs Zeitalter und behaupte dich gegen Computergegner, in der Kampagne, in
Europa-Szenarien, auf eigenen oder zufälligen Karten. Die Spieloberfläche gibt es in Deutsch und Englisch.

## Screens

| Your realm | An attack | The front |
|---|---|---|
| <img src="docs/store/screenshots/play/phone/en/1-realm.jpg" alt="The map of a grown realm" width="240"> | <img src="docs/store/screenshots/play/phone/en/2-attack.jpg" alt="Preview of an attack" width="240"> | <img src="docs/store/screenshots/play/phone/en/3-front.jpg" alt="Two armies at a border" width="240"> |

| Research | Diplomacy | Map editor |
|---|---|---|
| <img src="docs/store/screenshots/play/phone/en/4-research.jpg" alt="Research window" width="240"> | <img src="docs/store/screenshots/play/phone/en/5-diplomacy.jpg" alt="Diplomacy window" width="240"> | <img src="docs/store/screenshots/play/phone/en/7-editor.jpg" alt="Shaping an own map" width="240"> |

Store texts, name proposals, icon drafts and all store pictures: [docs/store/](docs/store/README.md).

## Architecture

The rules of the game are pure Dart packages without Flutter; the app and the backend use them.

```mermaid
flowchart TD
    app["flutter_app<br>screens, 3D map, texts, saves"]
    backend["backend_service<br>REST API with Shelf"]
    scenarios["packages/game_scenarios<br>campaign, Europe scenarios"]
    core["packages/game_core<br>rules, commands, computer players"]
    world["packages/game_world<br>terrain, maps"]
    app --> scenarios
    app --> core
    backend --> core
    scenarios --> core
    scenarios --> world
    core --> world
```

- **`packages/game_world`**: the world below the engine (terrain sources, built-in maps).
- **`packages/game_core`**: the engine (models, rules, commands, services, computer players). No Flutter.
- **`packages/game_scenarios`**: the campaign missions and the Europe scenarios.
- **`flutter_app`**: the game on screen. State with Riverpod, the map drawn with `flutter_scene`, texts from
  `assets/i18n/translations.json` ([docs/i18n.md](docs/i18n.md)).
- **`backend_service`**: a REST server around the engine ([README](backend_service/README_BACKEND.md)). The app does
  not need it.
- **`tool/arch`**: the package boundaries as tests ([README](tool/arch/README.md)).

### Units

Unit abilities are interfaces in `game_core`: `BuilderUnit`, `CombatCapable`, `HarvesterUnit` and `SettlerCapable`.
The classes build on `Unit` (`CivilianUnit`, `MilitaryUnit`), and `UnitFactory` creates them. All units, buildings,
technologies and rules are listed in the game's [encyclopedia](docs/encyclopedia.md).

## Getting started

```bash
git clone https://github.com/ChristianScheub/Flutter_StrategyTown.git
cd Flutter_StrategyTown/flutter_app
flutter pub get
flutter run
```

Add `--dart-define=EVENT_LOG=true` for the game's console log (`[EVENT]` and `[AI]` lines; off by default).

The Flutter and Dart versions of CI are in [tool/sdk_versions.env](tool/sdk_versions.env); in a Linux container without
them, `. tool/sdk_env.sh` installs them.

Optional backend:

```bash
cd backend_service
dart pub get
./run_server.sh
```

## Commands

| Command | What it does |
|---|---|
| `tool/check.sh` | every check of CI (`tool/check.sh architecture flutter-app` for some of them) |
| `cd flutter_app && flutter test` | tests of the app |
| `cd packages/game_core && dart test` | tests of the engine |
| `cd flutter_app && flutter build web --release` | web build |
| `cd flutter_app && flutter build appbundle` | Android App Bundle for Google Play |
| `tool/pr_screenshots.sh` | screenshots of the real screens for pull requests |
| `docs/store/screenshots/src/capture.sh` | all store pictures |

## Development guidelines

- Keep code in the module it belongs to; the engine stays free of Flutter.
- Use Riverpod for state management in the app.
- Text the player sees goes into `translations.json`, not into the widget.
- Write tests for new behaviour and update the documentation with significant changes.

## Used packages

| Package | Used for |
|---|---|
| `flutter_riverpod`, `riverpod` | state management |
| `flutter_scene`, `vector_math` | the realistic 3D map |
| `i18next` | translations |
| `shared_preferences`, `path_provider`, `web` | settings and saved games (preferences, files, IndexedDB) |
| `archive` | compression |
| `equatable`, `uuid`, `json_annotation` | models |
| `shelf`, `shelf_router`, `http` | backend and its API |

The licences of the packages are in the app under ⓘ → Open-source licences. 3D models and textures are made for the
game ([tools/models](tools/models/README.md)).
