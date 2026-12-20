import 'package:flutter_city_frontend/ui3d/render/refresh_probe.dart';
import 'package:flutter_test/flutter_test.dart';

/// How a screen's speed is read off the gaps between the frames of a ticker.
void main() {
  RefreshProbe feed(double gapMs, int frames, {RefreshProbe? probe, int start = 0}) {
    final p = probe ?? RefreshProbe();
    var t = start * gapMs;
    for (var i = 0; i < frames; i++) {
      p.tick(Duration(microseconds: (t * 1000).round()));
      t += gapMs;
    }
    return p;
  }

  test('a 60 Hz screen is not fast', () {
    expect(feed(16.667, 200).fast, isFalse);
  });

  test('a 90 Hz screen is not fast', () {
    expect(feed(11.111, 200).fast, isFalse);
  });

  test('a 120 Hz screen is fast after a few frames, and one frame is 8.3 ms', () {
    final p = feed(8.333, 30);
    expect(p.fast, isTrue);
    expect(p.periodMs, closeTo(8.333, 0.01));
  });

  test('a 144 and a 165 Hz screen are fast', () {
    expect(feed(6.944, 30).fast, isTrue);
    expect(feed(6.061, 30).fast, isTrue);
  });

  test('not at the first frames (a few gaps are not a screen)', () {
    expect(feed(8.333, 5).fast, isFalse);
  });

  test('a 120 Hz screen drawing at 60 frames (gaps of two frames) is not taken for fast', () {
    // Only what the ticker sees counts: a map that already draws every other
    // frame shows gaps of 16.7 ms.
    expect(feed(16.667, 100).fast, isFalse);
  });

  test('a 60 Hz screen with a few early frames is not fast', () {
    final p = RefreshProbe();
    var t = 0.0;
    for (var i = 0; i < 300; i++) {
      // Now and then a frame comes early (a late one before it).
      t += i % 20 == 0 ? 5.0 : 16.667;
      p.tick(Duration(microseconds: (t * 1000).round()));
    }
    expect(p.fast, isFalse);
  });

  test('a ticker that starts again (time back at zero) does not make a gap', () {
    final p = feed(8.333, 4);
    p.restart();
    // The restart is felt as time going back: no gap of a negative length.
    p.tick(Duration.zero);
    expect(p.fast, isFalse);
    feed(8.333, 30, probe: p);
    expect(p.fast, isTrue);
  });

  test('the gap of the pace: a little under two frames of a 120 Hz screen', () {
    final p = feed(8.333, 30);
    // The next frame is the first vsync after the timer: 16.7 ms for 120 Hz.
    expect(p.paceGapMs, inInclusiveRange(12.0, 14.5));
  });

  test('the gap of the pace for 144 and 165 Hz keeps to two frames', () {
    expect(feed(6.944, 30).paceGapMs, inInclusiveRange(10.0, 12.0));
    expect(feed(6.061, 30).paceGapMs, inInclusiveRange(8.5, 10.5));
  });

  test('240 Hz: four frames make 60 a second', () {
    final p = feed(4.167, 40);
    expect(p.fast, isTrue);
    // Four frames of 4.17 ms less a bit: the timer fires before the fourth.
    expect(p.paceGapMs, inInclusiveRange(14.0, 16.0));
  });

  test('a screen that slows down from 120 to 90 Hz is measured again after a few late paced frames', () {
    final p = feed(8.333, 30);
    expect(p.fast, isTrue);
    // The pace on a 90 Hz screen: the timer lands just after a vsync, the next
    // one is 22.2 ms away.
    for (var i = 0; i < RefreshProbe.slowFrames - 1; i++) {
      expect(p.notePaced(22.2), isFalse);
    }
    expect(p.fast, isTrue);
    expect(p.notePaced(22.2), isTrue);
    expect(p.fast, isFalse);
    // The ticker measures it: 90 Hz is not fast.
    p.restart();
    feed(11.111, 60, probe: p);
    expect(p.fast, isFalse);
  });

  test('one late frame among good ones does not matter', () {
    final p = feed(8.333, 30);
    for (var i = 0; i < 100; i++) {
      expect(p.notePaced(i % 5 == 0 ? 40 : 16.7), isFalse);
    }
    expect(p.fast, isTrue);
  });

  test('frames of the pace mean nothing before the screen is fast', () {
    final p = RefreshProbe();
    for (var i = 0; i < 40; i++) {
      expect(p.notePaced(40), isFalse);
    }
    expect(p.fast, isFalse);
  });

  test('after it was measured again a fast screen is found again', () {
    final p = feed(8.333, 30);
    for (var i = 0; i < RefreshProbe.slowFrames; i++) {
      p.notePaced(30);
    }
    expect(p.fast, isFalse);
    p.restart();
    feed(8.333, 30, probe: p);
    expect(p.fast, isTrue);
    expect(p.periodMs, closeTo(8.333, 0.01));
  });
}
