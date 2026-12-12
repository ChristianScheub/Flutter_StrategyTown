/// How amounts are written: in full below 10,000, in thousands ("900k") from
/// there and in millions ("12M") from 10,000,000.
///
/// What is owned or earned is rounded down ([shortAmount]) and a price up
/// ([shortCost]), so a store that reads at least as much as a price really
/// covers it.
library;

const int _thousandsFrom = 10000;
const int _millionsFrom = 10000000;

/// [v] short, rounded towards zero: 9999, 10k, 900k, 9999k, 10M.
String shortAmount(int v) {
  final a = v.abs();
  if (a < _thousandsFrom) return '$v';
  final sign = v < 0 ? '−' : '';
  if (a < _millionsFrom) return '$sign${a ~/ 1000}k';
  return '$sign${a ~/ 1000000}M';
}

/// A price short, rounded up: 10,001 reads "11k".
String shortCost(int v) {
  if (v < _thousandsFrom) return '$v';
  final thousands = (v + 999) ~/ 1000;
  if (thousands < _millionsFrom ~/ 1000) return '${thousands}k';
  return '${(v + 999999) ~/ 1000000}M';
}
