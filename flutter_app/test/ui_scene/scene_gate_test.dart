import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_city_frontend/ui_scene/realistic/scene_gate.dart';
import 'package:flutter_city_frontend/ui_scene/realistic/scene_support.dart';
import 'package:flutter_test/flutter_test.dart';

Widget gate({void Function(Object)? onFallback}) => Directionality(
      textDirection: TextDirection.ltr,
      child: SceneGate(
        onFallback: onFallback,
        builder: (_) => const Text('scene'),
        fallback: (_) => const Text('classic'),
        loading: const Text('loading'),
      ),
    );

void main() {
  final original = SceneSupport.starter;
  tearDown(() {
    SceneSupport.starter = original;
    SceneSupport.reset();
  });

  testWidgets('shows loading, then the scene when the engine starts', (tester) async {
    final done = Completer<void>();
    SceneSupport.starter = () => done.future;
    SceneSupport.reset();
    await tester.pumpWidget(gate());
    expect(find.text('loading'), findsOneWidget);
    expect(find.text('classic'), findsNothing);
    done.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('scene'), findsOneWidget);
  });

  testWidgets('shows the classic fallback once and tells why when the engine cannot start', (tester) async {
    SceneSupport.starter = () async => throw StateError('no gpu');
    SceneSupport.reset();
    final reasons = <Object>[];
    await tester.pumpWidget(gate(onFallback: reasons.add));
    await tester.pump();
    expect(find.text('classic'), findsOneWidget);
    expect(find.text('scene'), findsNothing);
    expect(reasons.length, 1);
    expect(reasons.single, isA<StateError>());
    await tester.pump();
    expect(reasons.length, 1);
  });

  testWidgets('the result of the start is kept, the engine is started once', (tester) async {
    var starts = 0;
    SceneSupport.starter = () async => starts++;
    SceneSupport.reset();
    await tester.pumpWidget(gate());
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(gate());
    await tester.pump();
    expect(starts, 1);
  });
}
