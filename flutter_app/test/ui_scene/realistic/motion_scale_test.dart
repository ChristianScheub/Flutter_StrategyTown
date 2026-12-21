import 'package:flutter_city_frontend/ui_scene/realistic/frame_pacer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the full ratio before any movement', () {
    final s = MotionScale(scale: 0.75);
    expect(s.factorAt(0, flying: false), 1);
    expect(s.factorAt(100, flying: false), 1);
  });

  test('a lower ratio while the camera moves, and for a moment after it stopped', () {
    final s = MotionScale(scale: 0.75, settleSeconds: 0.5);
    s.moved(10);
    expect(s.factorAt(10.0, flying: false), 0.75);
    expect(s.factorAt(10.4, flying: false), 0.75);
    expect(s.factorAt(10.6, flying: false), 1);
    // Another movement before the pause is over keeps it low.
    s.moved(10.4);
    expect(s.factorAt(10.8, flying: false), 0.75);
    expect(s.factorAt(11.0, flying: false), 1);
  });

  test('a flight or a glide of the camera counts as movement', () {
    final s = MotionScale(scale: 0.75);
    expect(s.factorAt(50, flying: true), 0.75);
    expect(s.factorAt(50.1, flying: false), 1);
  });

  test('a stall during a movement does not end it, a stall at rest changes nothing', () {
    final s = MotionScale(scale: 0.75, settleSeconds: 0.5);
    s.moved(10);
    // A frame of 0.6 s that began while the movement was going on: the input behind it has not been handled.
    s.stalled(10.6, 0.6);
    expect(s.factorAt(10.7, flying: false), 0.75);
    expect(s.factorAt(11.2, flying: false), 1);
    // A long frame after a long pause (the slow idle rate) is not a movement.
    final r = MotionScale(scale: 0.75, settleSeconds: 0.5);
    r.moved(10);
    r.stalled(20.3, 0.33);
    expect(r.factorAt(20.3, flying: false), 1);
  });

  test('a scale of 1 turns it off', () {
    final s = MotionScale(scale: 1);
    s.moved(1);
    expect(s.factorAt(1, flying: true), 1);
  });
}
