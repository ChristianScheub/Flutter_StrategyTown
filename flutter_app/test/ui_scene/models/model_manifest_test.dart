import 'dart:convert';

import 'package:flutter_city_frontend/ui_scene/models/model_manifest.dart';
import 'package:game_core/game_core.dart' show EraRules;
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _model({
  String id = 'tower',
  String file = 'tower.glb',
  String kind = 'defensiveTower',
  Object? era = '*',
  Object? tier = 1,
  Object? scale = 1.0,
  Object? groundOffset = 0,
  Object? yawDegrees = 0,
  Object? ownerMaterial = 'owner_cloth',
  Object? attachments = const {'flag': [0, 1.5, 0]},
  Object? status = 'draft',
}) =>
    {
      'id': id,
      'file': file,
      'kind': kind,
      'era': era,
      'tier': tier,
      'scale': scale,
      'groundOffset': groundOffset,
      'yawDegrees': yawDegrees,
      'ownerMaterial': ownerMaterial,
      'attachments': attachments,
      'status': status,
    };

String _manifest(List<Map<String, dynamic>> models, {int version = 1}) =>
    jsonEncode({'version': version, 'models': models});

void main() {
  group('ModelManifest.parse, good input', () {
    test('reads every field of an entry', () {
      final m = ModelManifest.parse(_manifest([
        _model(era: 3, tier: 2, scale: 0.5, groundOffset: -0.1, yawDegrees: 90, ownerMaterial: null),
      ]));
      final e = m.byId('tower')!;
      expect(e.file, 'tower.glb');
      expect(e.kind, 'defensiveTower');
      expect(e.era, 3);
      expect(e.isWildcardEra, isFalse);
      expect(e.tier, 2);
      expect(e.scale, 0.5);
      expect(e.groundOffset, -0.1);
      expect(e.yawDegrees, 90);
      expect(e.ownerMaterial, isNull);
      expect(e.attachments, {'flag': [0.0, 1.5, 0.0]});
      expect(e.status, 'draft');
      expect(e.isDraft, isTrue);
    });

    test('era "*" is the wildcard (null era), status final is accepted', () {
      final m = ModelManifest.parse(_manifest([_model(status: 'final')]));
      final e = m.entries.single;
      expect(e.era, isNull);
      expect(e.isWildcardEra, isTrue);
      expect(e.isDraft, isFalse);
    });

    test('integers are accepted for scale and yaw; empty attachments are fine', () {
      final m = ModelManifest.parse(_manifest([_model(scale: 2, yawDegrees: 180, attachments: {})]));
      expect(m.entries.single.scale, 2.0);
      expect(m.entries.single.yawDegrees, 180.0);
      expect(m.entries.single.attachments, isEmpty);
    });

    test('keeps manifest order and an empty list is valid', () {
      final m = ModelManifest.parse(_manifest([
        _model(id: 'b', file: 'b.glb', kind: 'library'),
        _model(id: 'a', file: 'a.glb', kind: 'farm'),
      ]));
      expect(m.entries.map((e) => e.id), ['b', 'a']);
      expect(ModelManifest.parse(_manifest([])).entries, isEmpty);
    });
  });

  group('ModelManifest.parse, bad input', () {
    void expectBad(String json, String fragment) {
      expect(
        () => ModelManifest.parse(json),
        throwsA(isA<ModelManifestException>().having((e) => e.message, 'message', contains(fragment))),
      );
    }

    test('not JSON', () => expectBad('{ nope', 'not valid JSON'));
    test('top level not an object', () => expectBad('[]', 'top level'));
    test('wrong version', () => expectBad(_manifest([], version: 2), 'version 2'));
    test('models not a list', () => expectBad('{"version":1,"models":{}}', '"models" must be a list'));
    test('entry not an object', () => expectBad(jsonEncode({'version': 1, 'models': [1]}), 'models[0]'));
    test('missing id', () {
      final model = _model()..remove('id');
      expectBad(_manifest([model]), 'models[0].id');
    });
    test('empty file name', () => expectBad(_manifest([_model(file: '  ')]), 'models[0].file'));
    test('file not a glb', () => expectBad(_manifest([_model(file: 'tower.png')]), '.glb'));
    test('file with a path', () => expectBad(_manifest([_model(file: '../tower.glb')]), 'plain file name'));
    test('era out of range', () => expectBad(_manifest([_model(era: EraRules.eras.length + 1)]), 'models[0].era'));
    test('the last era of the table is accepted', () {
      expect(ModelManifest.parse(_manifest([_model(era: EraRules.eras.length)])).entries.single.era, EraRules.eras.length);
    });
    test('era zero', () => expectBad(_manifest([_model(era: 0)]), 'models[0].era'));
    test('era as text other than wildcard', () => expectBad(_manifest([_model(era: '2')]), 'models[0].era'));
    test('tier zero', () => expectBad(_manifest([_model(tier: 0)]), 'models[0].tier'));
    test('tier not an integer', () => expectBad(_manifest([_model(tier: 1.5)]), 'models[0].tier'));
    test('scale zero', () => expectBad(_manifest([_model(scale: 0)]), 'scale must be > 0'));
    test('scale not a number', () => expectBad(_manifest([_model(scale: 'big')]), 'models[0].scale'));
    test('yaw missing', () {
      final model = _model()..remove('yawDegrees');
      expectBad(_manifest([model]), 'models[0].yawDegrees');
    });
    test('owner material wrong type', () => expectBad(_manifest([_model(ownerMaterial: 3)]), 'ownerMaterial'));
    test('attachments not an object', () => expectBad(_manifest([_model(attachments: [])]), 'attachments'));
    test('attachment with two numbers', () {
      expectBad(_manifest([_model(attachments: {'flag': [1, 2]})]), 'attachments.flag');
    });
    test('attachment with text', () {
      expectBad(_manifest([_model(attachments: {'door': [1, 'x', 3]})]), 'attachments.door');
    });
    test('unknown status', () => expectBad(_manifest([_model(status: 'wip')]), '"draft" or "final"'));
    test('duplicate id', () {
      expectBad(_manifest([_model(), _model(kind: 'library', file: 'l.glb')]), 'duplicate id "tower"');
    });
    test('duplicate kind, era and tier', () {
      expectBad(_manifest([_model(id: 'a', file: 'a.glb'), _model(id: 'b', file: 'b.glb')]),
          'duplicate kind/era/tier');
    });
  });
}
