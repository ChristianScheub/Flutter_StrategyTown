# Neural player v2: a wider control interface

Status: plan, not built. Reviewed once (section 13); the revised design below replaces the first draft where they differ. Statements taken from the review that still have to be checked against the code when a control is built are marked (reviewer).

## 1. Why

The neural player ("Hard") does not play unit by unit. Every few rounds it looks at the
game and sets a handful of dials (`StrategyKnobs`, 14 values from -1 to +1, 0 meaning
"as the rules always did"); the rule AI (its modules) carries the decisions out. v1 works
and is a safe start (a network of all zeros plays exactly like plain doctrine play), but
14 global dials are a coarse interface:

- There is no dial per opponent, and games with 3 to 4 players (the usual case) are decided
  by whom a player fights, whom it makes peace with and whom it allies with.
- Whole decision areas have no dial: the split of workers over food, wood, stone and iron,
  attack timing, how big the army is before it pushes, when units retreat (fixed at 35 %
  health in `military_module.dart`), walls and towers, the army mix beyond three factors.
- If the dials barely change results, no amount of training can reach a strong player.

v2 widens the interface. The same interface is meant to be usable by other controllers later
(see 2), for example a stronger opponent AI that is not a neural network.

## 2. Design principle: controls are controller-agnostic

`AiControls` is a plain value object consumed by the rule modules. It does not know who
fills it in. Controllers that can drive it:

