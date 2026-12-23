# Notes for Claude sessions

## CI

- Ignore the Android and iOS build jobs (`apk`, `ipa`) when judging whether a pull request can be merged.
  They take very long, would only block, and do not matter (rule of the repository owner).
  All other checks must be green.
