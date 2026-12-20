import 'dart:convert';
import 'dart:typed_data';

import 'map_codec.dart';

/// Writes the primitives of the map file format (little-endian, unsigned LEB128 varints, length-prefixed UTF-8).
class ByteWriter {
  final BytesBuilder _b = BytesBuilder();

  void u8(int v) => _b.addByte(v);

  void u32(int v) => _b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());

  /// An unsigned number of up to 32 bits as LEB128 (7 bits per byte, the high bit says "more").
  void varint(int v) {
    while (v >= 0x80) {
      _b.addByte((v & 0x7f) | 0x80);
      v = v ~/ 128;
    }
    _b.addByte(v);
  }

  void bytes(Uint8List v) => _b.add(v);

  void text16(String s) {
    final u = utf8.encode(s);
    _b.add((ByteData(2)..setUint16(0, u.length, Endian.little)).buffer.asUint8List());
    _b.add(u);
  }

  void text32(String s) {
    final u = utf8.encode(s);
    u32(u.length);
    _b.add(u);
  }

  Uint8List takeBytes() => _b.takeBytes();
}

/// Reads them back; every failure is a [MapFormatError].
class ByteReader {
  ByteReader(this._b, this.at) : _d = ByteData.sublistView(_b);

  final Uint8List _b;
  final ByteData _d;

  /// The position of the next byte.
  int at;

  void _need(int n) {
    if (n < 0 || at + n > _b.length) throw MapFormatError('the file ends in the middle of a field');
  }

  void skip(int n) {
    _need(n);
    at += n;
  }

  int u8() {
    _need(1);
    return _b[at++];
  }

  int u32() {
    _need(4);
    final v = _d.getUint32(at, Endian.little);
    at += 4;
    return v;
  }

  /// An unsigned LEB128 number of at most 5 bytes (35 bits: exact on the web as well, where no shift is used).
  int varint() {
    var v = 0, scale = 1;
    for (var i = 0; i < 5; i++) {
      final b = u8();
      v += (b & 0x7f) * scale;
      if (b & 0x80 == 0) return v;
      scale *= 128;
    }
    throw MapFormatError('a number is too long');
  }

  String text16() {
    _need(2);
    final n = _d.getUint16(at, Endian.little);
    at += 2;
    return _text(n);
  }

  String text32() => _text(u32());

  String _text(int n) {
    _need(n);
    try {
      final s = utf8.decode(_b.sublist(at, at + n));
      at += n;
      return s;
    } on FormatException catch (e) {
      throw MapFormatError('text that is not UTF-8 (${e.message})');
    }
  }
}
