
import 'package:flutter_city_frontend/ui_scene/camera/camera_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Glide', () {
    test('a slow swipe does not glide', () {
      expect(Glide.start(const Offset(100, 0)), isNull);
    });

    test('the start speed is capped', () {
      final g = Glide.start(const Offset(20000, 0))!;
      expect(g.velocity.distance, closeTo(Glide.maxSpeed, 1e-6));
    });

    test('many small steps and one big step cover the same distance', () {
      final a = Glide.start(const Offset(1000, 0))!;
      final b = Glide.start(const Offset(1000, 0))!;
      var sum = Offset.zero;
      for (var i = 0; i < 5; i++) {
        sum += a.step(0.01);
      }
      final one = b.step(0.05);
      expect(sum.dx, closeTo(one.dx, 1e-6));
      expect(a.velocity.dx, closeTo(b.velocity.dx, 1e-6));
    });

    test('it slows down and ends; a stalled frame is cut', () {
      final g = Glide.start(const Offset(1000, 0))!;
      var last = double.infinity;
      var steps = 0;
      while (!g.done && steps++ < 1000) {
        final s = g.step(1 / 60).distance;
        expect(s, lessThan(last));
        last = s;
      }
      expect(g.done, isTrue);
      final h = Glide.start(const Offset(1000, 0))!;
      expect(h.step(5).dx, closeTo(Glide.start(const Offset(1000, 0))!.step(Glide.maxStep).dx, 1e-9));
    });
  });

  group('Flight', () {
    test('it starts at the origin, ends at the target after 0.6 s', () {
      final f = Flight(const Offset(0, 0), const Offset(10, -4));
      expect(f.step(0).dx, 0);
      final mid = f.step(0.3);
      expect(mid.dx, closeTo(5, 0.5)); // about half way
      expect(f.done, isFalse);
      final end = f.step(0.3);
      expect(end, const Offset(10, -4));
      expect(f.done, isTrue);
      expect(f.step(1), const Offset(10, -4));
    });

    test('far flights are jumps', () {
      expect(Flight.isFar(Offset.zero, const Offset(50, 40)), isTrue);
      expect(Flight.isFar(Offset.zero, const Offset(20, 10)), isFalse);
    });
  });
}
