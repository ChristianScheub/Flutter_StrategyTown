# Notes for Claude sessions

## CI

- Ignore the Android and iOS build jobs (`apk`, `ipa`) when judging whether a pull request can be merged.
  They take very long, would only block, and do not matter (rule of the repository owner).
  All other checks must be green.

## Texts

- New text the player sees always goes into `flutter_app/assets/i18n/translations.json` (one file for all languages,
  a section per feature, English in the `en` block) and is shown with `context.t('section:key')`, not written into the
  widget. Plurals, names that come from the engine and how to add a language: `docs/i18n.md`.
