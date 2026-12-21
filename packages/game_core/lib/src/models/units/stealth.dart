/// The medium a stealth unit hides in (arsenal concept 6.2.2 rule 1). A detector finds only the units of the medium it is made for.
///
///  * [submerged]: the submarines, which need water;
///  * [lowObservable]: the stealth aircraft and the drones, which fly the farthest;
///  * [infiltrator]: the spy, the special forces and the partisan, which walk on land.
enum StealthMedium { submerged, lowObservable, infiltrator }

/// What makes a unit a stealth unit: the [medium] it hides in and its [signature], a small integer from 1 to 4 (a higher value is
/// harder to detect, 6.2.2 rule 3). A unit type without a `Stealth` is an ordinary unit (`UnitSpec.stealth` is null).
///
/// A **detector** at distance `d` finds the unit iff `d <= max(1, baseRange + bonus - signature)`; a unit next to it always does
/// (`StealthRules`).
class Stealth {
  final StealthMedium medium;
  final int signature;

  const Stealth(this.medium, this.signature) : assert(signature >= 1 && signature <= 4, 'a signature is 1 to 4');
}
