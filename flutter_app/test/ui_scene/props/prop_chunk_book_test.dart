import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_city_frontend/ui_scene/props/prop_chunk_book.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';

void main() {
  test('wanted lists the nearest missing chunks first, at most perFrame', () {
    final book = PropChunkBook();
    const centre = ChunkKey(0, 0);
    final first = book.wanted(centre, 2, perFrame: 2);
    expect(first.length, 2);
    expect(first.first, centre);
    expect(first.every((k) => (k.cx.abs() + k.cz.abs()) <= 1), isTrue);
  });

  test('built chunks are not wanted again; the square of radius 2 is 25 chunks', () {
    final book = PropChunkBook();
    const centre = ChunkKey(0, 0);
    var built = 0;
    while (true) {
      final next = book.wanted(centre, 2, perFrame: 2);
      if (next.isEmpty) break;
      for (final k in next) {
        book.markBuilt(k);
        built++;
      }
    }
    expect(built, 25);
    expect(book.wanted(centre, 2, perFrame: 4), isEmpty);
  });

  test('chunks far from the centre are released, near ones are kept', () {
    final book = PropChunkBook();
    for (var z = -5; z <= 5; z++) {
      for (var x = -5; x <= 5; x++) {
        book.markBuilt(ChunkKey(x, z));
      }
    }
    final freed = book.release(const ChunkKey(0, 0), 2);
    expect(freed.isNotEmpty, isTrue);
    expect(freed.every((k) => k.cx.abs() > 3 || k.cz.abs() > 3), isTrue);
    for (final k in freed) {
      book.markFreed(k);
    }
    expect(book.isBuilt(const ChunkKey(3, 0)), isTrue);
    expect(book.isBuilt(const ChunkKey(5, 0)), isFalse);
    expect(book.release(const ChunkKey(0, 0), 2), isEmpty);
  });

  test('the cache is bounded: the farthest chunks outside the radius go first', () {
    final book = PropChunkBook(maxChunks: 10);
    for (var x = 0; x < 20; x++) {
      book.markBuilt(ChunkKey(x, 0));
    }
    final freed = book.release(const ChunkKey(0, 0), 9);
    expect(freed.length, 10);
    expect(freed.every((k) => k.cx >= 10), isTrue);
  });

  test('chunks inside the radius are never evicted to meet the limit', () {
    final book = PropChunkBook(maxChunks: 2);
    for (var x = 0; x < 4; x++) {
      book.markBuilt(ChunkKey(x, 0));
    }
    expect(book.release(const ChunkKey(0, 0), 3), isEmpty);
  });

  test('maxRadius is the largest square that fits the cache', () {
    expect(PropChunkBook(maxChunks: 80).maxRadius, 3);
    expect(PropChunkBook(maxChunks: 81).maxRadius, 4);
    expect(PropChunkBook(maxChunks: 1).maxRadius, 0);
  });

  test('moving the view frees the chunks left behind', () {
    final book = PropChunkBook();
    for (var x = -2; x <= 2; x++) {
      book.markBuilt(ChunkKey(x, 0));
    }
    final freed = book.release(const ChunkKey(20, 0), 1);
    expect(freed.length, 5);
  });
}
