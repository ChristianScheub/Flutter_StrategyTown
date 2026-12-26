import 'dart:async';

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

  /// The next song starts this long before the end of one: its fade, the silence the files end with,
  /// and the second that may pass until the end is noticed.
  static const lead = Duration(milliseconds: 5500);

  /// How often the phone is asked whether the music must stay silent.
  static const _askEvery = Duration(seconds: 2);

  /// How often a song is asked how much of it is left, and how early the next one is fetched.
  static const _lookEvery = Duration(seconds: 1);
  static const _fetchAhead = Duration(seconds: 20);

  /// A song that does not start within this has failed; after a failure the device gets a rest.
  static const _loadLimit = Duration(seconds: 30);
  static const _rest = Duration(seconds: 5);

  static const defaultVolume = 0.6;

  bool _enabled = true;
  double _volume = defaultVolume;
  bool get enabled => _enabled;
  double get volume => _volume;

  /// A browser lets no sound start before the player has touched the page.
  bool _unlocked = !kIsWeb;
  bool _foreground = true;
  bool _silent = false;
  Duration _sinceAsked = _askEvery;
  Duration _sinceLooked = Duration.zero;
  Duration _resting = Duration.zero;

  /// The songs are held, from going to the background until the phone has been asked again.
  bool _paused = false;

  /// Counts what makes an answer or a loading song out of date: switched off, gone to the background or back.
  int _generation = 0;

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
      _generation++;
      await _stopAll();
    } else {
      _sinceAsked = _askEvery;
      _resting = Duration.zero;
    }
    await SettingsService.saveMusicEnabled(value);
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    notifyListeners();
    await _all((p) => p.voice.setVolume(p.level * _volume));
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
    _generation++;
    if (!value) {
      _paused = true;
      await _all((p) => p.voice.pause());
    }
    // Back again, the next tick asks the phone before anything sounds: the player's own music may run now.
  }

  bool _busy = false;

  /// Moves the music on by [step].
  Future<void> tick(Duration step) async {
    if (_busy) return;
    _busy = true;
    try {
      await _tick(step);
    } catch (e) {
      // A device that cannot play must not break the game; after a rest it is tried again.
      debugPrint('music: $e');
      _resting = _rest;
      await _stopAll();
    } finally {
      _busy = false;
    }
  }

  Future<void> _tick(Duration step) async {
    if (!_enabled || !_unlocked || !_foreground) return;
    if (_resting > Duration.zero) {
      _resting -= step;
      return;
    }
    final generation = _generation;
    _sinceAsked += step;
    if (_paused || _sinceAsked >= _askEvery) {
      _sinceAsked = Duration.zero;
      // Held songs are not the game playing: then the phone also tells of other music.
      final silent = await device.mustStaySilent(playing: !_paused && _playing.isNotEmpty);
      if (generation != _generation) return;
      _silent = silent;
      if (silent) {
        _paused = false;
        await _stopAll();
      } else if (_paused) {
        _paused = false;
        await _all((p) => p.voice.resume());
      }
    }
    if (_silent || generation != _generation) return;

    final current = _playing.where((p) => !p.leaving).firstOrNull;
    if (current == null || current.scene != scene) {
      current?.leaving = true;
      await _start(generation);
    } else {
      _sinceLooked += step;
      if (_sinceLooked >= _lookEvery) {
        _sinceLooked = Duration.zero;
        final left = await current.voice.remaining();
        if (generation != _generation) return;
        if (left != null && left <= lead) {
          current.leaving = true;
          if (current.scene == MusicScene.calm) _calm = (_calm + 1) % calmSongs.length;
          await _start(generation);
        } else if (left != null && left <= _fetchAhead && current.scene == MusicScene.calm) {
          unawaited(device.preload(calmSongs[(_calm + 1) % calmSongs.length]).catchError((Object e) {
            debugPrint('music: $e');
          }));
        }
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

  Future<void> _start(int generation) async {
    final song = switch (scene) {
      MusicScene.menu => menuSong,
      MusicScene.calm => calmSongs[_calm],
      MusicScene.battle => battleSong,
    };
    final next = _Playing(device.voice(), scene, song);
    try {
      await next.voice.play(song, 0).timeout(_loadLimit);
    } catch (_) {
      await _quiet(next.voice.stop());
      rethrow;
    }
    // Switched off or left while the song was loading: it must not sound.
    if (generation != _generation) {
      await _quiet(next.voice.stop());
      return;
    }
    _sinceLooked = Duration.zero;
    _playing.add(next);
  }

  /// Does [act] to every song at once, so that later calls cannot overtake earlier ones.
  Future<void> _all(Future<void> Function(_Playing) act) => Future.wait([for (final p in [..._playing]) _quiet(act(p))]);

  Future<void> _quiet(Future<void> call) => call.catchError((Object e) {
        debugPrint('music: $e');
      });

  Future<void> _stopAll() {
    final stopped = _all((p) => p.voice.stop());
    _playing.clear();
    return stopped;
  }
}
