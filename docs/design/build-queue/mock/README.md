Sources of the design mocks (not part of the app or its tests). To render again: copy the files to
`flutter_app/test/design_tmp/` without the `.txt` ending, then run
`flutter test test/design_tmp/flows_test.dart --dart-define=SCREENSHOT_DIR=../docs/design/build-queue`.
