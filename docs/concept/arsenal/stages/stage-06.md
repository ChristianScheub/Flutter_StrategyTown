# Stage 6 exit checklist: Drones, autonomous vessels, swarms, laser

[Concept](../ConceptArsenal.md), sections 6.2.6, 6.2.7, 6.3 and 16. Stages 3 and 5 provide the Digital Age and stealth rules. Local slices follow section 16. D-82 defers extended AI measurements while player mechanics are being built.

- [x] **6.1** Five trainable units and four Digital Age technologies with the specified prerequisites, stats, roles, stealth, and mastery.
- [x] **6.1** Upkeep is one food per round per drone or autonomous vessel, lower than for crewed counterparts.
- [x] **6.1** Drone role matchups and cost-equal counter checks (a) to (c) in section 6.3.
- [x] **6.2** Laser defence can be built, inspected, saved and loaded. Radius 3 and drone factor x0.70 exercised in combat.
- [x] **6.2 / Stage 7** Missile interception integration at x0.80 against cruise and x0.90 against ballistic. Stage 6 pins the two values.
- [x] **6.2** A swarm attack damages the aimed unit and other hostile units within radius 1.
- [x] **6.3** AI observes visible drones and requests a counter. The new research has priorities. Legacy choices at ArsenalSkill.none stay intact.
- [x] **6.3** Seeded AI response within ten rounds in at least eight of ten games.
- [x] **6.4** HUD identifies the new units and building. Models or working fallbacks are available.
- [x] **Closing** Record focused validation, decisions, dependencies and deferred evidence in the exit record and stage status.

[Exit record](../analysis/stage-06-exit.md) and [D-89](../ConceptArsenal.md#9-design-decisions).

Stage 7 integration verified by missile_strike_test, including the two factors, range and shared battery cap.

## Combined acceptance (D-107–111)

All ten Hard island starts produced mobile flak in the first AI turn after a visible drone swarm. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.
