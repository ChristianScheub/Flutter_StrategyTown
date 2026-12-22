# Stage 16 – Unit upgrade path

Stages 10 through 14 and the research victory were integrated before the final count pins.

## Exit criteria

- [x] **`unit_chain_test`**: the 16 links are exactly those of 6.2.12; no cycle; one predecessor per type; same domain and trainer kind; every type `builtFromSpec` with a cost row (`listCost` not empty); strength (`1.5 x attack + defence + (health / 10)`, the health term a decimal that is not rounded, so the expected value of `legionary` is 15 + 8 + 10 = 33.0) does not fall along a link; `price` is not empty; every successor of a link is one of the 82 types and exists by stage 16, and the hiding of a type follows `canTrain` of its direct successor and nothing else; `listCost` of each trainer equals the cost rows of the table and `getTrainingCost` of a level 1 barracks equals it (the table became `static const`)
- [x] **`unit_upgrade_test`**: `price` is half the difference rounded up per resource and never below 0 (the worked examples: rider to dragoon 25 food and 18 iron, warship to galleon 40, 35 and 20; a resource in which the successor is cheaper costs 0)
- [x] the unit keeps its id, list place, `xp` and rank (a veteran stays a veteran), a unit at 25 of 50 becomes 45 of 90 and a unit at 1 point keeps at least 1, the share is the same for every link
- [x] it has the successor's `maxActions`, attack, defence and range and **0 actions**
- [x] the owner pays exactly the price and `GameRng.idCalls` is unchanged
- [x] refused with the named `ActionError` without ownership, without a successor, on board, without the technology (also after the library is lost), without an own building that trains the successor within 2 tiles (an aircraft away from its airfield, a boat away from its harbour), with more passengers than the successor holds (the galley), without all its actions and without the resources
- [x] the fortress is a base for the musketeer
- [x] **hidden lists**: the barracks hides the musketeer once `motorisation` is done and the fortress still lists it, a hidden type is still accepted by `TrainUnit`, and a player with `stealth_technology` and without `jet_engines` hides nothing
- [x] `CommandCodec` round-trips the command and a recorded game with an `UpgradeUnit` replays to its checksums (a state with an upgraded unit: `checksum == checksumOfText`)
- [x] **`ai_unit_upgrade_test`**: Medium never issues `UpgradeUnit`, Hard upgrades an idle unit at a base once the successor is researched (rank first, at most 4 a round, the reserve kept), never in the defend phase, never a galley, two runs are identical
- [x] widget tests: the tile shows the successor, the price and each reason, the three lists omit replaced types, the army-overview need appears only when its reminder setting (`ArmyReminders`, off by default) is on
- [x] the tooltip names the change of the walking range (rider to dragoon: walks 4 -> 3)
- [x] `era_rules_test` and the unit counts are unchanged (122 technologies, 82 unit types)
- [x] `counter_matrix --prices` prints the price share of every link (about 8 to 40 % per resource, proposal) and the tournament gate of section 17 passes
- [x] the performance gate of N-02 holds

## Evidence

- The final run of unit_chain_test and unit_upgrade_test passed all 12 tests including all sixteen links, two injury levels per link, fortress, cargo, range, command replay and checksum. The rider keeps 45 of 90 health from 25 of 50. The replay used one checkpoint and no unit ID was drawn by the upgrade.
- The roster and missile integration pass completed 88 checks. The final count tests assert 122 technologies, 82 types, 19 roles, 14/16/12/18/21/41 and 9/10/8/11/13. The nuclear warhead uses the missile role despite dealing a percentage blast instead of normal attack damage.
- ai_unit_upgrade_test checks Medium abstains, Hard observes the reserve and four-unit limit, and repeated choices match. Explicit defence, rank ordering and ferry fixtures remain open.
- 35 action panel, army and unit counter tests passed. Another 10 autopilot checks passed. The tile test covers the missing base, spent action, price, walking change, callback, training list and optional army reminder. Exhaustive disabled reasons and the classic panel fixture remain open.
- dart analyze reported 112 core and 78 Flutter findings, no errors. The price report is [upgrade-prices.csv](../analysis/upgrade-prices.csv). Positive shares span 5–36%. D-97 records the reason for using the actual trainer tables.
- The owner requested targeted checks and limited simulations. No new tournament or performance series was run.

## Independent review

The review of ddba408a..9e56d3f6 reported no actionable issue in command handling, pricing, unit replacement, selection, training lists, AI reserves or reminders.

## Successor selection follow-up

The full #406 core run found that Easy built nine airfields but no combat aircraft in seed 4. Section 6.5 requires each hidden legacy slot to follow its unlocked chain. Air and fleet choices now do so, collapsing duplicate ship choices. All 20 tests across ai_sea_air, ai_unit_upgrade and unit_chain passed locally, including the original game and a two-link regression.

## Acceptance evidence (D-101)

ai_unit_upgrade_test exercises the four-unit cap, elite priority over ID order, Medium, iron reserve, defensive phase and a legally upgradeable empty galley. action_panel_test taps the upgrade tile, checks the price, blocked states and opt-in reminder and verifies replacement in the harbour, barracks and airfield. The XP label now wraps within the available width.

## Balance and performance evidence

See [the integrated measurements](../analysis/acceptance.md) for the matrix, the six fixed workloads, the AGI funding check and the limits of the sample.

## Combined acceptance (D-107–111)

The price table is recorded. Same-level parity cannot certify the adjacent-level tournament gate. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.

## Initial comparison (D-119, superseded)

All 16 links have [price evidence](../analysis/upgrade-prices.csv). The [paired sample](../analysis/tournament/arsenal-sample.md) does not certify the full tournament.

## Final acceptance, 2026-12-22

[Section 17 results and raw data](../analysis/tournament/arsenal-sample.md) cover 100 paired seeds per difficulty comparison. All four pairings passed (minimum L −4.2 pp). The regenerated price CSV matched all 16 recorded links byte for byte. D-97 explains the 5% minimum positive share. Four resource entries have zero charge. The era and unit table suites passed all 28 tests.
