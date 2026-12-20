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
    expect(p.capAt(50, moving: false, busy: false), 15);
    p.wake(50);
    expect(p.capAt(50.1, moving: false, busy: false), isNull);
  });
}
