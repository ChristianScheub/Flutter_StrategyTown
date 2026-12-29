import 'package:flutter/foundation.dart' show compute;

import '../recording/recording_codec.dart';

Future<String> packTexts(List<String> texts) => compute(_pack, texts);

String _pack(List<String> texts) => RecordingCodec.encode(texts.length == 1 ? texts.single : texts.join());
