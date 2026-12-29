# Notes for Claude sessions

## UX approval before code changes

- This game has a UX expert: the cloud session titled "UX-Experte für StrategyTown (Handy-Spiele)", with its guide in
  the Claude Doc "StrategyTown UX-Leitfaden" (rule of the repository owner).
- Ask it before every screen change, and do not change any code before it has agreed. Sessions you start or coordinate
  follow the same rule.
- Ask with `send_message` (pass the title as `session_name` to find its id): what and why, which screens, a sketch or
  screenshot in portrait and landscape, and the new or changed texts. It answers agreed, agreed with conditions or
  rejected.
- No answer is not agreement, and an agreement covers only what was described. The owner has the last word.
- If you cannot reach that session, ask the owner before you change anything.
- The design rules to build by (check sizes, texts, the owner's decisions) are in `docs/design/UX_GUIDE.md`.

## CI

- Before a push run `tool/check.sh`: the checks of CI, one for each job (`tool/check.sh architecture flutter-app` for
  some of them). `determinism` compares what is committed.
- `ci-ok` sums up the test workflow: merge a pull request only when it is green on its head.
- Ignore the Android and iOS build jobs (`apk`, `ipa`) when judging whether a pull request can be merged.
  They take very long, would only block, and do not matter (rule of the repository owner).
  All other checks must be green.
- The determinism check fails when a pull request changes how the AI games run. Set the label `game-change` only when
  the task itself is meant to change the game, and say in the pull request what changes. Never set it just to turn the
  check green.
- The label `mission-change` waives the set of campaign missions only. Set it only when the task itself changes
  missions, and name in the pull request exactly the missions the check lists.

## Texts

- New text the player sees always goes into `flutter_app/assets/i18n/translations.json` (one file for all languages,
  a section per feature, English in the `en` block) and is shown with `context.t('section:key')`, not written into the
  widget. Plurals, names that come from the engine and how to add a language: `docs/i18n.md`.
- Two tests watch this: `tool/arch/test/ui_texts_test.dart` (text written into the code) and
  `flutter_app/test/l10n/pseudo_screens_test.dart` (the main screens and windows in a made-up, longer language: unmarked
  words, overflows, cut texts, broken words). A new screen or window is added to the second. Their lists of what is known only shrink: translate the
  text or give it room instead of adding to them.
