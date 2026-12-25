import 'package:game_core/game_core.dart';

import '../ww1/kit.dart';

/// What Eisenhower's armies know at the start: everything up to era V that their units need.
const ww2Techs = {
  ...ww1Techs,
  'armoured_warfare', 'anti_tank_weapons', 'rocket_artillery', 'amphibious_warfare', 'flight', 'fighters', 'bombers',
  'air_transport', 'paratroopers', 'radar', 'sonar', 'naval_aviation', 'submarines', 'anti_air', 'heavy_armour',
  'electricity', 'modern_logistics', 'naval_supremacy',
};

final Locks ww2Locks = Locks(techs: {for (final t in TechTree.standard.technologies) if (t.era > 5) t.id});
