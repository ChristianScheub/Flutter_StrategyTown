import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/services/age_signal/age_signal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('rivalburg/age');
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];

  void answer(Future<Object?> Function() reply) =>
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
        calls.add(call.method);
        return reply();
      });

  setUp(() {
    calls.clear();
    answer(() async => null);
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> ask(TargetPlatform platform, {bool storeBuild = true}) {
    debugDefaultTargetPlatformOverride = platform;
    return askStoreForAgeGroup(storeBuild: storeBuild);
  }

  test('a store build asks on a phone', () async {
    await ask(TargetPlatform.android);
    await ask(TargetPlatform.iOS);
    expect(calls, ['ask', 'ask']);
  });

  test('no other build and no other system asks', () async {
    await ask(TargetPlatform.android, storeBuild: false);
    await ask(TargetPlatform.iOS, storeBuild: false);
    await ask(TargetPlatform.linux);
    await ask(TargetPlatform.macOS);
    await ask(TargetPlatform.windows);
    expect(calls, isEmpty);
  });

  test('a failure is swallowed', () async {
    answer(() async => throw PlatformException(code: 'no store'));
    await expectLater(ask(TargetPlatform.android), completes);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    await expectLater(ask(TargetPlatform.iOS), completes);
  });
}
