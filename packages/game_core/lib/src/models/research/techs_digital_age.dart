import '../resource/resource.dart';
import '../units/unit.dart';
import 'technology.dart';

/// The technologies of era VI, the Digital Age (arsenal concept, 6.2.4 and 6.3). Era VI is one complete tree of 41 technologies in all
/// six branches; each arrives in the stage that gives it content, so no technology is here without an effect or a unit (no placeholder,
/// no `implemented: false`). Stage 3 adds the ten of the economy, the science branch and `robotics`; the others are appended by their
/// stages. [TechTree.standard] appends this list at the end of the technologies of eras I to V (one line), so [EraPresets.techsFor]
/// picks the technologies of the older eras in the same order as before.
///
/// **Times and costs.** `EraRules._scaled` places the `baseTurns` of the technologies of an era inside its band (14 to 18 rounds for
/// era VI) between the smallest and the largest `baseTurns` of the era: the ten of this stage span 11 to 14, and a technology of a later
/// stage keeps its `baseTurns` inside that range, so none of the times below moves. The base costs are multiplied by the cost factor of
/// the era (1500); they are set so that a computer player can pay for the technologies of the era (the measurement of stage 3, PR 3.3,
/// `docs/era-research.md`).
///
/// **Effects.** Every effect uses a field that exists: `researchTurnsSaved`, `yieldBonus`, `trainDiscount`, `upkeepDiscount`,
/// `upgradeDiscount`, `bonusBuildingBoost` and `healthBonus`; the cyber branch of stage 4 adds `hackResistance` and `enablesHack`.
/// `robotics` names unit types: it lists every armed land type of the unit
/// table (a test compares the list with the table, so a land unit that is added later joins it in its own pull request).
///
/// **Stage 4, the cyber branch.** `cryptography` halves the drag of a hack and names the culprit, `cyber_warfare` lets a player with a
/// data centre hack (the data centre itself is unlocked by `computers`), `firewalls` takes a quarter off the drag on top of
/// `cryptography`. The price of a hack is a share of the cost of `cyber_warfare` (`CyberRules.priceOf`).
const List<Technology> digitalAgeTechnologies = [
  Technology(
    id: 'computers',
    name: 'Computers',
    description: 'Every research takes one round less (at least 2).',
    turns: 12,
    cost: {ResourceType.wood: 14, ResourceType.stone: 12, ResourceType.iron: 11},
    requires: ['radar'],
    era: 6,
    branch: TechBranch.science,
    researchTurnsSaved: 1,
  ),
  Technology(
    id: 'networks',
    name: 'Networks',
    description: 'The Internet: every research takes one more round less (at least 2).',
    turns: 13,
    cost: {ResourceType.wood: 15, ResourceType.stone: 13, ResourceType.iron: 12},
    requires: ['computers'],
    era: 6,
    branch: TechBranch.science,
    researchTurnsSaved: 1,
  ),
  Technology(
    id: 'artificial_intelligence',
    name: 'Artificial intelligence',
    description: '+10% output of all farms, lumber camps and mines.',
    turns: 14,
    cost: {ResourceType.wood: 17, ResourceType.stone: 15, ResourceType.iron: 13},
    requires: ['networks'],
    era: 6,
    branch: TechBranch.science,
    yieldBonus: {YieldKind.food: 0.10, YieldKind.wood: 0.10, YieldKind.minerals: 0.10},
  ),
  Technology(
    id: 'automation',
    name: 'Automation',
    description: 'Units trained in barracks cost 10% less.',
    turns: 11,
    cost: {ResourceType.wood: 13, ResourceType.stone: 11, ResourceType.iron: 10},
    requires: ['computers'],
    era: 6,
    branch: TechBranch.economy,
    trainDiscount: 0.10,
  ),
  Technology(
    id: 'precision_agriculture',
    name: 'Precision agriculture',
    description: '+10% output of all farms.',
    turns: 12,
    cost: {ResourceType.wood: 14, ResourceType.stone: 12, ResourceType.iron: 11},
    requires: ['automation', 'crop_rotation'],
    era: 6,
    branch: TechBranch.economy,
    yieldBonus: {YieldKind.food: 0.10},
  ),
  Technology(
    id: 'smart_grid',
    name: 'Smart grid',
    description: '+10% output of all lumber camps and mines.',
    turns: 12,
    cost: {ResourceType.wood: 14, ResourceType.stone: 12, ResourceType.iron: 11},
    requires: ['automation', 'electricity'],
    era: 6,
    branch: TechBranch.economy,
    yieldBonus: {YieldKind.wood: 0.10, YieldKind.minerals: 0.10},
  ),
  Technology(
    id: 'smart_logistics',
    name: 'Smart logistics',
    description: 'Units eat 10% less food.',
    turns: 12,
    cost: {ResourceType.wood: 14, ResourceType.stone: 12, ResourceType.iron: 11},
    requires: ['automation', 'modern_logistics'],
    era: 6,
    branch: TechBranch.economy,
    upkeepDiscount: 0.10,
  ),
  Technology(
    id: 'additive_manufacturing',
    name: 'Additive manufacturing',
    description: 'Buildings cost 10% less to upgrade.',
    turns: 12,
    cost: {ResourceType.wood: 14, ResourceType.stone: 12, ResourceType.iron: 11},
    requires: ['automation', 'deep_mining'],
    era: 6,
    branch: TechBranch.economy,
    upgradeDiscount: 0.10,
  ),
  Technology(
    id: 'vertical_farming',
    name: 'Vertical farming',
    description: 'Mills give 10% more food each.',
    turns: 13,
    cost: {ResourceType.wood: 15, ResourceType.stone: 13, ResourceType.iron: 12},
    requires: ['precision_agriculture'],
    era: 6,
    branch: TechBranch.economy,
    bonusBuildingBoost: {YieldKind.food: 0.10},
  ),
  Technology(
    id: 'robotics',
    name: 'Robotics',
    description: 'All armed land units +10% health.',
    turns: 13,
    cost: {ResourceType.wood: 16, ResourceType.stone: 14, ResourceType.iron: 13},
    requires: ['automation'],
    era: 6,
    branch: TechBranch.land,
    healthBonus: {
      UnitType.knight: 0.10,
      UnitType.soldierTroop: 0.10,
      UnitType.archer: 0.10,
      UnitType.rider: 0.10,
      UnitType.mercenary: 0.10,
      UnitType.ram: 0.10,
      UnitType.musketeer: 0.10,
      UnitType.dragoon: 0.10,
      UnitType.cannon: 0.10,
      UnitType.tank: 0.10,
      UnitType.paratrooper: 0.10,
      // The land units of stage 1 join the map in their own stage (6.3 rule 3), the missing ones come with theirs.
      UnitType.pikeman: 0.10,
      UnitType.machineGunTeam: 0.10,
      UnitType.antiTankGun: 0.10,
      UnitType.tankDestroyer: 0.10,
      UnitType.mobileFlak: 0.10,
      // Stage 12: the armoured vehicles follow the tank, the rocket launcher and the self-propelled gun the cannon, the marines the soldier troop.
      UnitType.heavyTank: 0.10,
      UnitType.lightTank: 0.10,
      UnitType.mechanizedInfantry: 0.10,
      UnitType.rocketLauncher: 0.10,
      UnitType.selfPropelledGun: 0.10,
      UnitType.marines: 0.10,
    },
  ),
  // The cyber branch (stage 4, arsenal concept 6.2.5): all three need `networks`, the technology that makes a player hackable.
  Technology(
    id: 'cryptography',
    name: 'Cryptography',
    description: 'A hack on your research is half as strong, and you see who did it.',
    turns: 12,
    cost: {ResourceType.wood: 14, ResourceType.stone: 12, ResourceType.iron: 11},
    requires: ['networks'],
    era: 6,
    branch: TechBranch.science,
    hackResistance: 500,
  ),
  Technology(
    id: 'cyber_warfare',
    name: 'Cyber warfare',
    description: 'Hack the research of another player from a data centre: its universities work slower for 10 rounds.',
    turns: 13,
    cost: {ResourceType.wood: 15, ResourceType.stone: 13, ResourceType.iron: 12},
    requires: ['networks'],
    era: 6,
    branch: TechBranch.science,
    enablesHack: true,
  ),
  Technology(
    id: 'firewalls',
    name: 'Firewalls',
    description: 'A hack on your research is weaker still: a quarter off on top of cryptography.',
    turns: 12,
    cost: {ResourceType.wood: 14, ResourceType.stone: 12, ResourceType.iron: 11},
    requires: ['cryptography'],
    era: 6,
    branch: TechBranch.science,
    hackResistance: 250,
  ),
];
