# The player's allies: what each does today and what it should be told

For the conversion of the missions (`../ConceptCentralAi.md`, 6.2.5, D-40). Every computer side that fights on the
player's side at some point: 32 missions declare the alliance from the start, three make it by an effect (`hannibal_03`,
`ike_01`, `ike_06`). The task comes from [`history_of_missions.md`](history_of_missions.md); paths are below
`packages/game_scenarios/lib/src/campaign/`. These are proposals: none has been played, and the converter of a chapter
checks each one against the model solution.

The aim for every ally: it must neither win the battle for the player nor leave the flank it is there for.

## Rules that hold for all of them

- **No quiet start** (`quietRounds: 0`). The quiet start gives the player time to sort the troops (D-04); an ally under it
  would hold its fire beside a fighting army.
- **`otherwise: Stand()`** for a side whose role is `guard` today: it is what the role does (stays, strikes what it
  reaches). **`otherwise: Assault()`** for `assault`. No ally is left `Free()`: a free side strikes where it likes and can
  take a goal for the player.
- **`Stand()` is for a garrison, for a side that waits for its cue, and where an order covers every unit anyway.** An ally
  that stands in the open field for more than a few rounds without an order gets `otherwise: Hold(its own ground, leash: 2)`
  (or 3): it stays on its flank and still answers visibly an enemy one tile out of reach, as on the free map (owner:
  nobody stands about for no reason).
- Orders that exist today are kept, word for word, unless a row says otherwise. A `Hold` may now step inside its area to
  strike.
- An ally that storms or advances wakes the quiet start of the enemy it comes near (`EnemyNear`): look at this where an
  ally starts close to the enemy.

## Checked against the cookbook (`../ConceptCentralAi.md`, 6.10)

The rules above fit it. What the pilots add for an ally:

- The cookbook's field army that holds until it is hit and is then free does **not** serve an ally: a free ally may win the battle
  for the player. A `sally` for an ally needs `fromStart: true`, or the group goes free after the quiet start.
- The leashes below are to be measured against plain `Stand`, not taken over: at The Persian Gates a leash cost a star. There it was
  the enemy's; for an ally, watch that it does not do the player's work.
- Central target choice hits harder than the script, allies included. A mission may get too easy while its table looks fine: run
  the whole suite of `packages/game_scenarios` after it, not only the report.
- An ally that arrives and is to attack: `quietRounds: 0, otherwise: const Assault()`, as for every arrival.
- None of the 44 ally sides has a ship, an aircraft or a missile, so the checks for those (`order_checks.dart`) do not bear on them.

In the table: **Stand** / **Assault** is the `otherwise` of the brief; "as today" means the listed orders, unchanged.

## Allies

