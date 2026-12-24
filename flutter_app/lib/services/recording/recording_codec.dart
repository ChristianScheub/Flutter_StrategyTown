import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute;

/// Packs the text of a recording (many lines of JSON, very repetitive) into a
/// short string for the app's storage: gzip, then base64. A recording of a long
/// game is several MB as text and a twelfth of that packed, which is what keeps
/// it inside the storage of a browser.
class RecordingCodec {
  RecordingCodec._();

  static String encode(String text) => base64Encode(GZipEncoder().encodeBytes(utf8.encode(text)));

  /// [encode] off the main isolate (in a browser, where there is none, on it): the same string.
  static Future<String> encodeInBackground(String text) => compute(encode, text);

  /// [text] as gzip bytes, to keep a stretch of a running recording in little memory (see [expand]).
  static Uint8List compress(String text) => GZipEncoder().encodeBytes(utf8.encode(text));

  /// The text packed by [compress].
  static String expand(Uint8List bytes) => utf8.decode(GZipDecoder().decodeBytes(bytes));

  /// [encode] of the text made of [chunks] (each a `String` or what [compress] made of one), off the main isolate:
  /// the same string as for the whole text, which is never put together on the main isolate.
  static Future<String> encodeChunksInBackground(List<Object> chunks) => compute(_encodeChunks, chunks);

  static String _encodeChunks(List<Object> chunks) {
    final bytes = BytesBuilder(copy: false);
    for (final chunk in chunks) {
      bytes.add(chunk is Uint8List ? GZipDecoder().decodeBytes(chunk) : utf8.encode(chunk as String));
    }
    return base64Encode(GZipEncoder().encodeBytes(bytes.takeBytes()));
  }

  /// The text packed by [encode]; throws if [packed] is not such a string.
  static String decode(String packed) => utf8.decode(GZipDecoder().decodeBytes(base64Decode(packed)));
}
