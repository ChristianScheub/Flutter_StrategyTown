# Second opinion, last check (2026-12-27)

An AI reviewer read the consolidated concept and the code; reproduced as received. Line numbers refer to the
version it read. What was done with each finding: section 18 of [the concept](../ConceptAirBases.md).

---

I read the whole document, viewed all 16 images and compared the text with the code at HEAD. I ran nothing. Line numbers are those of ConceptAirBases.md.

**Overall:** the decisions of 9.1 are carried out in section 6, except D-10, D-16, D-38 and D-41, which are only partly carried out (A1, A3, A4, B12). The images fit the text. The main gaps are the timing at the end of the round, patrols, and who fires at whom.

## A: would lead to a wrong implementation

**A1. Repair (6.2 l. 279, 11.2 l. 713, D-10): two problems with today's code.**
- `GameState.nextTurn()` runs `_resetUnitActions()` before `AirRules.endOfRound`. If `actionsLeft` carries "has flown", it is already reset when repair is decided, so everyone is repaired.
- `HealingRules.heal` also heals aircraft today: 20 % × zone share on own land, and on unclaimed land with research. Section 2.1 names only the airfield. A flown aircraft would still heal, and a rested one would get more than 35 %.
- *Wording:* "Whether an aircraft flew is read before the actions are reset. Aircraft are excluded from the general healing (`HealingRules`); 35 % / 15 % is their only repair."

**A2. Patrol: "until the owner's next turn" (l. 191, 714, R-02) against "Patrolling → Ready: next round" (12.4 l. 833).**
- The engine has one round end after all players have moved, and no start-of-turn step per player.
- If patrols end at the round end, a computer player's patrol (it moves after the human) is gone before the human's next turn and never intercepts the human. Reveals have the same problem.
- *Wording:* "Patrols and reveals end when their owner's next turn begins, not at the round end; for computer players they last through the turns before theirs. This needs a new step at the start of each player's turn." Change 12.4 to "owner's next turn".

**A3. Fire at patrols flying out (l. 272, P-14) contradicts D-38, R-05 and step 1 (l. 251).**
- D-38 and R-05 say fire along the whole flight; l. 272 says only "if its centre is in reach". P-14 is an unconfirmed reading, but it conflicts with a decision.
- *Wording:* "A patrol is shot at when it flies out, along its path to the centre, like every other flight." Also say whether enemy patrols intercept it then.

**A4. Airfield flak: "more range and more shots with their level" (step 1, l. 251 ff.) against the table (l. 318).**
- At airfield levels 8, 9 and 10 it equals a flak tower of level 1, 2 and 3. That is always 1 shot and base range; only the attack grows.
- Applying the airfield's own level to the flak formula gives 2 shots and +1 range.
- *Wording:* "Flak towers get more range and shots with their level. Airfield flak counts as a flak tower of level 1 to 3, so it keeps one shot and the base range; only its attack grows."

**A5. Position of a patrolling aircraft (ADR-001 l. 734 ff., 6.2 l. 213, 11.2).**
- The base is derived from the position and no base ID is stored, but a patrolling aircraft "counts as over its patrol centre".
- If its position moves to the centre, its base, its seat and the loss-of-base rule are lost.
- *Wording:* "A patrolling aircraft keeps the position of its base and its seat, and moves with its carrier. Only the patrol record holds the centre; sight, detection, interception and being shot at use the centre."

**A6. "The base is unambiguous" (ADR-001 l. 742) misses a case.**
- Own units may share a tile (`PathFinder` blocks only units at war), so two own carriers can stand on one tile. Seats and "carrier sunk" are then undefined.
- *Wording:* "Two carriers may not end on the same tile", or store the carrier's ID.

**A7. Impact, "airfields join `fallsByDamageType`" (l. ~862).**
- `CombatRules.takenOver` has the default case `_ => Fortress(...)`. With only the listed change, a captured airfield becomes a fortress.
- *Wording:* add "`takenOver` needs its own case for the airfield".

## B: the implementer has to guess

**B1. Whose air defence fires (steps 1 and 2, l. 251–257).** "Every emplacement" and "every patrol" would include own, allied and neutral ones. *Wording:* "Only those of players at war with the aircraft's owner; exception: detected stealth over closed land (P-16)."

**B2. Shots of mobile flak, SAM launcher and flak cruiser (l. 255, 273).**
- Does an attack in their own turn use the one shot, and does a used approach shot block that attack? After the round end, does the unit start its turn with a full shot?
- Section 2.1 says these units fire only in their owner's turn, so firing by themselves at the round end is new for units; "as towers do today" hides that.
- *Wording:* "Approach fire, end-of-round fire and the unit's own attack share one shot per round."

**B3. Order at the round end.** Four steps meet: remaining shots at parked and patrolling aircraft, repair, shot reset, end of patrols. *Proposal, matching today's `finishRound`:* "1. towers and remaining shots, 2. repair of those that did not fly, 3. shots and orders come back."

