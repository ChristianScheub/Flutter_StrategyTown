# Upgrading units

Every armed unit of the early ages becomes a later one, so an old army stays worth having. The table is the field
`UnitSpec.successor`; the rule is `UnitUpgradeRules`. The encyclopedia shows the lines by itself.

## The lines

| From | To | To | To |
|---|---|---|---|
| soldier troop, archer, mercenary, legionary, pikeman | musketeer | machine-gun team | mechanised infantry |
| motorised infantry | mechanised infantry | | |
| knight, war elephant | tank | heavy tank | main battle tank |
| anti-tank gun | tank destroyer | main battle tank | |
| rider | dragoon | armoured car | light tank |
| catapult, ram | cannon | howitzer | self-propelled gun |
| gas artillery | rocket launcher | | |
| mobile flak | SAM launcher | | |
| galley | warship | battleship (`galleon`) | |
| submarine | nuclear submarine | | |
| fighter | jet fighter | stealth fighter | |
| strike fighter | stealth fighter | | |
| airship | bomber | jet bomber | stealth bomber |
| scout plane | recon drone | | |
| V2 rocket | ballistic missile | | |

Left without a successor on purpose: the partisan, the spy, the battleship (the strongest surface ship) and the cruiser
(the one armed ship that carries six units), the units of the last two eras, workers and unarmed boats.

## The rule

- The unit has all its actions, is not on board, and stands within 2 tiles of an own building that trains the successor.
- It keeps its place, experience, rank and share of health, and rests for the round.
- The price is half of what the successor costs more, per resource, rounded up. Where it costs more in no resource, it is
  a tenth of the list price of the successor. Discounts do not count.
- No armed unit loses strength (1.5 x attack + defence + health / 10); `unit_chain_test.dart` checks it. Range,
  actions or a single value may fall, and the button says so (`UpgradeLosses`).

## What is still trained

An older type leaves a building's list as soon as its successor is researched and that building trains it; a type the
mission needs stays (see Missions). Two stay longer, because the successor does another job (`UnitSpec.retiresWith`):
the pikeman until the machine-gun team, the anti-tank gun until the main battle tank is researched.

A fortress trains what follows its soldiers and knights too: the machine-gun team, the later infantry and the tanks.

## Infantry from the city centre

With the technology of the mercenary a city hires infantry without a barracks: first the mercenary (60 food, 80 iron),
then only the newest researched kind of `CityCenter.hired`, for half as much again as the list price of a barracks. That
list is its own line: the machine-gun team is not hired.

| Musketeer | Motorised infantry | Mechanised infantry |
|---|---|---|
| 195 food, 60 iron | 252 food, 90 iron | 225 food, 180 iron |

## Missions

Goals, stars and defeats of a mission count units by type. A type whose upgrade would change such a count is not
upgraded in that mission ("closed in this mission") and stays in the lists (`CountedTypes`).
`mission_upgrades_test.dart` checks every mission.

## A new unit

Set `successor` on the older row. Both need a price at the same kind of building. Add the link to `unit_chain_test.dart`.

## The army overview and the computer players

The army overview lists the units that can be upgraded right now, one row for each kind, at the end of "Needs you". The row
says how many, the whole price, that they are done for the round and what actions, range, attack, defence or health they lose; its button upgrades them all, or as
many as the store pays for, the most experienced first. The reminder is on by default and can be switched off there.

Computer players upgrade from Medium up: see "Upgrading" in [ai/mechanics.md](ai/mechanics.md). Very easy and Easy train
what the old roster became: musketeers, then machine-gun teams, and no motorised infantry, to which no older unit leads.
