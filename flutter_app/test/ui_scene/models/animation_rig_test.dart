import 'package:flutter_city_frontend/ui_scene/models/objects/animation_rig.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// A fake model tree (no GPU): a mill root with a `sails` node, offset from the
/// root like the real model.
Node _mill() {
  final root = Node(name: 'mill');
  final sails = Node(name: 'sails')..position = vm.Vector3(0, 0.44, 0.18);
  root.add(sails);
  return root;
}

Node _findSails(Node root) => AnimationRig.findNode(root, 'sails')!;

void main() {
  group('AnimationRig', () {
    test('finds the named node deep in the tree', () {
      final root = Node(name: 'mill');
      final mid = Node(name: 'middle');
      final sails = Node(name: 'sails');
      mid.add(sails);
      root.add(mid);
      expect(AnimationRig.findNode(root, 'sails'), same(sails));
      expect(AnimationRig.findNode(root, 'missing'), isNull);
    });

    test('no rig for a model without moving parts', () {
      final tower = Node(name: 'tower');
      expect(AnimationRig.attach(objectId: 't1', modelId: 'tower', model: tower), isNull);
    });

    test('no rig for a mill that has no sails node', () {
      final bare = Node(name: 'mill');
      expect(AnimationRig.attach(objectId: 'm1', modelId: 'mill', model: bare), isNull);
    });

    test('the sails rotate over time about the local z axis, and back after a full turn', () {
      final mill = _mill();
      final rig = AnimationRig.attach(objectId: 'mill-1', modelId: 'mill', model: mill)!;
      final sails = _findSails(mill);

      rig.apply(0);
      final q0 = sails.rotation.clone();
      rig.apply(2.5);
      final q1 = sails.rotation.clone();
      expect(q1.storage, isNot(orderedEquals(q0.storage)));

      // A turn takes 10 s: after 10 s the sails are back where they started.
      rig.apply(10);
      final q10 = sails.rotation;
      expect(q10.storage[0].abs(), closeTo(q0.storage[0].abs(), 1e-9));
      expect(q10.storage[1].abs(), closeTo(q0.storage[1].abs(), 1e-9));
      expect(q10.storage[2].abs(), closeTo(q0.storage[2].abs(), 1e-9));
      expect(q10.storage[3].abs(), closeTo(q0.storage[3].abs(), 1e-9));
    });

    test('sails keep their position (only the rotation changes)', () {
      final mill = _mill();
      final rig = AnimationRig.attach(objectId: 'mill-1', modelId: 'mill', model: mill)!;
      final sails = _findSails(mill);
      rig.apply(3);
      rig.apply(7);
      // Engine vectors are float32, so compare with a tolerance of 1e-6.
      expect(sails.position.y, closeTo(0.44, 1e-6));
      expect(sails.position.z, closeTo(0.18, 1e-6));
    });

    test('propellers are rotated each frame; the body of a plane is not touched', () {
      final plane = Node(name: 'bomber');
      final propeller = Node(name: 'propeller')..position = vm.Vector3(-0.24, 0.39, 0.125);
      plane.add(propeller);
      final rig = AnimationRig.attach(objectId: 'b1', modelId: 'bomber', model: plane)!;

      rig.apply(0);
      final before = propeller.rotation.clone();
      rig.apply(0.1);
      expect(propeller.rotation.storage, isNot(orderedEquals(before.storage)));
      expect(propeller.position.x, closeTo(-0.24, 1e-6));
      expect(plane.rotation.storage, orderedEquals(vm.Quaternion.identity().storage));
    });

    test('a boat bobs: the model root moves in height and tilts, around its rest pose', () {
      final boat = Node(name: 'galleon')..position = vm.Vector3(0, -0.1, 0);
      final rig = AnimationRig.attach(objectId: 'ship-1', modelId: 'galleon', model: boat)!;

      final heights = <double>[];
      final tilts = <List<double>>[];
      for (var t = 0.0; t <= 4.0; t += 0.25) {
        rig.apply(t);
        heights.add(boat.position.y);
        tilts.add(boat.rotation.storage.toList());
      }
      expect(heights.reduce((a, b) => a > b ? a : b) - heights.reduce((a, b) => a < b ? a : b), greaterThan(0));
      expect(tilts.any((q) => q.join(',') != tilts.first.join(',')), isTrue);
      // Never far from the rest height (the amplitude is small).
      for (final h in heights) {
        expect((h + 0.1).abs(), lessThanOrEqualTo(0.031));
      }
    });

    test('two rigs of the same model do not move in step', () {
      final a = _mill();
      final b = _mill();
      final ra = AnimationRig.attach(objectId: 'mill-1', modelId: 'mill', model: a)!;
      final rb = AnimationRig.attach(objectId: 'mill-2', modelId: 'mill', model: b)!;
      ra.apply(3);
      rb.apply(3);
      expect(_findSails(a).rotation.storage, isNot(orderedEquals(_findSails(b).rotation.storage)));
    });
  });
}
