# Stage 8 — Nuclear and strategic missiles

See [ConceptArsenal.md](../ConceptArsenal.md), sections 6.2.6, 6.4, 6.5, 16 and D-94.

- [x] A silo trains warheads only after research and construction of the player's Manhattan Project landmark. An existing warhead can launch after the project is lost.
- [x] Flat blast damage hits every side in range of the target and checks the 9/10 unit health boundary and 1 health building floor. The launch replays to the same checksum after a save round-trip. No game-state keys were added.
- [x] Deep diplomacy records one worldwide reputation cost per launch and one direct grievance per affected rival. A fixed test checks both an affected player and an observer.
- [x] A fixed AI scenario verifies that only advanced AI launches a warhead after a prior nuclear strike by its current wartime target.
- [x] The launch dialog widget verifies cancellation, confirmation and the worldwide reaction warning. A core selection test verifies that tapping alone cannot dispatch the launch.
- [x] The missile submarine hits a city and a ship at range 12, is exposed for two rounds, and takes the cruise interception factor. A destroyer in range can attack it after launch.
- [x] The ICBM hits at distance 49, fails at 51, needs a friendly silo, uses ballistic interception and is consumed. The renderer test counts one stroked range path at 50 tiles.
- [x] Building-strike table includes the ICBM against the city centre and the silo with zero to four batteries.
- [x] Final integration with stage 13 pins 110 technologies and 80 unit types.
- [x] Observe wartime missile submarine use and confirm the nuclear AI rule across 100 seeded games.
- [x] Check the proposed 60% force-remaining floor for the nuclear submarine hunting a missile submarine.

## Local evidence

`strategic_strike_test.dart` covers the project, blast, diplomacy, ICBM, missile submarine and retaliation. The focused core suites also cover stage 7 launch behavior, roster alignment, named saves, mastery, submarine detection, era progression and research priorities. The Flutter tests use the installed SDK and cached package metadata.

A three-type reach run with a resource budget of 3,360 per side returned `RESULT PASS` on both strides. The destroyer leads the missile submarine by 90 percentage points of starting health share, and the nuclear submarine leads by 57. This verifies the destroyer's matchup and leaves the proposed nuclear submarine floor open.

The ICBM building-strike table at a budget of 5,760 gives two missiles per volley. The table yields 2,880, 2,448, 2,080, 1,768 and 1,504 damage across zero to four batteries, with the same damage sequence for the two building types. Each building reaches its applicable damage floor in one volley in the level-one fixture.

## Review disposition

The independent review questioned consumption after a launch. The blast builds a new empty unit list and skips the warhead before adding survivors. The strategic strike tests verify the exact survivor list. No double removal is needed.

## Combined acceptance (D-107–111)

Ten Hard missile-submarine attacks, 13 permitted nuclear responses and zero illegal launches in 100 seeded strike situations. Nuclear hunters kept 69.33% and 60.8% at the two budgets. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.
