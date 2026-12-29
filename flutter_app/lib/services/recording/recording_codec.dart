import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb;

import '../storage/pack.dart';

/// A stored recording as it was loaded, not yet checked to read whole. Whoever packs it checks it first (see
/// [RecordingCodec.whole]).
class UncheckedRecording {
  const UncheckedRecording(this.bytes);

  final Uint8List bytes;
}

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

  /// The text packed in [bytes] if all of it can be read (every member with its checksum and length), else null.
  /// [expand] gives the readable beginning of damaged bytes without a word, and what is packed behind them is lost.
  static String? whole(Uint8List bytes) {
    try {
      return utf8.decode(const GZipDecoder().decodeBytes(bytes, verify: true, throwOnError: true));
    } on OutOfMemoryError {
      rethrow; // says nothing about the bytes
    } catch (_) {
      return null;
    }
  }

  /// What can still be read of bytes that are not [whole], every line ended; empty if nothing can.
  static String salvage(Uint8List bytes) {
    try {
      return [for (final line in expand(bytes).split('\n')) if (line.isNotEmpty) '$line\n'].join();
    } on OutOfMemoryError {
      rethrow;
    } catch (_) {
      return '';
    }
  }

  /// The text made of [chunks] (each a `String`, what [compress] made of one, or an [UncheckedRecording]) packed like [encode], off the main
  /// isolate; [decode] reads it back and the whole text is never put together on the main isolate. What is packed
  /// already is taken as it is: gzip reads several packed stretches (members) one after the other as one text, and
  /// packing a late game's recording again on every save took over a second and as much memory as its text. Without
  /// a packed chunk (as in a browser) the string is that of [encode].
  static Future<String> encodeChunksInBackground(List<Object> chunks) =>
      // A browser packs nothing while the game runs: its chunks are texts.
      kIsWeb && chunks.every((c) => c is String) ? packTexts(chunks.cast<String>()) : compute(_encodeChunks, chunks);

  static String _encodeChunks(List<Object> chunks) {
    final bytes = BytesBuilder(copy: false);
    final plain = BytesBuilder(copy: false);
    void packPlain() {
      // Never an empty member: the decoder of dart:io stops reading behind one.
      if (plain.isNotEmpty) bytes.add(GZipEncoder().encodeBytes(plain.takeBytes()));
    }

    for (var chunk in chunks) {
      if (chunk is UncheckedRecording) {
        chunk = whole(chunk.bytes) != null ? chunk.bytes : salvage(chunk.bytes);
      }
      if (chunk is Uint8List) {
        packPlain();
        bytes.add(chunk);
      } else {
        plain.add(utf8.encode(chunk as String));
      }
    }
    packPlain();
    if (bytes.isEmpty) return encode('');
    return base64Encode(bytes.takeBytes());
  }

  /// The text packed by [encode]; throws if [packed] is not such a string.
  static String decode(String packed) => utf8.decode(GZipDecoder().decodeBytes(base64Decode(packed)));
}
