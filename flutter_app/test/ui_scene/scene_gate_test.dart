import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_city_frontend/ui_scene/quality/device_hints.dart';
import 'package:flutter_city_frontend/ui_scene/quality/map_quality.dart';
import 'package:flutter_city_frontend/ui_scene/realistic/scene_gate.dart';
import 'package:flutter_city_frontend/ui_scene/realistic/scene_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MapQualityControl.instance = MapQualityControl(probe: () => const DeviceHints());
  });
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

  testWidgets('a device that cannot draw it gets the classic map without starting the engine', (tester) async {
    var starts = 0;
    SceneSupport.starter = () async => starts++;
    SceneSupport.reset();
    MapQualityControl.instance = MapQualityControl(probe: () => const DeviceHints(floatTargets: false));
    final reasons = <Object>[];
    await tester.pumpWidget(gate(onFallback: reasons.add));
    await tester.pump();
    expect(find.text('classic'), findsOneWidget);
    expect(reasons.single, isA<SceneUnsupported>());
    expect(starts, 0);
  });

  testWidgets('a failure of the running map shows the classic one, once', (tester) async {
    SceneSupport.starter = () async {};
    SceneSupport.reset();
    final reasons = <Object>[];
    late BuildContext inside;
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: SceneGate(
        onFallback: reasons.add,
        builder: (context) => Builder(builder: (context) {
          inside = context;
          return const Text('scene');
        }),
        fallback: (_) => const Text('classic'),
      ),
    ));
    await tester.pump();
    SceneGate.fail(inside, StateError('lost'));
    SceneGate.fail(inside, StateError('lost again'));
    await tester.pump();
    expect(find.text('classic'), findsOneWidget);
    expect(reasons.length, 1);
  });

  testWidgets('after a crash at the lightest level the map is not tried once', (tester) async {
    SharedPreferences.setMockInitialValues({MapQualityControl.runningKey: 'low', MapQualityControl.learnedKey: 'low'});
    SceneSupport.starter = () async {};
    SceneSupport.reset();
    final reasons = <Object>[];
    await tester.pumpWidget(gate(onFallback: reasons.add));
    await tester.pump();
    expect(reasons.single, isA<SceneCrashed>());
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(gate(onFallback: reasons.add));
    await tester.pump();
    expect(find.text('scene'), findsOneWidget);
  });

  testWidgets('another level chosen after a failure tries the map again', (tester) async {
    SceneSupport.starter = () async {};
    SceneSupport.reset();
    late BuildContext inside;
    Widget at(int retry) => Directionality(
          textDirection: TextDirection.ltr,
          child: SceneGate(
            retry: retry,
            builder: (context) => Builder(builder: (context) {
              inside = context;
              return const Text('scene');
            }),
            fallback: (_) => const Text('classic'),
          ),
        );
    await tester.pumpWidget(at(0));
    await tester.pump();
    SceneGate.fail(inside, StateError('lost'));
    await tester.pump();
    expect(find.text('classic'), findsOneWidget);
    await tester.pumpWidget(at(1));
    await tester.pump();
    expect(find.text('scene'), findsOneWidget);
  });
}