**B4. The way back (step 4, l. 251 ff.).** "During the whole flight" (D-38) can include the return; R-05 says "before they strike". *Wording:* "Only the way out counts; the return is not shot at."

**B5. Escorts "shoot back" (step 3, l. 258).** Not stated: at patrols only or also at emplacements, before or after being hit, also when shot down, how many shots, and with which damage. *Proposal:* "Each surviving escort hits one intercepting fighter once, with normal attack damage, after the interceptors' hits."

**B6. Airlift path (l. 194, 442).**
- Which path counts for the radius and for air defence: base to pick-up to drop to base? Are troops lost if the helicopter is shot down before the pick-up?
- *Wording:* "Pick-up and drop must each be within the radius of the base. Air defence fires on base → pick-up → drop. Troops are lost only if it is shot down after the pick-up."
- Also say whether the troops need actions left, and whether both must stand on one tile.

**B7. Jump (l. 193, 441).** Not stated: too few free neighbouring tiles, whether the player chooses how many jump, and whether boarding uses the plane's order. Today boarding uses only the passenger's turn. *Proposal:* "All paratroopers aboard jump; the order is refused if there are not enough visible free tiles. Boarding does not use the plane's order."

**B8. Attacks on an airfield with aircraft (l. 221–225, 286).**
- "Every unit" leaves out ground towers and fortresses, although l. 284 says tower fire can destroy an airfield. Today they skip aircraft and shoot buildings. Do they hit the parked aircraft first?
- Missiles, nuclear blast (today 10 % health left for units, 20 % for buildings) and the drone swarm's splash are also undefined.
- Overflow: does the triple damage carry over to the airfield, or is it converted back?
- *Wording:* "Towers, fortresses and missiles follow the same hit order. Overflow is passed on as the unused share of the attack, as in `stackHits`. The nuclear blast works as today."

**B9. Carrier tile with parked aircraft (l. 210).** Who is hit first by a unit that can hit both? Today `targetAt` picks the first aircraft. *Wording:* "Units that can hit aircraft hit the parked aircraft first, as today", or let the player choose.

**B10. Attacking a patrol.** Only end-of-round fire (l. 273) is described. Can mobile flak or an attack flight target a patrolling aircraft in its own turn? *Proposal:* "Yes, at its patrol centre, by units that can hit aircraft."

**B11. Stealth after a strike (l. 265).** "Shot at only where the defender's side sees it", but "detection works as today" also means a stealth unit is exposed to every player for 2 rounds after it strikes (`exposeRounds`). *Wording:* say whether this stays, and whether it also applies to the parked aircraft.

**B12. Air mastery bonus "for every aircraft" (l. 308, D-41).** `MasteryRules.lineOf` gives no line for the scout plane, transport plane, AWACS, recon drone and transport helicopter. *Wording:* "The owner's air mastery level counts, also for unarmed types that belong to no line." It also has to show on their cards.

**B13. Carrier pushed out of closed land.** `TerritoryExpulsion` moves units one by one and checks aircraft with `fuelSlack`. Parked aircraft could end up without a base. Section 13 does not list it. *Wording:* "Parked aircraft are never expelled by themselves; they move with their carrier." Add `territory_expulsion.dart` and `covert_rules.dart` to 13.

**B14. Fallen city.** 6.2 says a captured airfield has at most level 5 and no flak. `CityFall` hands buildings over at full level and health. *Wording:* "This holds for a capture in combat; with a fallen city it keeps its level, as today", or halve it there too.

**B15. Emergency flight (l. 284 ff.).** "Nearest" and "twice its radius": measured from the patrol centre or from the lost base? *Proposal:* "From the patrol centre, along the flight path; equal distance: lowest ID."

**B16. Squad attack.** What happens to the remaining aircraft when the target falls early? *Proposal:* "They strike one after another in ID order. When the target is gone, the rest hit the next target on that tile, else nothing; they still count as flown."

**B17. Reinforcements (l. 208, 450).** What if the owner has no base left when they arrive? *Proposal:* "Then they do not arrive, and the report says so."

## Wrong claims about today's code

- **l. 269–270:** a flak tower finds a stealth drone from **5** tiles, not 4: base 5 + radar 1 − signature 1. With AESA radar it is 8. 4 would be without radar, but the flak tower needs that technology. (B)
- **l. 715:** "in place of the fired mark": I found no such mark in the engine. Towers fire once in `_processTowerAttacks`, units use `actionsLeft`. It is a new field. (B)
- **2.1, Repair:** incomplete, see A1.

## C: cosmetic

- **6.4 text table:** the button labels for scout, jump and airlift are missing. Image 7 shows "Abspringen"; scout and airlift appear nowhere.
- **Images 1 and 2 against 6:** at the airfield, a tap on a type opens a second bar with the orders; at the carrier, the orders are already in the hangar card, without a squad size. Name one flow for both.
- **12.5:** add that parked aircraft of an attacked airfield never reach this chart; the box "no, parked → lost" applies only to a fallen city, a hand-over or a sunk carrier.
