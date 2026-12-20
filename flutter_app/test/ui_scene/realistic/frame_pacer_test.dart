import 'package:flutter_city_frontend/ui_scene/realistic/frame_pacer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('full rate right after activity, idle limit after the hold time', () {
    final p = FramePacer(idleFps: 15, holdSeconds: 1.5)..wake(10);
    expect(p.capAt(10.5, moving: false, busy: false), isNull);
    expect(p.capAt(11.6, moving: false, busy: false), 15);
  });

  test('a moving camera or loading keeps the full rate and restarts the hold', () {
    final p = FramePacer(idleFps: 15, holdSeconds: 1.5);
    expect(p.capAt(20, moving: true, busy: false), isNull);
    expect(p.capAt(20.5, moving: false, busy: false), isNull);
    expect(p.capAt(21, moving: false, busy: true), isNull);
    expect(p.capAt(22, moving: false, busy: false), isNull);
    expect(p.capAt(22.6, moving: false, busy: false), 15);
  });

  test('idle limit 0 switches the limit off', () {
    final p = FramePacer(idleFps: 0);
    expect(p.capAt(100, moving: false, busy: false), isNull);
  });

  test('waking lifts the limit again', () {
    final p = FramePacer();
    expect(p.capAt(50, moving: false, busy: false), 10);
    p.wake(50);
    expect(p.capAt(50.1, moving: false, busy: false), isNull);
  });

  test('fast rounds on their own lower the rate further, touching lifts it', () {
    final p = FramePacer(idleFps: 15, fastFps: 5, fastChanges: 3, fastWindow: 4);
    p.noteChange(100);
    p.noteChange(101);
    expect(p.capAt(103, moving: false, busy: false), 15); // two changes are not fast rounds
    p.noteChange(102);
    expect(p.capAt(103, moving: false, busy: false), 5);
    p.wake(103);
    expect(p.capAt(103.5, moving: false, busy: false), isNull);
    p.noteChange(104.5);
    expect(p.capAt(105, moving: false, busy: false), 5);
    // The changes age out: back to the idle rate.
    expect(p.capAt(120, moving: false, busy: false), 15);
  });

  test('fast limit 0 keeps the idle rate', () {
    final p = FramePacer(idleFps: 15, fastFps: 0);
    for (var i = 0; i < 10; i++) {
      p.noteChange(100 + i * 0.1);
    }
    expect(p.capAt(105, moving: false, busy: false), 15);
  });

  test('slow frames get a lower fast-round rate', () {
    final p = FramePacer(idleFps: 15, fastFps: 5);
    expect(p.fastRate(0.01), 5); // fast frames: the limit
    expect(p.fastRate(0.125), 2); // 125 ms frames: a quarter of the time
    expect(p.fastRate(1.0), 1.5); // never below 1.5
    expect(p.fastRate(0), 5); // unknown
  });

  test('fast rounds use the frame time for the cap', () {
    final p = FramePacer(idleFps: 15, fastFps: 5, fastChanges: 1);
    p.noteChange(10);
    expect(p.capAt(11, moving: false, busy: false, frameSeconds: 0.125), 2);
  });

  test('a map where nothing moves by itself drops to the static rate, anything moving keeps the idle rate', () {
    final p = FramePacer(idleFps: 15, staticFps: 3);
    expect(p.capAt(50, moving: false, busy: false, animating: false), 3);
    expect(p.capAt(50, moving: false, busy: false, animating: true), 15);
    expect(p.capAt(50, moving: false, busy: false), 15); // unknown counts as animating
  });

  test('the static rate never lifts the idle rate and 0 switches it off', () {
    expect(FramePacer(idleFps: 2, staticFps: 3).capAt(50, moving: false, busy: false, animating: false), 2);
    expect(FramePacer(idleFps: 15, staticFps: 0).capAt(50, moving: false, busy: false, animating: false), 15);
  });

  test('touch, loading and the hold time beat the static rate', () {
    final p = FramePacer(idleFps: 15, staticFps: 3, holdSeconds: 1.5)..wake(10);
    expect(p.capAt(10.5, moving: false, busy: false, animating: false), isNull);
    expect(p.capAt(12, moving: false, busy: true, animating: false), isNull);
    expect(p.capAt(12.5, moving: false, busy: false, animating: false), isNull);
    expect(p.capAt(14, moving: false, busy: false, animating: false), 3);
  });

  test('fast rounds still lower a static map when the frames are slow', () {
    final p = FramePacer(idleFps: 15, staticFps: 3, fastFps: 5, fastChanges: 1)..noteChange(10);
    expect(p.fastRounds(11), isTrue);
    expect(p.capAt(11, moving: false, busy: false, animating: false, frameSeconds: 0.01), 3);
    expect(p.capAt(11, moving: false, busy: false, animating: false, frameSeconds: 0.25), 1.5);
    expect(p.fastRounds(20), isFalse);
  });
}
