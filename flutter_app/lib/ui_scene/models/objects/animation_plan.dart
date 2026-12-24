import 'dart:math' as math;

/// The motion of one shown object at one time: how far its rotor parts have
/// turned, and how far a boat is lifted, rolled and pitched. Angles are in
/// radians, the lift in world units (one tile is one unit).
class AnimationPose {
  /// Turn about the local z axis of the rotor parts (sails, propellers).
  final double spin;

  /// Height offset of the whole model (boats bob).
  final double lift;

  /// Roll about the local z axis (the boat's forward direction).
  final double roll;

  /// Pitch about the local x axis (across the boat).
  final double pitch;

  const AnimationPose({this.spin = 0, this.lift = 0, this.roll = 0, this.pitch = 0});

  /// No motion at all.
  static const still = AnimationPose();
}

/// Pure rules for the small animations of the objects layer: which named parts
/// of a model turn, which models bob, and the pose of each at a given time.
/// No engine code, so it can be unit tested without the GPU.
///
/// Phases come from a hash of the object id, so two windmills do not turn in
/// step and two boats do not bob in step, yet the same id always moves the same
/// way.
class AnimationPlan {
  AnimationPlan._();

  /// Name of the windmill's sails node. The sails lie in the local xy plane.
  static const sailsPart = 'sails';

  /// Names of the aircraft propeller nodes. Each lies in the local xy plane.
  static const propellerParts = ['propeller', 'propeller_2', 'propeller_3', 'propeller_4'];

  /// Seconds for one full turn of the sails.
  static const sailTurnSeconds = 10.0;

  /// Turns per second of a propeller. Faster would look like a blur.
  static const propellerTurnsPerSecond = 2.0;

  /// Bobbing: the period (seconds) and the largest lift, roll and pitch.
  static const bobPeriod = 4.0;
  static const bobLift = 0.03;
  static const rollPeriod = 5.0;
  static const bobRoll = 3 * math.pi / 180;
  static const pitchPeriod = 6.0;
  static const bobPitch = 2 * math.pi / 180;

  // The mill of the middle ages, the windmill of the early modern era and the wind turbine of the digital one.
  static const _sailModels = {'mill', 'mill_e3', 'mill_e6'};
  static const _propellerModels = {'fighter', 'scout_plane', 'bomber', 'patrol_bomber', 'transport_plane', ..._helicopterModels};

  /// Their main rotor is `propeller`, the tail or second rotor `propeller_2`.
  static const _helicopterModels = {'attack_helicopter', 'transport_helicopter', 'asw_helicopter'};
  static const _boatModels = {
    'fishing_boat',
    'scout_boat',
    'galleon',
    'warship',
    'cruiser',
    'flak_cruiser',
    'minelayer',
    'minesweeper',
    'carrier',
    'destroyer',
    'galley',
    'submarine',
    'nuclear_submarine',
    'missile_submarine',
    'unmanned_submarine',
    'sea_drone',
  };

  /// The named nodes of [modelId] that turn. Empty for models without any.
  static List<String> partsFor(String modelId) {
    if (_sailModels.contains(modelId)) return const [sailsPart];
    if (_propellerModels.contains(modelId)) return propellerParts;
    return const [];
  }

  /// Turns per second of the rotor parts of [modelId].
  static double turnsPerSecondFor(String modelId) =>
      _sailModels.contains(modelId) ? 1 / sailTurnSeconds : propellerTurnsPerSecond;

  /// Whether the whole model of [modelId] bobs on the water.
  static bool bobs(String modelId) => _boatModels.contains(modelId);

  /// Whether a model of this id has any motion at all.
  static bool isAnimated(String modelId) => partsFor(modelId).isNotEmpty || bobs(modelId);

  /// A stable phase in [0, 1) from [id] (FNV-1a, so it does not depend on the
  /// run, unlike `String.hashCode`).
  static double phaseOf(String id) {
    var hash = 0x811c9dc5;
    for (final c in id.codeUnits) {
      hash = ((hash ^ c) * 0x01000193) & 0xffffffff;
    }
    return hash / 0x100000000;
  }

  /// The pose of [modelId] for the object [unitId] at [time] (seconds).
  static AnimationPose poseFor(String modelId, String unitId, double time) {
    final parts = partsFor(modelId);
    final boat = bobs(modelId);
    if (parts.isEmpty && !boat) return AnimationPose.still;
    final phase = phaseOf(unitId);
    var spin = 0.0;
    if (parts.isNotEmpty) {
      final turns = time * turnsPerSecondFor(modelId) + phase;
      spin = 2 * math.pi * (turns - turns.floor());
    }
    if (!boat) return AnimationPose(spin: spin);
    return AnimationPose(
      spin: spin,
      lift: bobLift * math.sin(_wave(time, bobPeriod, phase)),
      roll: bobRoll * math.sin(_wave(time, rollPeriod, phase + 0.25)),
      pitch: bobPitch * math.sin(_wave(time, pitchPeriod, phase + 0.5)),
    );
  }

  static double _wave(double time, double period, double phase) => 2 * math.pi * (time / period + phase);
}
