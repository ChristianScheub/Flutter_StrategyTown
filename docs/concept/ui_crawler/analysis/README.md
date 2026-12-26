# Prototype behind the concept

Throwaway code that produced the numbers of [ConceptUiCrawler.md](../ConceptUiCrawler.md). It is not the planned
implementation and is not run by CI. It was run on `8bde950` with Flutter 3.50.3.

## Run it

From `flutter_app/`:

```bash
cp -r ../docs/concept/ui_crawler/analysis/prototype crawler_prototype
```

```bash
flutter test crawler_prototype/plan_test.dart
```

```bash
flutter test crawler_prototype/generated --concurrency=4 --coverage
```

Pictures of findings are written to `flutter_app/build/crawler/`. On `8bde950` some runs at the iPhone browser size fail:
the research detail cuts off the line saying why a research is locked (section 21.3 of the concept). Which runs meet it
depends on the seed. `checks.dart` decides which overflows count. Options: `--dart-define=SEED=2`, `STEPS=600`,
`SCALE=1.3`.

The save/load check:

```bash
flutter test crawler_prototype/roundtrip_test.dart
```

Remove `flutter_app/crawler_prototype/` afterwards.

## Reach of a change

From the repository root, after a run with `--coverage` (needs the git history):

```bash
python3 docs/concept/ui_crawler/analysis/reach.py --base origin/main flutter_app/coverage/lcov.info
```

`--merge <merge commit>` looks back at a merged pull request instead.

## Known gaps of the prototype

It calls `Campaign.install()` itself (no `bootstrap()` yet), has no "way out" check and writes no reach summary.
