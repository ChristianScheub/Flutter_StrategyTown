/// Reads the [DeviceHints] of the platform the app runs on.
library;

export 'device_probe_io.dart' if (dart.library.js_interop) 'device_probe_web.dart';
