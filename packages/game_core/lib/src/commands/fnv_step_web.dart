import 'dart:js_interop';

/// The low 32 bits of a product, which the plain `*` of a browser does not
/// give (its numbers are exact up to 2^53 only).
@JS('Math.imul')
external int _imul(int a, int b);

/// The browser's [fnvStep] of `fnv_step.dart`.
int fnvStep(int h, int c) => _imul(h ^ c, 0x01000193) & 0xffffffff;
