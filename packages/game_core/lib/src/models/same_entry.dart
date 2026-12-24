import 'package:equatable/equatable.dart';

/// `identical(a, b)` for two entries (units, buildings) of game lists, without the VM's check for numbers.
///
/// Where the compiler does not know that neither side is a number, `identical` calls a routine that first looks for
/// two boxed numbers of the same value. It does not know that for an element read out of a list, whatever the list's
/// static type says; a cast of [a] from `Object?` tells it. A list compared entry by entry asks thousands of times.
@pragma('vm:prefer-inline')
bool sameEntry(Object? a, Object? b) => identical(a as Equatable?, b);
