import 'dart:io';

import 'package:arch_checks/ui_texts.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

// What is in the code today, by the reason it may stay: file under flutter_app/lib -> its texts, one entry for each
// time one is written. The lists only shrink, apart from texts that nobody reads: new text of the game goes into
// flutter_app/assets/i18n/translations.json.

/// The English of a translated key, next to it in the code: shown only if the file had no such key.
const _englishNextToKey = {
  'l10n/engine_labels.dart': ['You have no {} units yet: no effect until you train some.', '{} units within {} tiles'],
  'services/auto_harvest/auto_order.dart': [
    'Always to the nearest unknown land, away from home.',
    'Fan out',
    'Find rivals',
    'Follow the coast',
    'Keeps to the shore and its islands. For boats.',
    'Walks the circle the players start on, as the computer players do.',
  ],
  'services/auto_harvest/worker_autopilot.dart': [
    'Build',
    'Every new worker goes to the next free site, waits there until it can pay, and builds.',
    'Every new worker harvests by itself.',
    'Harvest',
    'Off',
    'You give the orders.',
  ],
  'services/autopilot/hub_settings.dart': [
    'Architects',
    'Combat AI',
    'Everything by hand. All autopilot areas are paused.',
    'Full',
    'Manual',
    'Repairs',
    'Research',
    'Rotation',
    'Selective',
    'Settlers',
    "The game's computer player plays your side until you take over.",
    'Training',
    'Upgrades',
    'Workers',
    'You switch single areas on. The rest stays yours.',
  ],
  'services/autopilot/repair_settings.dart': [
    'All buildings',
    'City centres, walls, towers and fortresses.',
    'Defence',
    'Economy',
    'Every building you own, now and every one you build later.',
    'Everything that is not defence: farms, mines, camps, mills, libraries and so on.',
  ],
  'services/autopilot/research_settings.dart': [
    'Balanced',
    'Economy',
    'Follows the star of the tech tree.',
    'Military',
    'Reach an era',
    'Reach one technology',
    'Recommended path',
    'Researches the technology and everything it needs.',
    'Researches what opens the chosen era, key technology first.',
  ],
  'services/autopilot/training_settings.dart': ['Always', 'At war only'],
  'ui3d/hud/tech_tree_3d.dart': ['Air', 'All', 'Available now', 'Defence', 'Economy', 'Economy', 'Land military', 'Military', 'Naval', 'Science'],
  'ui_scene/map_style.dart': ['Classic', 'Realistic (beta)'],
  'ui_scene/quality/map_quality.dart': ['Auto', 'High', 'Low', 'Medium'],
  'widgets/auto_explore_button.dart': ['This unit is worth more with the army. Explore anyway?'],
};

/// Compared with, or cut out of, a text made elsewhere: ids of keys and of "you", which are translated where shown.
const _matched = {
  'l10n/engine_labels.dart': ['Capital', 'City', 'City · Capital', 'Town', 'Town · Capital', 'Village', 'Village · Capital'],
  'services/storage/save_store.dart': ['Quota'],
  'ui3d/hud/diplomacy_country_card.dart': ['You'],
  'ui3d/hud/diplomacy_details.dart': ['You', 'You', 'You'],
  'ui3d/hud/keys_window.dart': ['Enter', 'Enter', 'Right click', 'Right click', 'Space', 'Space'],
  'ui3d/hud/mastery_panel.dart': ['Arrives with', 'arrives with'],
  'ui3d/hud/research_phone.dart': ['Near '],
  'ui3d/hud/tech_tree_3d.dart': ['Near '],
  'ui_scene/quality/device_probe_web.dart': ['Macintosh'],
  'widgets/auto_upgrade_sheet.dart': ['Auto-upgrade: '],
};

/// Written into saved games or compared as data, so it stays English (docs/i18n.md).
const _saved = {
  'screens/game_screen.dart': ['Mixed', 'Quick Save'],
  'screens/start/load_game_screen.dart': ['Mixed', 'Quick Save'],
  'services/autopilot/architect_runner.dart': ['Research buildings'],
  'services/save_game_service.dart': ['Autosave', 'Quick Save', 'Quick Save', 'Save'],
  // The name the free small world is saved under; the load screen translates it.
  'services/store/access.dart': ['Small world'],
  'ui3d/hud/more_pages.dart': ['Quick Save'],
  'ui3d/hud/save_load_3d.dart': ['Quick Save'],
};

/// Read by nobody in the game: ids of widgets, names in the 3D scene, why a device cannot draw it (for the log).
const _internal = {
  'screens/start/game_options_panel.dart': ['Off', 'Off', 'On', 'On'],
  'ui3d/render/scene_painter.dart': ['troop badge'],
  'ui_scene/overlays/tile_marks_layer.dart': ['tile marks', 'tile marks {}'],
  'ui_scene/props/props_layer.dart': ['props shadow {},{} {}'],
  'ui_scene/quality/device_hints.dart': [
    'no WebGL2',
    'no floating point render targets (EXT_color_buffer_float)',
    'textures only up to {} px',
  ],
};

