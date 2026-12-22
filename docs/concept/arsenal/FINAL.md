# Arsenal gameplay integration

Gameplay baseline 2b038c3c on main, updated after the D-101–103 acceptance checks. All 17 stages have merged and received a stage review. All 486 stage checklist entries are complete as of 2026-12-22. See [section 16](ConceptArsenal.md) and the [stage records](stages/) for individual checks.

## Merged work

- Stages 0–4 supplied the combat, counter AI, concealment, research and cyber foundations. Fleet training and concealment rendering followed in #380 and #383.
- Stages 5–9 cover detection, drones, lasers, missiles, nuclear weapons and electronic warfare. See #382, #386, #388–390, #394–398 and #401.
- Stages 10–14 expanded the roster, including carriers, hangars, landing forces, jets and air transport. See #387, #393, #373, #374, #392, #399, #400 and #402.
- Stage 15 added the research victory option, public race, AGI chapters and AI spending reserve in #403 and #404. Stage 16 added 16 upgrade links in eight chains in #405. Integration fixes in #406 cover early victory in test fixtures, combat bonuses, flooding, model fallbacks and event forecasts.

## Evidence

The final era and unit table tests pin 122 technologies, 82 unit types, 19 combat roles, era sizes 14/16/12/18/21/41 and thresholds 9/10/8/11/13. Stage 15 recorded 162 focused core and 32 Flutter checks. Stage 16 recorded 12 upgrade and chain checks, 88 integration checks, 35 panel and army checks and 10 autopilot checks. These groups can overlap.

The stage 5 saved workload measured 380.7 ms median and 686.4 ms p95 over 15 rounds. Stage 10 replay checks passed 60/60 after updating the era gates. Neither measurement certifies the final tree. AGI I costs 892500 wood, 775500 stone and 717000 iron. AGI II costs twice those amounts. See [upgrade prices](analysis/upgrade-prices.csv) for the actual upgrade costs.

See [the acceptance measurements](analysis/acceptance.md) for the corrected galley balance, six fixed workloads and AGI timing evidence.

## Acceptance

All 17 stage files have no unchecked boxes. The [overnight report](analysis/tournament/arsenal-sample.md) completes the historical ladder for stages 12, 14 and 16. The [research victory record](stages/stage-15.md) distinguishes actual games from isolated payment tests.

## Merge checks

Mobile jobs were excluded from merge decisions. Later merges proceeded without waiting for hosted CI at the owner's request. Intentional gameplay changes affected earlier determinism comparisons. No tests were disabled. The #405 suite failures prompted #406 and targeted reruns. The #406 web build, determinism, world, scenarios and backend checks passed. Flutter passed. Core reported 1961 passes, one skip and one failure. Easy lost its aircraft choices after unlocking successors. #407 restores the section 6.5 rule for air and fleet slots. All 20 targeted tests passed locally, including the failing seed. The #407 hosted core, Flutter, web, backend, scenario, world and determinism checks subsequently passed. No manual deployment was performed.

## Beta backlog

Individual Blender models for the experimental realistic map remain optional. The classic renderer draws independently. D-101 widget checks used automated Flutter interactions. No manual device playthrough is claimed.

## Territory and worker follow-up (D-105, D-106)

AI and automated architects now account for linked defensive claims and blocked jobs. Worker construction and harvesting search up to 64 reachable steps on explored land. In a controlled fixture the manual travel estimate was four turns. The lumberjack ignored a nearer forest on closed land, advanced four tiles each turn and built the camp. Miner tests cover building in place and choosing a deposit 23 steps away. Harvesting started toward a forest 42 steps away. These checks use a constructed map, not the reported save.

Local checks passed for 105 core tests and 112 Flutter tests. The 24 worker tests passed again with exact per-turn positions asserted. Analysis of changed Dart files found no issues. The tournament and pace evidence is recorded separately below.

## Targeted follow-up after #413

See [submarine activity](stages/stage-02.md), [concealed attacks](stages/stage-05.md), [movement](stages/stage-14.md) and [reserve coverage](stages/stage-15.md). Diagnostic openings measure responses with the units present. The hosted core, Flutter, backend, scenario, world, determinism, web and mobile checks passed for #413.

## Measurement update (D-113)

#414 merged the targeted validation and shared movement limits. #415 expanded player auto-upgrade choices to 100 per round, retaining the default of three. All 19 auto-upgrade tests passed. [Hard mirror results](stages/stage-01.md) reached 49.5 points in 100 games, short of the target of 50. The [partial research sample](stages/stage-15.md) recorded victories in rounds 488 and 548. Both studies used intermediate builds. This was the pre-D-114 snapshot. No manual deployment was performed.

## Integrated checks on 136a4257

D-114 closes D-72 by owner acceptance. See the [exit report](analysis/stage-12-exit.md) and [chapter payments](analysis/agi-payments.txt). The separate fresh-start time limit was missed.

## Victory option off (D-116)

With research victory disabled the AI keeps spending on military and ordinary research objectives. The [income diagnostic](analysis/agi-income.txt) reports the original and technology-adjusted late_r300 production separately. Future free-game logs include winner production and remaining stock.

AGI I grants continuous global vision including concealed units in both modes. Normal sight partners receive it for as long as sharing applies. When the victory is off, computer players can research AGI I with ordinary funds and skip AGI II.

## Free-game report

[Twenty free games](analysis/agi-free.txt) on 136a4257 produced 14 research victories in rounds 411–547. The reserve blocked at least one request in 302/7543 rounds. See [stage 15](stages/stage-15.md) for reproduction. The #419 sight reward arrived after the binary was built. D-114 accepts the earlier 49.5-point Hard mirror score. No additional tournament was started.

## Acceptance follow-up

D-118 retires the unsupported era VI cold start. Prices and starting resources are unchanged. The [mature economy test](analysis/agi-payments.txt) measured AGI I after 26–43 rounds and AGI II after 137–141 rounds. The [stride audit](analysis/stage-14-exit.md) and [historical tournament record](analysis/tournament/arsenal-sample.md) now include the missing cases and raw data.

## Final verification, 2026-12-22

The 2,352 new games and 48 prior games passed all 12 comparisons on the historical revisions. No agent errors were reported. The weakest lower bound was −4.2 percentage points against a −10 limit. No additional games were needed. The 28 era and unit table tests passed and the 16-link price table reproduced exactly. Hosted checks on #422 passed, including determinism, web and mobile. The optional beta Blender assets remain deferred.