| Controller | Sets the controls by |
|---|---|
| Very easy, Easy | nothing (all zero: today's behaviour) |
| Medium | `DoctrineChooser`, every 10 rounds, only the v1 subset (`StrategyKnobs`) |
| Hard v1 | network 54 -> 32 -> 14, on top of the doctrine |
| Hard v2 | network v2, every 2 rounds, all controls |
| a future stronger opponent | any other policy: a search, a scripted meta-strategy, a language model, a human-written playbook |

The modules are the single place where a control becomes behaviour. A future controller never
needs new module code, only a policy that outputs the same vector.

## 3. Compatibility guarantees (must hold, and be proven)

1. Very easy, Easy and Medium stay byte-identical. They never set a new control, and every new
   control is written so that 0 reproduces the current computation exactly (no re-ordering of
   decisions, no new random draws).
2. Proof: `tool/determinism_check.dart` (fixed seeds, 2/3/4 players, winner, final turn, final
   checksum, per-round checksum) on `main` and on the v2 branch for veryEasy, easy, medium must
   give identical lines. The same check guards speed-up pull requests (see
   `tool/speedup_check.sh`).
3. One test per control: with the control at 0 a fixed game ends in the same state as without it.
4. Hard v1 stays loadable and playable. Saved weights carry their shape; v1 is 54 -> 32 -> 14.
   `AiDifficulty.hard` uses whichever trained network exists; v2 stays behind a flag until it
   beats v1 and the neutral network at the acceptance test (section 9). v1 stays on the branch
   `nn-checkpoints`.
5. The existing 14 dials keep their meaning for Medium's doctrines. v2 never redefines them: new values are always `doctrine value + offset`, and the global dials `pacts`, `alliances` and `targetWeak` stay (Rusher and Raider depend on them).

## 4. v1 today (for reference)

14 dials: aggression, caution, expansion, armySize, martialResearch, navalAirResearch, ranged,
siege, air, sea, pacts, alliances, targetWeak, eagerness (`strategy_knobs.dart`). Consumed in
`rule_based_agent.dart` (profile aggression and caution, +-0.4), `ai_plan.dart`, `training_module.dart`
(ranged share, siege count), `air_module.dart`, `fleet_module.dart`, `defence_module.dart`,
`research_module.dart`, `diplomacy_module.dart`. The network is queried every 3 rounds
(`NeuralAgent.interval`), the doctrine every 10. Hard = Medium's logic without its head start
(second settler, double start resources, +1 sight), doctrines on, network dials added on top.

## 5. v2 controls (revised: about 30 outputs, each in [-1, 1], 0 = current behaviour)

The first draft had about 44 outputs. The review (section 13) showed that several had no code
to attach to, or duplicated each other. Every control below must be checked against its module
when it is built, and it only stays if the sensitivity test shows that it moves results.

Rule for all: a control is an offset on what the module computes today, and 0 is an exact
identity (`x * 1.0`, `x + 0.0`). No new path queries, unit creation, plan calls or memory
writes on the zero path (section 3 and 11).

### A. Doctrine mix: dropped
The doctrine chooser (`doctrine.dart`) is a chain of rules with no scores, and a doctrine only
is its dial vector. A softmax mix is a linear combination of fixed vectors that the existing
14-dial offset can already produce (reviewer). Dropped.

### B. Economy (4)
What new workers do is decided by `farmsTarget`, `lumberTarget` and `minesTarget` in `ai_plan.dart`
and the wishlist in `training_module.dart` (reviewer). Controls: three target multipliers (farms,
lumber camps, mines) and one stone-versus-iron bias (there is one miner type; the split follows
`scarceMineral` in `economy_module.dart`). `armyVsGrowth` and `upgradeEagerness` are dropped: there
is no income split to attach to (spending follows the wishlist order and per-module reserves), and
`UpgradeModule` runs last and only gets leftovers. A real budget allocator would be a new feature,
not a dial.

### C. Expansion and research (3)
`expansion` stays (it acts on `citiesTarget`, capped at 10, in `ai_plan.dart`), `researchMartial`,
`researchNavalAir` stay, `researchEconomy` is added (the branch exists in the tech tree). `settlerCaution`
is dropped (no escort or waiting logic to bend).

### D. Military (5)
One attack-willingness control replaces the trio `aggression`, `eagerness` and `attackTiming`, which all
feed the same inequality in `ai_plan.dart` (together with `earliestAttackTurn`): the v1 dials
`aggression` and `eagerness` keep their meaning for the doctrines, and v2 adds a single offset
`attackWillingness` on that decision. Further: `retreatThreshold` (replaces the fixed 35 % in
`military_module.dart`), `armySize`, and two controls that are new behaviour and need new module code
(identity at 0): `concentration` (hold until a group of this size has gathered; today units move
and attack one by one) and `homeGuard` (share of the army kept at home). `siegeBeforeStorm` is dropped
(it overlaps `siege`, `avoidTowers` and the army target rule).

### E. Unit mix (4)
`ranged`, `siege`, `air`, `sea` (exist).

### F. Defence (2)
`towersPerCity` (`defence_module.dart`; the architect count caps the output) and `fortify` as an
on/off switch (threshold on the output) for `FortifyModule`, which today runs only for the test
opponent. A ring that is half built blocks nothing, so it is not continuous. `repair` is dropped
(it only covers walls, which Hard does not build).

### G. Per opponent (3 per opponent, keyed by player id)
`attackPriority` (a per-owner bias in the target score of `weakestNeighbour`, `ai_view.dart`),
`peaceWill` and `allianceWill` (offsets on the per-opponent acceptance and offer thresholds of
`diplomacy_module.dart`; they are on/off thresholds today, so much of the range is flat and the
mapping must make the offset move the threshold, not the output). `betrayal` is dropped:
`LeaveAlliance` leaves the whole alliance, there is no per-opponent command. Global `pacts`,
`alliances`, `targetWeak` stay in the v1 subset (doctrine meaning). The hard rules that dominate
today (one war at a time, the 1.2x edge, turn >= 40, every other round) are not controls yet.

### H. Added after the review: controls that matter in 3 to 4 player games (4)
`maxWars` (wars at once; today one), `targetLeader` (stop a runaway player, versus the weakest),
`opportunism` (attack a player who is already at war with someone else), `stalemateTimer` (the
boredom and peace-cycle timers, 80/30/80 rounds in `diplomacy_module.dart`). Each needs new code
at an existing decision point and its zero test.

### Later candidates (only if the sensitivity test and the staged training ask for them)
barracks count and units per round, architect count, forward settling distance
(`minDistToEnemyCity`), air and fleet strike aggressiveness.

Total: B 4 + C 4 + D 5 + E 4 + F 2 + G 3 per opponent + H 4. With the v1 subset (14) embedded, v2 has
about 40 values in total, but only about 30 beyond what v1 already sets.

## 6. Cadence

The network is queried every 2 rounds and may set every control (v1: every 3). The doctrine
chooser still runs every 10 rounds. Between queries the modules use the held values. A network
forward pass is microseconds; a game round costs seconds, so the cadence is free.

Jumping controls are acceptable (decision: no smoothing by default). A smoothing option
(exponential average over the last values) is kept as a flag in case training shows that
flicker hurts. Feeding the previous controls back as input is optional and decided by an
ablation.

## 7. Network (revised)

- Input: today's 54 numbers plus, per opponent, library present, tower cover, reachability (is there a
  path, or walls), age of the relation, and the player id slot; own library state. The opponent slots of
  the current observation are nearest, weakest and strongest and often point to the same player (always in
  2-player games): the per-opponent head needs distinct players, so v2 describes every active opponent
  (up to a cap, for example 7) once, sorted by a stable key.
