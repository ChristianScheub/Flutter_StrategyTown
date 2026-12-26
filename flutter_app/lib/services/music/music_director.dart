import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings_service.dart';
import 'music_device.dart';
import 'music_tracks.dart';

/// The one director of the app's music. Silent until an entry point gives it a device with sound.
final musicDeviceProvider = Provider<MusicDevice>((ref) => const SilentMusicDevice());

final musicProvider = ChangeNotifierProvider<MusicDirector>((ref) => MusicDirector(ref.watch(musicDeviceProvider)));

class _Playing {
  _Playing(this.voice, this.scene, this.song);

  final MusicVoice voice;
  final MusicScene scene;
  final String song;

  /// How far it is faded in, 0 to 1, and whether it is on its way out.
  double level = 0;
  bool leaving = false;
}

/// Decides which song sounds, and fades from one into the next. Time is given to it ([tick]).
class MusicDirector extends ChangeNotifier {
  MusicDirector(this.device);

  final MusicDevice device;

  /// How long one song takes to give way to the next.
  static const fade = Duration(milliseconds: 2500);

  /// The next song starts this long before the end of one: its fade and the silence the files end with.
  static const lead = Duration(milliseconds: 4500);

  /// How often the phone is asked whether the music must stay silent.
  static const _askEvery = Duration(seconds: 2);

  static const defaultVolume = 0.6;

  bool _enabled = true;
  double _volume = defaultVolume;
  bool get enabled => _enabled;
  double get volume => _volume;

  /// A browser lets no sound start before the player has touched the page.
  bool _unlocked = !kIsWeb;
  bool _foreground = true;
  bool _silent = false;
  bool _paused = false;
  Duration _sinceAsked = _askEvery;

  final List<_Playing> _playing = [];
  int _calm = 0;

  /// The games on screen, the last entered one counts: true where it is a great battle.
  final Map<Object, bool> _games = {};

  MusicScene get scene {
    if (_games.isEmpty) return MusicScene.menu;
    return _games.values.last ? MusicScene.battle : MusicScene.calm;
  }

  /// The songs that sound now with how far each is faded in (for tests).
  List<(String, double)> get sounding => [for (final p in _playing) (p.song, p.level)];

  Future<void> load() async {
    final (enabled, volume) = await SettingsService.loadMusic();
    _enabled = enabled ?? true;
    _volume = volume ?? defaultVolume;
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    notifyListeners();
    // Switching off is heard at once; switching on asks the phone anew.
    if (!value) {
      await _stopAll();
    } else {
      _sinceAsked = _askEvery;
    }
    await SettingsService.saveMusicEnabled(value);
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    notifyListeners();
    for (final p in _playing) {
      await p.voice.setVolume(p.level * _volume);
    }
  }

  Future<void> saveVolume() => SettingsService.saveMusicVolume(_volume);

  void enterGame(Object game, {required bool battle}) => _games[game] = battle;

  /// The game [game] shows now is (not) a great battle.
  void updateGame(Object game, {required bool battle}) {
    if (_games.containsKey(game)) _games[game] = battle;
  }

  void leaveGame(Object game) => _games.remove(game);

  void unlock() => _unlocked = true;

  Future<void> setForeground(bool value) async {
    if (_foreground == value) return;
    _foreground = value;
    if (!value) {
      _paused = true;
      for (final p in _playing) {
        await p.voice.pause();
      }
    } else {
      // Back from elsewhere, the player's own music may run now.
      _paused = false;
      await _stopAll();
      _sinceAsked = _askEvery;
    }
  }

  bool _busy = false;

  /// Moves the music on by [step].
  Future<void> tick(Duration step) async {
    if (_busy) return;
    _busy = true;
    try {
      await _tick(step);
    } catch (e) {
      // A device that cannot play must not break the game; the next tick tries again.
      debugPrint('music: $e');
      await _stopAll();
    } finally {
      _busy = false;
    }
  }

  Future<void> _tick(Duration step) async {
    if (!_enabled || !_unlocked || !_foreground || _paused) return;
    _sinceAsked += step;
    if (_sinceAsked >= _askEvery) {
      _sinceAsked = Duration.zero;
      _silent = await device.mustStaySilent(playing: _playing.isNotEmpty);
      if (_silent) await _stopAll();
    }
    if (_silent) return;

    final current = _playing.where((p) => !p.leaving).firstOrNull;
    if (current == null || current.scene != scene) {
      current?.leaving = true;
      await _start();
    } else {
      final left = await current.voice.remaining();
      if (left != null && left <= lead) {
        current.leaving = true;
        if (current.scene == MusicScene.calm) _calm = (_calm + 1) % calmSongs.length;
        await _start();
      }
    }

    final change = step.inMicroseconds / fade.inMicroseconds;
    for (final p in [..._playing]) {
      final level = (p.level + (p.leaving ? -change : change)).clamp(0.0, 1.0);
      if (p.leaving && level <= 0) {
        _playing.remove(p);
        await p.voice.stop();
      } else if (level != p.level) {
        p.level = level;
        await p.voice.setVolume(level * _volume);
      }
    }
  }

  Future<void> _start() async {
    final song = switch (scene) {
      MusicScene.menu => menuSong,
      MusicScene.calm => calmSongs[_calm],
      MusicScene.battle => battleSong,
    };
    final next = _Playing(device.voice(), scene, song);
    await next.voice.play(song, 0);
    _playing.add(next);
  }

  Future<void> _stopAll() async {
    final all = [..._playing];
    _playing.clear();
    for (final p in all) {
      await p.voice.stop();
    }
  }
}
