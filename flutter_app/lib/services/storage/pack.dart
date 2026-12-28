import 'pack_io.dart' if (dart.library.js_interop) 'pack_web.dart' as platform;

/// [texts], one after the other, as gzip then base64 (what `RecordingCodec.decode` reads), without holding up the
/// screen: on another isolate, or with the browser's own compressor, which gives the screen its turns.
Future<String> packTexts(List<String> texts) => platform.packTexts(texts);
