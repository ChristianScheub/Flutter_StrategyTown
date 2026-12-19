import 'package:flutter_city_frontend/ui_scene/overlays/slice_job.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a job with no budget still finishes, one step per call', () {
    var done = 0;
    Iterable<void> work() sync* {
      for (var i = 0; i < 5; i++) {
        done++;
        yield null;
      }
    }

    final job = SliceJob(work());
    var calls = 0;
    while (!job.step(0)) {
      calls++;
      expect(calls, lessThan(20));
    }
    expect(done, 5);
    expect(job.isDone, isTrue);
    expect(job.step(0), isTrue);
  });

  test('a big budget does everything in one call; an empty job is done at once', () {
    var n = 0;
    final job = SliceJob(() sync* {
      for (var i = 0; i < 100; i++) {
        n++;
        yield null;
      }
    }());
    expect(job.step(10 * 1000 * 1000), isTrue);
    expect(n, 100);
    expect(SliceJob(const <void>[]).step(0), isTrue);
  });
}
