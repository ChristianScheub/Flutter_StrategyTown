import 'os_version_io.dart' if (dart.library.js_interop) 'os_version_web.dart' as platform;

/// What the operating system says of its version; empty in a browser.
String get osVersion => platform.osVersion;
