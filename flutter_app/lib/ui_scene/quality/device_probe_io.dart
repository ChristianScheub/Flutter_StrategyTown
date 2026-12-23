import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show PlatformDispatcher;

import 'device_hints.dart';

/// Android tells its memory in `/proc/meminfo`; elsewhere only the processors and the screen are known.
DeviceHints probeDevice() {
  double? memory;
  if (Platform.isAndroid || Platform.isLinux) {
    try {
      final line = File('/proc/meminfo').readAsLinesSync().firstWhere((l) => l.startsWith('MemTotal:'));
      memory = int.parse(RegExp(r'\d+').firstMatch(line)!.group(0)!) / (1024 * 1024);
    } catch (_) {
      // Unknown.
    }
  }
  double? shortSide;
  final views = PlatformDispatcher.instance.views;
  if (views.isNotEmpty) {
    final size = views.first.physicalSize;
    if (!size.isEmpty) shortSide = math.min(size.width, size.height);
  }
  return DeviceHints(
    memoryGb: memory,
    cores: Platform.numberOfProcessors,
    mobile: Platform.isAndroid || Platform.isIOS,
    screenShortSide: shortSide,
  );
}