/// Shown as written in every language: the key Esc, the names of the app and of the systems it runs on.
const _sameEverywhere = {
  'services/problem_report.dart': ['Android', 'Fuchsia', 'Linux', 'Web ({})', 'Windows'],
  'main.dart': ['Rivalburg'],
  'main_3d.dart': ['Rivalburg 3D'],
  'ui3d/hud/action_panel_3d.dart': ['Esc'],
  'ui3d/hud/difficulty_3d.dart': ['Esc'],
  'ui3d/hud/gather_panel_3d.dart': ['Esc'],
  'ui3d/hud/keys_window.dart': ['Esc'],
  'ui3d/hud/save_load_3d.dart': ['Esc'],
  'ui3d/hud/selection_bar.dart': ['Esc'],
  'ui3d/hud/tech_tree_3d.dart': ['Esc', 'Esc'],
  'ui3d/hud/world_overview.dart': ['Esc'],
};

/// Still to be translated: the key in the hint of "End round" (the keys window has `keyCaps:enter` for it), and the name
/// of a technology that the victory view writes itself (the search does not see "AGI I" next to it).
const _untranslated = {
  'ui3d/hud/game_hud_3d.dart': ['Enter'],
  'ui3d/hud/victory_view.dart': ['AGI II', 'AGI II'],
};

Map<String, List<String>> get _known {
  final all = <String, List<String>>{};
  for (final list in [_englishNextToKey, _matched, _saved, _internal, _sameEverywhere, _untranslated]) {
    for (final MapEntry(key: file, value: texts) in list.entries) {
      (all[file] ??= []).addAll(texts);
    }
  }
  return all;
}

Map<String, List<String>> _inApp() {
  final lib = Directory('../../flutter_app/lib');
  return {
    for (final f in lib.listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
        p.posix.joinAll(p.split(p.relative(f.path, from: lib.path))): fixedTexts(f.readAsStringSync()),
  };
}

/// The texts [a] has more often than [b], as "file: 'text'".
List<String> _beyond(Map<String, List<String>> a, Map<String, List<String>> b) {
  final out = <String>[];
  for (final MapEntry(key: file, value: texts) in a.entries) {
    final rest = [...?b[file]];
    for (final text in texts) {
      if (!rest.remove(text)) out.add("$file: '$text'");
    }
  }
  return out..sort();
}

void main() {
  group('the app', () {
    final found = _inApp();

    test('has no new text written into its code', () {
      expect(_beyond(found, _known), isEmpty,
          reason: 'Text the player reads goes into flutter_app/assets/i18n/translations.json and is shown with '
              'context.t(...) (docs/i18n.md). Only if it is not such a text, add it to the list in '
              'tool/arch/test/ui_texts_test.dart that says why.');
    });

    test('has every text the lists name', () {
      expect(_beyond(_known, found), isEmpty, reason: 'Gone from the code: take these off the lists, so that they do not come back.');
    });
  });

  group('the search finds', () {
    List<String> inCode(String body) => fixedTexts('void f() { $body }');

    test('a word put straight into a widget', () {
      expect(inCode("Text('ok'); IconButton(tooltip: 'undo'); TextSpan(text: 'wood');"), ['ok', 'undo', 'wood']);
      expect(inCode("Text(key: k, 'attack');"), ['attack']);
    });

    test('a word that an expression puts into a widget', () {
      expect(inCode("Text(on ? 'attack' : 'defend'); Text(name ?? 'nobody'); Text(('gold ' + n));"),
          ['attack', 'defend', 'nobody', 'gold ']);
      expect(inCode("Text(switch (r) { 1 => 'wood', _ => 'stone' });"), ['wood', 'stone']);
      expect(inCode(r'''Text("${on ? 'yes' : 'no'}");'''), ['yes', 'no']);
      // Compared or looked up, not shown.
      expect(inCode("Text(kind == 'ab' ? a : b); Text(names['cd']!); Text(nameOf('ef'));"), isEmpty);
    });

    test('a name in a switch, a sentence in an enum, the words of a condition', () {
      expect(inCode("final n = switch (r) { 1 => 'Wood', _ => 'Stone' };"), ['Wood', 'Stone']);
      expect(fixedTexts("enum E { a('Fan out', 'away from home'); const E(this.l, this.h); final String l, h; }"),
          ['Fan out', 'away from home']);
      expect(inCode(r'''Text("${on ? 'On' : 'Off'}");'''), ['On', 'Off']);
      expect(inCode(r"show('$n cities left');"), ['{} cities left']);
      expect(inCode("showError('Something failed');"), ['Something failed']);
    });

    test('nothing in keys, names of the code, paths, the log and errors', () {
      expect(
          inCode("Text(context.t('start:continue')); Text('\$n'); ValueKey('New game'); debugPrint('It failed');"
              " throw StateError('No such city'); assert(a, 'Must be set'); TextStyle(fontFamily: 'Georgia');"
              " load('assets/Big Map.png'); final id = 'lumberCamp'; parse('MemTotal:'); RegExp('Android phone');"),
          isEmpty);
      expect(fixedTexts("class A { String toString() => 'A tile'; }"), isEmpty);
    });
  });
}
