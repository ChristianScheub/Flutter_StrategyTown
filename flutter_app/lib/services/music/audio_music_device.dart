import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'music_device.dart';

/// The real device: the audioplayers package, and the app's own channel for what that does not tell.
class AudioMusicDevice implements MusicDevice {
  AudioMusicDevice() {
    // One folder for every start of the app, so the copies of the songs do not pile up.
    AudioCache.instance = AudioCache(cacheId: 'music');
  }

  static const _channel = MethodChannel('rivalburg/music');

  Future<void>? _ready;

  /// Music beside everything else: it takes no audio focus from the player's apps, and on iOS the mute switch silences it.
  /// Set before the first player; tried again if it fails.
  Future<void> _setUp() => _ready ??= _setContext().catchError((Object e) {
        _ready = null;
        throw e;
      });

  Future<void> _setContext() async {
    if (kIsWeb) return;
    await AudioPlayer.global.setAudioContext(AudioContext(
      android: const AudioContextAndroid(
          contentType: AndroidContentType.music, usageType: AndroidUsageType.game, audioFocus: AndroidAudioFocus.none),
      iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
    ));
  }

  @override
  MusicVoice voice() => _AudioVoice(_setUp(), preload);

  /// The songs that are being fetched: asked again meanwhile, one download answers all.
  final Map<String, Future<void>> _fetching = {};

  @override
  Future<void> preload(String asset) => _fetching[asset] ??= AudioCache.instance.load(asset).then((_) {}).whenComplete(() {
        _fetching.remove(asset);
      });

  @override
  Future<bool> mustStaySilent({required bool playing}) async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('mustStaySilent', {'playing': playing}) ?? false;
    } on MissingPluginException {
      return false;
    }
  }
}

class _AudioVoice implements MusicVoice {
  _AudioVoice(this._ready, this._fetch) {
    _ready.ignore();
  }

  final Future<void> _ready;
  final Future<void> Function(String asset) _fetch;

  /// Made only once the settings are through: on Android a player keeps what was set when it was made.
  AudioPlayer? _player;
  bool _stopped = false;

  @override
  Future<void> play(String asset, double volume) async {
    await _ready;
    if (_stopped) return;
    // Nothing shows the position: without this the player asks for a new frame all the time while it plays.
    final player = _player = AudioPlayer()..positionUpdater = null;
    await _fetch(asset);
    await player.setReleaseMode(ReleaseMode.stop);
    await player.play(AssetSource(asset), volume: volume);
  }

  @override
  Future<void> setVolume(double volume) async => _player?.setVolume(volume);
  @override
  Future<void> pause() async => _player?.pause();
  @override
  Future<void> resume() async => _player?.resume();

  @override
  Future<void> stop() async {
    _stopped = true;
    await _player?.dispose();
  }

  @override
  Future<Duration?> remaining() async {
    final player = _player;
    if (player == null) return null;
    // A song that has run out counts as nothing left.
    if (player.state == PlayerState.completed) return Duration.zero;
    final length = await player.getDuration(), at = await player.getCurrentPosition();
    return length == null || at == null || length == Duration.zero ? null : length - at;
  }
}
