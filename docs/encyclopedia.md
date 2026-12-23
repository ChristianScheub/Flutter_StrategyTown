# Encyclopedia

The in-game reference for units, buildings, research, scenarios and rules, with start pages on how to begin. It reads
the game's own tables, so most of it follows a change of the game by itself; the words are in
`flutter_app/assets/i18n/translations.json` ([i18n.md](i18n.md)).

## Where it opens

| From                                | Opens on        |
|-------------------------------------|-----------------|
| More > Help > Encyclopedia          | Units           |
| More > Help > How to play           | the start pages |
| Start screen > How to play          | the start pages |

Both "How to play" entries replace the former popup. Without a running game nothing is marked as locked. Inside a game
a start page also leads to the "first steps" list.

On a phone the list leads to a page and back; from 840 px of window width the list stands beside the page. The search
goes through every tab.

## Where the code is

| Path                                                   | What                                                        |
|--------------------------------------------------------|-------------------------------------------------------------|
| `flutter_app/lib/ui3d/codex/codex_window.dart`         | the window: tabs, search, list, navigation                  |
| `flutter_app/lib/ui3d/codex/codex_section.dart`        | the contract of a tab (`CodexSection`, `CodexEntry`, `CodexRef`) |
| `flutter_app/lib/ui3d/codex/sections/`                 | one file per tab and its pages                              |
| `flutter_app/lib/ui3d/codex/codex_strings.dart`        | the words shared by several pages                           |
| `packages/game_core/lib/src/models/codex/`             | what the pages say in numbers, read from the rules; no UI   |
| `packages/game_core/lib/src/scenario/codex_scenarios.dart` | the sides of a scenario (the engine must not import scenarios) |

The pages show no number of their own: take it from a spec or a rule. The rules are only read here, never changed.

## What happens when the game grows

Entries come from `UnitCatalog.units`, `BuildingType.values`, `TechTree.standard`, `ScenarioCatalog.all` and
`RuleArticle.values`. Pictures are the game's own model icons.

| New                  | Appears by itself                                                          | To write by hand |
|----------------------|----------------------------------------------------------------------------|------------------|
| Unit                 | entry, values, price, matchups, upgrade line, links, picture               | `textKey` in its spec; `unit.<textKey>` with `name`, `name_plural`, `description` |
| Building             | entry, cost, levels, trained units, needed research, picture               | `textKey` in its spec; `building.<textKey>` with `name`, `name_plural`, `description` |
| Technology           | entry, era, cost, duration, what it needs and leads to, unlocks            | `tech.<id>` with `name`, `description` |
| Scenario             | entry, map with the starting cities, sides, alliances and wars             | `scenario.<id>` with `title`, `blurb`, `group`, and the names of its factions |
| Resource             | prices that use it                                                         | `resource.<name>.name` |

A few facts are asked for by type and need a line when something new has them:

- A **unit ability** that no spec field describes (founds a city, lays or clears mines, steals technology, builds dams):
  `UnitProfile._notes` in `models/codex/units.dart`.
- A new **building that trains units**: `UnitProfile._trainingBuildings`, same file.
- Which **unit builds a building**, when it is not the architect: `CodexBuildings.builderOf` in
  `models/codex/places.dart`. The same file says where a building may stand (`siteOf`).

### A rules article

1. A value in `enum RuleArticle` and its numbers and links in `RuleCodex` (`models/codex/rules.dart`).
2. Icon, title and blocks in `sections/rules_articles.dart`.
3. Its sentences under `codexRules.<id>` in the translations file, with placeholders for every number.

A number that a rule writes as a literal is held once in `rules.dart`, and `codex_rules_test.dart` checks it against the
rule.

### A start page

The pages and their cards are `_pages` and `startSteps` in `sections/start_section.dart`; the words are
`codexStart.<page>.<card>.title` and `.text`.

## What the tests catch

| Test                                        | Fails when                                                       |
|---------------------------------------------|------------------------------------------------------------------|
| `flutter_app/test/l10n/game_names_test.dart` | a unit, building, resource or technology lacks its words        |
| `flutter_app/test/l10n/app_texts_test.dart`  | a scenario or faction lacks its words                           |
| `flutter_app/test/ui3d/codex*_test.dart`     | a page does not fit a phone or a desktop, or a key or placeholder is left open |
| `packages/game_core/test/codex_*_test.dart`  | a unit has no trainer or price, or a number in an article no longer matches the rule |

## Pictures

The screenshot tests draw the window at desktop and phone size. They are skipped unless asked for:

```bash
cd flutter_app
flutter test --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/tmp/codex-shots \
  test/screenshots/codex_screenshots_test.dart test/screenshots/codex_places_screenshots_test.dart
```

Without `SCREENSHOT_DIR` they overwrite `docs/pr-screenshots/`. The fonts are loaded from the path in
`test/screenshots/shot_tools.dart` (`_fontDir`); adjust it where Flutter is installed elsewhere.
