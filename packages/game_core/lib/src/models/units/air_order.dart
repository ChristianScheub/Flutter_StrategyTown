/// What an aircraft can be told to do with its one order of a round (concept "Air force with home bases", 6.2).
enum AirOrder {
  /// Strike a target; the flight returns in the same turn.
  attack,

  /// Reveal the area around a target until the owner's next turn.
  scout,

  /// Stay over a centre until the owner's next turn.
  patrol,

  /// Fly to another own base, which becomes the new home.
  relocate,

  /// Drop the paratroopers aboard (transport plane).
  jump,

  /// Pick up units and set them down elsewhere (transport helicopter).
  airlift,
}
