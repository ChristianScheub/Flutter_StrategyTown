import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_city_frontend/ui_scene/map_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the classic map is the default', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(mapStyleProvider), MapStyle.classic);
  });

  test('a style has a name that finds it again, unknown names give classic', () {
    for (final s in MapStyle.values) {
      expect(MapStyle.byName(s.name), s);
    }
    expect(MapStyle.byName('nope'), MapStyle.classic);
    expect(MapStyle.byName(null), MapStyle.classic);
  });

  test('toggle switches between the two styles and keeps the choice', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(mapStyleProvider.notifier);
    n.toggle();
    expect(c.read(mapStyleProvider), MapStyle.realistic);
    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('setting_map_style'), 'realistic');
    n.toggle();
    expect(c.read(mapStyleProvider), MapStyle.classic);
  });

  test('a saved choice is read at the start', () async {
    SharedPreferences.setMockInitialValues({'setting_map_style': 'realistic'});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(mapStyleProvider), MapStyle.classic);
    c.read(mapStyleProvider);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.read(mapStyleProvider), MapStyle.realistic);
  });
}
