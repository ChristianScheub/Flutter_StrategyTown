import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

import 'device_hints.dart';

/// Asks a throwaway WebGL2 context and the navigator.
DeviceHints probeDevice() {
  final navigator = web.window.navigator;
  final agent = navigator.userAgent;
  final memory = (navigator as JSObject).getProperty<JSAny?>('deviceMemory'.toJS);
  final cores = navigator.hardwareConcurrency;
  // An iPad says it is a Mac, but has a touch screen.
  final mobile = RegExp('Android|iPhone|iPad|iPod|Mobi').hasMatch(agent) || (agent.contains('Macintosh') && navigator.maxTouchPoints > 1);
  final ratio = web.window.devicePixelRatio;
  final shortSide = math.min(web.window.screen.width, web.window.screen.height) * ratio;

  var webgl2 = false, floatTargets = false;
  int? maxTexture;
  String? renderer;
  try {
    final canvas = web.HTMLCanvasElement()
      ..width = 1
      ..height = 1;
    final gl = canvas.getContext('webgl2') as web.WebGL2RenderingContext?;
    if (gl != null) {
      webgl2 = true;
      floatTargets = gl.getExtension('EXT_color_buffer_float') != null;
      final size = gl.getParameter(web.WebGL2RenderingContext.MAX_TEXTURE_SIZE);
      if (size.isA<JSNumber>()) maxTexture = (size as JSNumber).toDartInt;
      final info = gl.getExtension('WEBGL_debug_renderer_info');
      // UNMASKED_RENDERER_WEBGL, else the (often generic) RENDERER.
      final name = gl.getParameter(info != null ? 0x9246 : web.WebGL2RenderingContext.RENDERER);
      if (name.isA<JSString>()) renderer = (name as JSString).toDart;
      // A page only gets a few contexts: give this one back at once.
      final lose = gl.getExtension('WEBGL_lose_context');
      lose?.callMethod<JSAny?>('loseContext'.toJS);
    }
  } catch (_) {
    // A context that cannot be asked is judged by the engine itself.
    webgl2 = floatTargets = true;
  }
  return DeviceHints(
    webgl2: webgl2,
    floatTargets: floatTargets,
    maxTextureSize: maxTexture,
    renderer: renderer,
    memoryGb: memory != null && memory.isA<JSNumber>() ? (memory as JSNumber).toDartDouble : null,
    cores: cores > 0 ? cores : null,
    mobile: mobile,
    screenShortSide: shortSide > 0 ? shortSide.toDouble() : null,
  );
}
