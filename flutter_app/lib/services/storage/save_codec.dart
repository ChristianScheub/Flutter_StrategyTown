import '../recording/recording_codec.dart';

/// How a saved game is kept: packed (gzip, then base64) behind a mark, so that saves made
/// before the packing, which are plain JSON, still load.
class SaveCodec {
  SaveCodec._();

  static const String mark = 'gz1:';

  static bool isPacked(String stored) => stored.startsWith(mark);

  static String pack(String text) => '$mark${RecordingCodec.encode(text)}';

  /// The text of a stored value, packed or not; throws if a packed one is broken.
  static String unpack(String stored) => isPacked(stored) ? RecordingCodec.decode(stored.substring(mark.length)) : stored;
}
