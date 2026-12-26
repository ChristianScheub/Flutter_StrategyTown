/// One stream of music; two of them make a crossfade.
abstract interface class MusicVoice {
  Future<void> play(String asset, double volume);
  Future<void> setVolume(double volume);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();

  /// How much of the song is still to come; null while the device does not know.
  Future<Duration?> remaining();
}

/// What the music needs of the phone.
abstract interface class MusicDevice {
  MusicVoice voice();

  /// Fetches a song that is wanted soon.
  Future<void> preload(String asset);

  /// The phone is on silent, or (asked while the game plays nothing) the player's own music or podcast is running.
  Future<bool> mustStaySilent({required bool playing});
}

/// A device without sound: what the app has until an entry point gives it a real one.
class SilentMusicDevice implements MusicDevice {
  const SilentMusicDevice();

  @override
  MusicVoice voice() => const _SilentVoice();

  @override
  Future<void> preload(String asset) async {}

  @override
  Future<bool> mustStaySilent({required bool playing}) async => true;
}

class _SilentVoice implements MusicVoice {
  const _SilentVoice();

  @override
  Future<void> play(String asset, double volume) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<Duration?> remaining() async => null;
}