| Mission | Ally: task in history | Today | Proposal | Look at |
|---|---|---|---|---|
| `napoleon_04` | `desaix`: comes late, counter-attacks, must not win alone | assault, arrives (`napoleon/n04.dart:25`) | Assault | the `Rout` at half strength (`:52`) still keeps him from winning alone |
| `napoleon_05` | `davout`: marches up and holds the right wing, does not roam | guard, arrives (`napoleon/n05.dart:42`, spawn `:91`) | Stand; `Hold(Area(18, 21, 24, 25), leash: 3)` so that he closes up to the wing | today he stays where he appears, rows 26 to 28 |
| `napoleon_09` | `saxons`: stand until they turn in round 6 | guard (`napoleon/n09.dart:27`) | `Hold(Area(14, 19, 23, 20), leash: 2)` | after `ChangeSide` they keep to their ground and strike the player beside them |
| `napoleon_10` | `ney`: stands in act 1, attacks the centre in act 2, breaks in act 3; must not take it for the player | guard; `Advance` in stage `centre` (`napoleon/n10.dart:32`, `:108`) | Stand, as today | |
| `napoleon_10` | `guard`: goes up late and breaks | guard; `Advance` in stage `home` (`napoleon/n10.dart:33`, `:109`) | Stand, as today | |
| `napoleon_10` | `oldguard`: last squares by the inn road, no attack | guard, no order (`napoleon/n10.dart:34`) | `Hold(Area(8, 16, 9, 17), leash: 2)` | history: no attack of their own; the leash stays short |
| `hannibal_03` | `friend`: peaceful until the commander reaches the chief, then fights with him | guard; `Assault` when `friendship` (`hannibal/h03.dart:31`, `:49`) | Stand, as today | |
| `hannibal_10` | `numidians`: hold the Roman allied horse on the southern wing, chase it; do not close the ring | assault, no order (`hannibal/h10.dart:42`) | Assault; `Hold(Area(22, 21, 32, 28), leash: 3)` | **changes the course**: today they storm whatever is nearest. Model solution and historian |
| `alexander_01` | `father`: fights the Athenian side from the start, does not win the player's fight | assault, no order (`alexander/a01.dart:22`) | Assault | the briefing says he "watches": false today already, fix the text with the UX expert |
| `alexander_06` | `parmenion`: holds the left, hard pressed; does not ride off | guard, no order (`alexander/a06.dart:22`) | Stand; `Hold(Area(11, 19, 15, 23), leash: 2)` | his fall before the gap opens is a defeat: the leash stays short |
| `alexander_10` | `craterus`: waits, crosses once the battle has turned | guard; `Assault` in stage `surrender` (`alexander/a10.dart:42`, `:79`) | Stand, as today | |
| `foch_04` | `belgians`: hold the river line | `Hold` (`ww1/w04.dart:33`, `:72`) | Stand, as today | |
| `foch_04` | `british`: hold their ground (game) | `Hold` (`ww1/w04.dart:36`, `:73`) | Stand, as today | |
| `foch_06` | `british`: hold the village until the army arrives | `Hold` (`ww1/w06.dart:29`, `:76`) | Stand, as today | the tanks that arrive for this side hold with it |
| `foch_07` | `british`: held what it could; survives if helped | `Hold` (`ww1/w07.dart:32`, `:90`) | Stand, as today | |
| `foch_07` | `australians`: come late from behind and hold before the town | `Hold`, arrive (`ww1/w07.dart:35`, `:91`) | Stand, as today | |
| `foch_08` | `americans`: help at the river, did not cross to the gas guns | `Advance(Area(28, 9, 36, 17))`, arrive (`ww1/w08.dart:30`, `:69`) | Stand; `Hold(Area(13, 6, 18, 18), leash: 2)` in place of the advance | **changes the course** (today they advance deep east): historian and model solution |
| `foch_09` | `corps`: hold their ground | `Hold` (`ww1/w09.dart:34`, `:79`) | Stand, as today | |
| `foch_10` | `british`: advance only after the visit to headquarters | guard; `Advance` when `haig` (`ww1/w10.dart:49`, `:116`) | Stand, as today | |
| `foch_10` | `americans`: the same | guard; `Advance` when `pershing` (`ww1/w10.dart:52`, `:117`) | Stand, as today | |
| `ike_01` | `vichy`: holds, fights when struck; after the deal stops and holds | guard; `Assault` when struck before `darlan` (`ww2/e01.dart:30`, `:56`, `ChangeSide` `:46`) | Stand, as today | enemy first: the brief without quiet start keeps it as it plays today |
| `ike_03` | `british`: come from the rear and attack, not alone | assault, arrive (`ww2/e03.dart:32`, spawn `:46`) | Assault | |
| `ike_06` | `italians`: hold the hill, stop fighting after the armistice | guard; `Assault` when struck before `armistice` (`ww2/e06.dart:32`, `:74`) | Stand, as today | |
| `ike_09` | `sea`: march to the towers, no detours | `Advance` (`ww2/e09.dart:42`, `:89`) | Stand, as today | the goal needs them there |
| `ike_10` | `british`: wait to round 3, then move inland on their flank | `Hold`, then `Advance` (`ww2/e10.dart:46`, `:116`, `:117`) | Assault, as today | every unit is under an order |
| `ike_10` | `french`, `polish`: move to the gap from arrival | `Advance`, arrive (`ww2/e10.dart:52`, `:53`, `:127`, `:128`) | Stand, as today | |
| `caesar_01` | `friends`: stay put, never fight, give their galley | buildings only (`caesar/c01.dart:26`) | `Stand(holdFire: true)` | |
| `caesar_05` | `germans`: fight with the player in the sorties, do not ride in alone | guard; `Advance` at `alarm`, `Assault` at `lastSally` (`caesar/m05.dart:85`, `:147`, `:148`) | Stand, as today | |
| `caesar_07` | `allies`: stay on the wing, meet Pompey's horse, do not charge his line | assault, no order (`caesar/c07.dart:36`) | Stand; `Hold(Area(6, 19, 13, 23), leash: 3)` | **changes the course** (today they storm from round 1): model solution |
| `caesar_08` | `mithridates`: arrives late from the land side and goes for Ptolemy's men | assault, arrives in round 22 (`caesar/c08.dart:32`) | Assault | |
| `caesar_10` | `bogud`: comes round behind and threatens the camp, does not take it | `Hold(Area(34, 20, 38, 24))`, arrives (`caesar/c10.dart:49`, `:81`) | Stand, as today | |
| `caesar_19` | `aedui`: stand along the short way, turn on the way back, do not follow | guard, no order (`caesar/m19.dart:42`) | `Hold(Area(12, 8, 17, 12), leash: 2)` | after they turn they bar the short way, do not follow to the town |
| `frederick_01` | `horse`: runs when the charge comes | guard; `Flee` when `runs` (`frederick/f01.dart:20`, `:38`) | Stand, as today | |
| `frederick_06` | `schwerin`: attacks over the ponds from round 1; can die | `Advance`, `Protect`, `Advance` (`frederick/f06.dart:25`, `:63` to `:65`) | Stand, as today | on a side with a brief the column goes on to the next order when Schwerin has fallen, instead of standing |
| `frederick_10` | `zieten`: waits at the southern end for the march | `Assault` under its condition (`frederick/f10.dart:38`, `:92`) | Stand, as today | |
| `frederick_10` | `driesen`: comes only when the Austrian horse moves | `Assault` under its condition (`frederick/f10.dart:41`, `:93`) | Stand, as today | |
| `genghis_01` | `toghrul`: rides with the player against the camp | assault, no order (`genghis/g01.dart:26`) | Assault | |
| `genghis_05` | `jebe`, `subutai`: fight with the player once the advance starts | guard; `Assault` when `charge` (`genghis/g05.dart:25`, `:26`, `:54`, `:55`) | Stand, as today | |
| `genghis_07` | `jebe`: fights in the vanguard | assault, no order (`genghis/g07.dart:25`) | Assault | the central tactics must not let it break the pass alone |
| `genghis_10` | `detachment`: waits until sent, goes by the mountain path, strikes the flank | guard; `Advance` at `path`, `Assault` at `over` (`genghis/g10.dart:46`, `:104`, `:105`) | Stand, as today | |
| `varga_09` | `militia`: stays on the quay until it turns, then attacks | `Assault` when `turncoats`, else `Hold` (`modern/m09.dart:31`, `:67`) | Stand, as today | |
| `varga_10` | `ambry`: holds the port, does not win the siege alone | `Hold` (`modern/m10.dart:51`, `:118`) | Stand, as today | |
