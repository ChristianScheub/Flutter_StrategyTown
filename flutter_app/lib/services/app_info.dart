import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show appBuildName, appBuildNumber;

/// The version of this build: `--build-name`, else the one of pubspec.yaml (test/about/about_window_test.dart holds
/// the fallback to it).
const appVersion = appBuildName ?? '1.0.0';

/// A build number to use in place of the build's own (a test has none).
@visibleForTesting
String? debugBuildNumber;

/// The build number the workflows pass with `--build-number`; null for a build without one (on a developer's machine).
String? get buildNumber => debugBuildNumber ?? appBuildNumber;