- Hidden layer: 16 to 24 tanh units. Most weights sit in the input layer, so inputs are pruned to what
  the sensitivity test shows to matter. Target size: about 1,500 to 2,500 weights (v1: 2,222; the first
  draft of v2: 5,000 to 8,000).
- Per-opponent head: one small sub-network applied to every opponent with the same weights; outputs the
  3 values of G, keyed by player id with a default entry for unknown players.
- Output of the main head: B to F and H.
- Last layers start at zero: an untrained v2 equals plain doctrine play.

## 8. Training (revised)

The review pointed out that an evolution strategy with 24 candidates in several thousand
dimensions has a gradient estimate that lines up with the true gradient only to about
sqrt(24 / 6000) = 0.06, before counting win/loss noise. Changes:

1. Stage 0, no network: optimise a constant offset vector of the controls (30 to 40 values) with
   CMA-ES or a separable variant (population about 16), against the training opponents, with the
   neutral network as the reference. This measures how much each control matters and yields a strong
   policy that does not react to the game. Use it to initialise the output biases of the network.
2. Stage 1: the network (about 1,500 to 2,500 weights) on top, groups B to F and H trainable, G frozen.
3. Stage 2: unfreeze G and continue.
4. Fitness: the difference against the neutral network on the same seeds (a paired comparison), more
   seeds and fewer long games, dense standing credit instead of win/loss alone.
5. Optimiser: momentum or Adam on the ES gradient, weight decay, a sigma schedule.
6. Opponents: veryEasy, easy, medium (twice), mediumRich, erratic, erraticRich, turtle, rusher; later
   `mediumNext`. Games of 2 to 4 players, any seat, near, medium and far start.
7. Schedule: round limits per generation by cycle (200, 200, 500, 200, 1000, 200, 200, 500, 300, 1000),
   5 games per candidate up to 500 rounds, 3 in marathons.
8. Fixed evaluation against a fixed opponent set and against the neutral network; best network kept
   apart; checkpoints on `nn-checkpoints`.
9. A policy gradient method or behaviour cloning from strong rule play stay out of scope. Cloning the
   doctrine is pointless anyway, since a zero initialisation already equals it.

## 9. Evaluation and the decision whether v2 is needed

The formal acceptance and the decision whether v2 is needed are made at generation 40 (the network is still fresh at 20, and `mediumNext` just joined the training opponents); at generation 20 there is only a light health check (fixed evaluation, dial probe, weight norm). The sensitivity test of item 1 does not depend on training progress and is done early. At the acceptance tests after generation 40, 60, ... of v1:

1. Sensitivity of the 14 v1 dials: the same fixed games with each dial at -1, 0 and +1 (and all
   together), compared by wins and by a metric per dial (army size, cities, research...).
   Weak dials mean little leverage.
2. v1 network versus the neutral network and versus the previous acceptance: 60 fixed games up
   to 1000 rounds against veryEasy, easy, medium, mediumRich, erratic, erraticRich, turtle,
   rusher, with wins per opponent kind (bar: at least 75 % of the games).
