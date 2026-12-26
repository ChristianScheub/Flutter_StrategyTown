import 'dart:async';
import 'dart:io';

import 'package:flutter_city_frontend/services/music/music_device.dart';
import 'package:flutter_city_frontend/services/music/music_director.dart';
import 'package:flutter_city_frontend/services/music/music_tracks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Voice implements MusicVoice {
  String? song;
  double volume = 0;
  bool paused = false, stopped = false;
  Duration left = const Duration(minutes: 2);

  /// Set to hold back [play] until it completes, or to make it fail.
  Completer<void>? loading;
  bool broken = false;

  @override
  Future<void> play(String asset, double v) async {
    if (broken) throw StateError('cannot play');
    await loading?.future;
    song = asset;
    volume = v;
  }

  @override
  Future<void> setVolume(double v) async => volume = v;
  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> resume() async => paused = false;
  @override
  Future<void> stop() async => stopped = true;
  @override
  Future<Duration?> remaining() async => left;
}

class _Device implements MusicDevice {
  final voices = <_Voice>[];
  bool silent = false;
  bool broken = false;
  Completer<void>? loading;
  final preloaded = <String>[];

  List<_Voice> get heard => [for (final v in voices) if (!v.stopped) v];

  @override
  MusicVoice voice() {
    final v = _Voice()
      ..broken = broken
      ..loading = loading;
    voices.add(v);
    return v;
  }

  @override
  Future<void> preload(String asset) async => preloaded.add(asset);

  @override
  Future<bool> mustStaySilent({required bool playing}) async => silent;
}

void main() {
  late _Device device;
  late MusicDirector music;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    device = _Device();
    music = MusicDirector(device);
    await music.load();
  });

  Future<void> run(Duration time) async {
    for (var t = Duration.zero; t < time; t += const Duration(milliseconds: 500)) {
      await music.tick(const Duration(milliseconds: 500));
    }
  }

  List<String?> songs() => [for (final v in device.heard) v.song];

  test('the menu song fades in to the chosen loudness', () async {
    await run(const Duration(seconds: 5));
    expect(songs(), [menuSong]);
    expect(device.heard.single.volume, closeTo(MusicDirector.defaultVolume, 1e-9));
  });

  test('a game crossfades to the calm songs, which take turns and start over', () async {
    await run(const Duration(seconds: 3));
    music.enterGame(#game, battle: false);
    await run(const Duration(seconds: 1));
    expect(songs(), [menuSong, calmSongs[0]], reason: 'both sound while one gives way');
    await run(const Duration(seconds: 3));
    expect(songs(), [calmSongs[0]]);
    final heard = <String?>[];
    for (var i = 0; i < calmSongs.length; i++) {
      device.heard.single.left = const Duration(seconds: 4);
      await run(const Duration(seconds: 1));
      device.heard.last.left = const Duration(minutes: 2);
      await run(const Duration(seconds: 3));
      heard.add(device.heard.single.song);
    }
    expect(heard, [calmSongs[1], calmSongs[2], calmSongs[0]]);
  });

  test('a great battle has its own song, the menu theirs again after it', () async {
    music.enterGame(#game, battle: true);
    await run(const Duration(seconds: 3));
    expect(songs(), [battleSong]);
    music.leaveGame(#game);
    await run(const Duration(seconds: 3));
    expect(songs(), [menuSong]);
  });

  test('switched off is silent at once and stays so after a restart', () async {
    await run(const Duration(seconds: 3));
    await music.setEnabled(false);
    expect(device.heard, isEmpty);
    await run(const Duration(seconds: 3));
    expect(device.heard, isEmpty);
    final again = MusicDirector(device);
    await again.load();
    expect(again.enabled, isFalse);
  });

  test('the loudness applies to what sounds and is kept', () async {
    await run(const Duration(seconds: 3));
    await music.setVolume(.25);
    expect(device.heard.single.volume, .25);
    await music.saveVolume();
    final again = MusicDirector(device);
    await again.load();
    expect(again.volume, .25);
  });

  test('on silent, or beside the player\'s own music, nothing plays', () async {
    device.silent = true;
    await run(const Duration(seconds: 5));
    expect(device.voices, isEmpty);
    device.silent = false;
    await run(const Duration(seconds: 3));
    expect(songs(), [menuSong]);
    device.silent = true;
    await run(const Duration(seconds: 3));
    expect(device.heard, isEmpty);
  });

  test('in the background it pauses, and back it asks the phone again', () async {
    await run(const Duration(seconds: 3));
    await music.setForeground(false);
    expect(device.heard.single.paused, isTrue);
    await run(const Duration(seconds: 3));
    expect(device.voices, hasLength(1));
    // The player has started a podcast meanwhile.
    device.silent = true;
    await music.setForeground(true);
    await run(const Duration(seconds: 3));
    expect(device.heard, isEmpty);
  });

  for (final (what, interrupt) in [
    ('switched off', (MusicDirector m) => m.setEnabled(false)),
    ('sent to the background', (MusicDirector m) => m.setForeground(false)),
  ]) {
    test('$what while a song loads: it never sounds', () async {
      device.loading = Completer();
      final tick = music.tick(const Duration(milliseconds: 500));
      await pumpEventQueue();
      await interrupt(music);
      device.loading!.complete();
      await tick;
      expect(device.heard, isEmpty);
      expect(music.sounding, isEmpty);
    });
  }

  test('back from a short look elsewhere the same song goes on', () async {
    await run(const Duration(seconds: 3));
    final voice = device.heard.single;
    await music.setForeground(false);
    await music.setForeground(true);
    await run(const Duration(seconds: 1));
    expect(device.heard.single, same(voice));
    expect(voice.paused, isFalse);
    expect(device.voices, hasLength(1));
  });

  test('a device that cannot play is left in peace and no player is kept', () async {
    device.broken = true;
    await run(const Duration(seconds: 20));
    expect(device.heard, isEmpty);
    expect(device.voices.length, lessThanOrEqualTo(4));
    device.broken = false;
    await run(const Duration(seconds: 8));
    expect(songs(), [menuSong]);
  });

  test('the next calm song is fetched before it is needed', () async {
    music.enterGame(#game, battle: false);
    await run(const Duration(seconds: 3));
    device.heard.single.left = const Duration(seconds: 15);
    await run(const Duration(seconds: 1));
    expect(device.preloaded, [calmSongs[1]]);
  });

  test('every song is a file of the app', () {
    for (final song in [menuSong, ...calmSongs, battleSong]) {
      expect(File('assets/$song').existsSync(), isTrue, reason: song);
    }
  });
}
