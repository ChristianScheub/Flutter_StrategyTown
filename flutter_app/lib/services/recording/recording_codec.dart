import 'dart:convert';

import 'package:archive/archive.dart';

/// Packs the text of a recording (many lines of JSON, very repetitive) into a
/// short string for the app's storage: gzip, then base64. A recording of a long
/// game is several MB as text and a twelfth of that packed, which is what keeps
/// it inside the storage of a browser.
class RecordingCodec {
  RecordingCodec._();

  static String encode(String text) => base64Encode(GZipEncoder().encodeBytes(utf8.encode(text)));

  /// The text packed by [encode]; throws if [packed] is not such a string.
  static String decode(String packed) => utf8.decode(GZipDecoder().decodeBytes(base64Decode(packed)));
}
