import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('an architect gets both "Send to…" and the wall plan, not only the first', (tester) async {
    final extra = unitPanelExtras(const Text('SEND'), const Text('PLAN WALLS'));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: extra!)));
    expect(find.text('SEND'), findsOneWidget);
    expect(find.text('PLAN WALLS'), findsOneWidget);
  });

  test('one alone stays as it is; none gives nothing', () {
    const send = Text('SEND');
    const walls = Text('PLAN WALLS');
    expect(unitPanelExtras(send, null), same(send));
    expect(unitPanelExtras(null, walls), same(walls));
    expect(unitPanelExtras(null, null), isNull);
  });
}
