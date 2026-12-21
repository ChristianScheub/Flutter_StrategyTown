import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/nuclear_launch_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('a nuclear order requires confirmation and explains diplomacy',
      (tester) async {
    bool? choice;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              choice = await NuclearLaunchDialog.show(
                context,
                const Position(x: 8, y: 1),
                deepDiplomacy: true,
              );
            },
            child: const Text('Choose target'),
          ),
        ),
      ),
    ));
    Future<void> open() async {
      await tester.tap(find.text('Choose target'));
      await tester.pumpAndSettle();
    }

    await open();
    expect(find.textContaining('Target (8, 1)'), findsOneWidget);
    expect(find.textContaining('including your own'), findsOneWidget);
    expect(find.textContaining('Every rival will condemn'), findsOneWidget);
    expect(choice, isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(choice, isFalse);

    await open();
    await tester.tap(find.text('Launch warhead'));
    await tester.pumpAndSettle();
    expect(choice, isTrue);
  });
}
