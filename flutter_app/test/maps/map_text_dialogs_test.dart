// The windows of a map as a text: what a screen reader calls their fields, and what happens when copying fails.
// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/screens/editor/map_text_dialogs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget dialog) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: dialog)));
    await tester.pumpAndSettle();
  }

  for (final (name, dialog) in <(String, Widget)>[
    ('export', const MapExportDialog(name: '1', text: 'STMAP1:abc')),
    ('import', const MapImportDialog(fallbackName: '1')),
  ]) {
    testWidgets('the text field of the $name window has a name', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester, dialog);
      final node = tester.getSemantics(find.byKey(ValueKey('$name-text')));
      expect(node.label, contains('Map text'));
      expect(node.flagsCollection.isTextField, isTrue);
      semantics.dispose();
    });
  }

  testWidgets('a copy that fails says so and marks the text', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') throw PlatformException(code: 'denied');
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await show(tester, const MapExportDialog(name: '1', text: 'STMAP1:abc'));
    await tester.tap(find.byKey(const ValueKey('copy-text')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('copy-failed')), findsOneWidget);
    final field = tester.widget<TextField>(find.byKey(const ValueKey('export-text')));
    expect(field.controller!.selection, const TextSelection(baseOffset: 0, extentOffset: 10));
    expect(field.focusNode!.hasFocus, isTrue);
  });
}
