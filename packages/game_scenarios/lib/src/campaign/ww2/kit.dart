import 'package:game_core/game_core.dart';

import '../ww1/kit.dart';

/// What Eisenhower's armies know: everything before era V and the part of it their war is fought with, two technologies
/// short of opening era VI.
final ww2Techs = {
  ...erasBefore(5),
  'armoured_warfare', 'anti_tank_weapons', 'amphibious_warfare', 'flight', 'fighters', 'bombers', 'air_transport',
  'paratroopers', 'radar', 'sonar', 'naval_aviation',
};

final Locks ww2Locks = Locks(techs: {for (final t in TechTree.standard.technologies) if (t.era > 5) t.id});