3. Dial probe: the 14 values over one game; stuck at +-1, all equal or never changing means a
   degenerate or dead network (an observation or training problem, not an interface problem).

Decision: strong dials and slow learning -> keep v1 and fix training; weak dials, or no gain over
the neutral network after 20/40/60 generations -> build v2. The decision is written down with the
numbers (`/tmp` notes are copied into `docs/` when it matters).

## 10. Work order

1. `AiControls` with the v1 subset embedded; every new control with its zero test and the
   determinism comparison for veryEasy, easy, medium.
2. Group by group into the modules, most leverage first: per opponent (G), military (D),
   economy (B), doctrine mix (A), then the rest.
3. Network v2, its training stages, the acceptance test versus v1.

## 11. Risks

- Evolution strategies degrade as the dimension grows; mitigations: shared per-opponent head,
  staged freezing, more candidates, more games per candidate.
- A control with no measurable effect wastes search space: the sensitivity test removes it.
- Controls that interact (aggression, eagerness, attackTiming) can cancel each other; the probe
  and a pairwise ablation check this.
- Merge conflicts with the work on `mediumNext` in `military_module.dart`; the controls are added
  at the module edges (a read of a value), not by restructuring.
- The determinism guarantee for the old levels is only as good as the check's coverage: the
  check runs several seeds and player counts, and also the Hard level.

## 12. Open questions (answered in section 13 where possible)

- Is 2 rounds the right cadence, or should some controls (economy, research) be slower and
  others (retreat, concentration) faster, with separate heads?
- Is the proposed per-opponent selection (3 most relevant, by threat) the right one, or should it
  be all opponents with a shared head and a cap in the game?
- Should the doctrine mix replace the doctrine chooser or only offset it?
- Which controls are redundant or missing?
- Is evolution strategy the right method at 5,000 to 8,000 weights?

## 13. Review (one pass, by a second model reading the plan against the code)

Main findings, all taken into the revision above:

1. Semantics: the doctrine mix (A) adds nothing the dial offset cannot do; per opponent controls must be the
   doctrine value plus an offset so that Medium keeps its meaning; `aggression` and `eagerness` are not
   redefined; the plan contradicted itself on `pacts`, `alliances` and `targetWeak`.
2. Code points: several controls had nothing to attach to (`armyVsGrowth`, `settlerCaution`, `repair`,
   per-opponent betrayal), some are duplicates (the attack-timing trio, `siegeBeforeStorm`), `wallRings` must
   be a switch. Economy is decided by the target multipliers in `ai_plan.dart`.
3. Missing for 3 to 4 players: maximum wars, target the leader versus the weakest, the stalemate timers,
   opportunism (group H), production capacity and architect count (later candidates).
4. Byte-identical old levels is achievable only if every new term is an exact identity at 0 and nothing else
   changes on the zero path. Silent breakers: extra `PathFinder` queries (the results depend on which queries
   ran earlier in the turn), extra unit creation (ids come from `GameRng.nextId`), extra `AiPlan.decide`
   calls (it writes to memory and already runs twice per turn), rewritten expressions (floating-point
   rounding). The determinism check must be extended: 500 or more rounds, all start distances, the new test
   opponents (turtle, rusher, erratic) and Hard v1 weights, and it must compare the number of drawn ids.
5. Training: shrink the network, add stage 0 (CMA-ES over constant offsets), paired fitness against the
   neutral network, an optimiser with momentum and a sigma schedule.
6. `AiControls` for non-neural controllers: key per-opponent controls by player id with a default entry;
   keep named, absolute settings for scripted controllers (the normalised vector is only the network's
   encoding); save a versioned list of control names with the weights (index order must not decide
   meaning); freeze one immutable snapshot of the controls per turn (both plan calls read them); allow
   discrete overrides (a target player or city, a rally point) because a stronger opponent needs commands,
   not only threshold bends; share the feature extractor between controllers; avoid global registries
   such as `externalKnobs` and `neuralOverride`; next to each zero test add a test that plus and minus one
   change something.

What the review could not check: runtime effects, how much any dial moves results, how early walls can be
researched. Those are what the sensitivity test and stage 0 measure.
