import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('the event log keeps its latest 20000 entries in order, oldest first', () {
    final log = GameEventLog.entries;
    log.clear();
    for (var i = 0; i < 20005; i++) {
      log.add('e$i');
    }
    expect(log.length, 20000);
    expect(log.first, 'e5');
    expect(log.last, 'e20004');
    expect(log[123], 'e128');
    expect(log.skip(19998).toList(), ['e20003', 'e20004']);
    expect(log.where((e) => e.endsWith('0000')).toList(), ['e10000', 'e20000']);
    log.removeAt(0);
    expect(log.first, 'e6');
    expect(log.length, 19999);
    log.add('next');
    expect(log.length, 20000);
    expect(log.first, 'e6');
    log.add('after');
    expect(log.first, 'e7');
    expect(log.last, 'after');
    log.clear();
    expect(log, isEmpty);
    log.add('a');
    expect(log.toList(), ['a']);
    log.clear();
  });
}
