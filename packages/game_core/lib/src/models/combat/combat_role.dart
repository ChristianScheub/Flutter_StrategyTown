/// The class of a unit for the counter table ([CounterTable]): what it is good at and what it fears.
///
/// 19 roles. The role is a property of the unit type (`UnitSpec.role`), not of an instance. Units that
/// do not fight (settlers, farmers, boats without a gun, the unarmed detectors) and the units that fight
/// outside the table (the commander, the virtual tower) have [none]. A role that no unit has yet is still
/// an enum value and a row and column of the table (`gas` and `missile`, for example, arrive with their
/// units in later stages); the order of the values carries no meaning, the table is declared by role name.
enum CombatRole {
  /// Line infantry: the soldier troop, the mercenary, the paratrooper.
  footman,

  /// A spear that holds off cavalry.
  pikeman,

  /// Shooters on land: the archer, the musketeer.
  ranged,

  /// The machine-gun team.
  machineGun,

  /// Anti-armour specialists.
  antiArmour,

  /// Mounted units: the rider, the knight, the dragoon.
  cavalry,

  /// Siege weapons: the ram, the cannon.
  siege,

  /// The gas artillery (an area weapon).
  gas,

  /// Armoured vehicles: the tank.
  armour,

  /// Attack helicopters.
  helicopter,

  /// Fighters (and the aircraft that hunt aircraft).
  fighter,

  /// Bombers (and the aircraft that drop bombs).
  bomber,

  /// Combat drones.
  drone,

  /// Surface warships.
  warship,

  /// Escorts: the submarine hunters.
  escort,

  /// Submarines.
  submarine,

  /// Infiltrators: units that cross closed land unseen.
  infiltrator,

  /// Missiles (expendable units).
  missile,

  /// No combat role: civilians, scouts, transports, the commander, the virtual tower, unarmed detectors.
  none,
}
