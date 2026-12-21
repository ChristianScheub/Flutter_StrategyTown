import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart';

/// Who sits in one seat of a simulated game, written as
/// `name[@style][~noise][+head|+res][^arsenal]`:
///
/// * `name`: a level (`AiDifficulty.name`; `hard` is the Adaptive AI,
///   `hardRules` is Hard) or one of the simulation opponents (`Opponent.name`),
/// * `@style`: keep this play style all game (`Doctrine.name`: balanced,
///   rusher, turtle, boomer, skyAndSea, raider), as a player can pick it,
/// * `~noise`: play erratically (see `ErraticAgent`; 1 is the usual strength),
/// * `+head`: with the head start of Very hard,
/// * `+res`: with only the double start resources of it (a step between Hard and Very hard),
/// * `^arsenal`: the level with another `ArsenalSkill` (`none`, `basic` or `advanced`), to play a level against itself with and
///   without the counter AI of the arsenal concept (stage 1): `hardRules` against `hardRules^none`.
///
/// Example: `hardRules@skyAndSea~1.0+head`, `hardRules^none`. An unknown name or style is an
/// error: a typo must not silently turn into another opponent.
AiProfile parsePlayerSpec(String spec) {
  final match = RegExp(r'^([A-Za-z]+)(?:@([A-Za-z]+))?(?:~([0-9]+(?:\.[0-9]+)?))?(?:\+(head|res))?(?:\^(none|basic|advanced))?$').firstMatch(spec);
  if (match == null) throw FormatException('not a player: "$spec"');
  final name = match.group(1)!, style = match.group(2), noise = match.group(3);

  var profile = AiDifficulty.byName(name)?.profile ?? Opponent.byName(name)?.profile;
  if (profile == null) throw FormatException('unknown level or opponent: "$name"');
  if (style != null) {
    if (!Doctrine.values.any((d) => d.name == style)) throw FormatException('unknown play style: "$style"');
    profile = profile.copyWith(style: StyleMode.fixed, fixedDoctrine: style);
  }
  if (noise != null) profile = profile.copyWith(noise: double.parse(noise));
  if (match.group(4) == 'head') profile = profile.copyWith(handicap: AiLevels.headStartWithSight);
  if (match.group(4) == 'res') profile = profile.copyWith(handicap: const AiHandicap(resourceFactor: 2));
  if (match.group(5) != null) profile = profile.copyWith(arsenal: ArsenalSkill.values.byName(match.group(5)!));
  return profile;
}

/// The share of water in the square of [margin] tiles around all start
/// positions of [state]: how much of a game is decided at sea.
double waterShare(GameState state, {int margin = 40}) {
  final starts = [for (final u in state.units) u.position];
  if (starts.isEmpty) return 0;
  var minX = starts.first.x, maxX = minX, minY = starts.first.y, maxY = minY;
  for (final p in starts) {
    if (p.x < minX) minX = p.x;
    if (p.x > maxX) maxX = p.x;
    if (p.y < minY) minY = p.y;
    if (p.y > maxY) maxY = p.y;
  }
  var water = 0, all = 0;
  for (var x = minX - margin; x <= maxX + margin; x++) {
    for (var y = minY - margin; y <= maxY + margin; y++) {
      final position = Position(x: x, y: y);
      if (!state.map.isValidPosition(position)) continue;
      all++;
      if (state.map.getTile(position).type == TileType.water) water++;
    }
  }
  return all == 0 ? 0 : water / all;
}
