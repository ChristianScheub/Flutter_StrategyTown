import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:web/web.dart' as web;

import '../recording/recording_codec.dart';

/// Characters handed to the compressor, and bytes turned into base64 (a multiple of 3), at a time.
const _textPiece = 1 << 17, _bytePiece = 3 << 15;

/// How long is worked before the screen gets a turn.
const _slice = Duration(milliseconds: 8);

/// A browser has no other isolate: the browser's `CompressionStream` packs, fed piece by piece. A browser without it
/// packs in one go.
Future<String> packTexts(List<String> texts) async {
  try {
    return await _packInPieces(texts);
  } catch (e) {
    debugPrint('Packing without the browser\'s compressor: $e');
    return RecordingCodec.encode(texts.join());
  }
}

Future<String> _packInPieces(List<String> texts) async {
  final worked = Stopwatch()..start();
  Future<void> pause() async {
    // A page nobody looks at may be closed at any moment, and its timers are slowed: no pauses there.
    if (worked.elapsed < _slice || web.document.visibilityState == 'hidden') return;
    await Future<void>.delayed(Duration.zero);
    worked.reset();
  }

  final compressor = web.CompressionStream('gzip');
  final writer = compressor.writable.getWriter();
  // Read from the start: the compressor takes no more while what it gave is not taken.
  // (should the compressor fail, the writing below says so first)
  final packed = web.Response(compressor.readable).arrayBuffer().toDart..ignore();
  for (final text in texts) {
    var from = 0;
    while (from < text.length) {
      var to = min(from + _textPiece, text.length);
      // Not between the two halves of one character.
      if (to < text.length && (text.codeUnitAt(to - 1) & 0xfc00) == 0xd800) to--;
      await writer.write(utf8.encode(text.substring(from, to)).toJS).toDart;
      from = to;
      await pause();
    }
  }
  await writer.close().toDart;
  final bytes = (await packed).toDart.asUint8List();

  final out = StringBuffer();
  for (var from = 0; from < bytes.length; from += _bytePiece) {
    out.write(base64Encode(Uint8List.sublistView(bytes, from, min(from + _bytePiece, bytes.length))));
    await pause();
  }
  return out.toString();
}
