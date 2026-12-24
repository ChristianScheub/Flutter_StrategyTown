import 'package:equatable/equatable.dart';

/// [identical] for two entries of a unit or building list (or other objects that are never numbers), as fast as a
/// pointer compare.
///
/// In an AOT build an element read out of a list has no known class, so `identical` calls a VM stub that asks whether
/// both are boxed numbers, and reads the object's header for it (about 3 % of a late Europe 2020 round). The typed
/// parameters of a function that is not inlined rule numbers out, and the body is one compare.
@pragma('vm:never-inline')
bool sameEntry(Equatable? a, Equatable? b) => identical(a, b);
