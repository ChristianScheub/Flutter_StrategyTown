import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/services/music/audio_music_device.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a player is made only after the phone has the game\'s audio settings', () async {
    final calls = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
        calls.add(call.method);
        return null;
      });
    }
    messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers.global/events'), (_) async => null);

    AudioMusicDevice().voice().play('audio/menu.mp3', 0).ignore();
    await pumpEventQueue();

    expect(calls, containsAllInOrder(['setAudioContext', 'create']));
  });
}
