# Neural player v2: a wider control interface

Status: plan, not built. Written to be reviewed before any code.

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
5. The existing 14 dials keep their meaning for Medium's doctrines.

## 4. v1 today (for reference)

14 dials: aggression, caution, expansion, armySize, martialResearch, navalAirResearch, ranged,
siege, air, sea, pacts, alliances, targetWeak, eagerness (`strategy_knobs.dart`). Consumed in
`rule_based_agent.dart` (profile aggression and caution, +-0.4), `ai_plan.dart`, `training_module.dart`
(ranged share, siege count), `air_module.dart`, `fleet_module.dart`, `defence_module.dart`,
`research_module.dart`, `diplomacy_module.dart`. The network is queried every 3 rounds
(`NeuralAgent.interval`), the doctrine every 10. Hard = Medium's logic without its head start
(second settler, double start resources, +1 sight), doctrines on, network dials added on top.

## 5. v2 controls (about 44 outputs, each in [-1, 1], 0 = current behaviour)

The mapping to code is a plan: every row must be checked against the module when it is built.

### A. Doctrine mix (6)
Weights for balanced, rusher, turtle, boomer, skyAndSea, raider (softmax). The base dials are the
weighted mix of the doctrine dials instead of the single chosen doctrine. 0 (all equal logits)
must reproduce the chosen doctrine: implement as an offset on the chooser's logits.

### B. Economy (6)
foodShare, woodShare, stoneShare, ironShare (weights for what new workers produce; `economy_module`),
armyVsGrowth (share of income that goes to the army rather than buildings and upgrades),
upgradeEagerness (when `upgrade_module` upgrades; Medium upgrades by payback).

### C. Expansion and research (5)
expansion (pace of founding cities, exists), settlerCaution (how long a settler waits for an
escort or a safer site), researchMartial and researchNavalAir (exist), researchEconomy
(economy and library first).

### D. Military (8)
aggression and eagerness (split cleanly: pressure overall versus the edge needed to start a war),
attackTiming (earliest round and army size for a first strike), concentration (how big the group
is before it pushes, fewer trickling units), retreatThreshold (replaces the fixed 35 %), homeGuard
(share of the army kept at home), siegeBeforeStorm (siege weapons first when towers cover a
target), armySize (exists).

### E. Unit mix (4)
ranged (exists), siege (exists), air (exists), sea (exists).

### F. Defence (3)
towersPerCity (`defence_module`), wallRings (0 to 1: how much of the turtle behaviour of
`fortify_module`, rings around city halls and the library), repair.

### G. Per opponent (4 per opponent, for the 3 most relevant opponents, shared weights, see 7)
attackPriority (whom to fight first; replaces the global `targetWeak`), peaceWill, allianceWill
(replace the global `pacts` and `alliances`), betrayal (willingness to break an alliance or pact).

Existing dials that change: `aggression` and `eagerness` are separated as above; `pacts`,
`alliances` and `targetWeak` leave the global set and move into G. Every control gets a
sensitivity test (section 9): a control that does not move results is removed or rescaled
(for example +-0.4 on the profile is too timid).

Interaction with the quality work (`medium-quality`, `mediumNext`): its switches (library
target, guard size, campaign rules) are natural candidates for controls once that branch is
merged.

## 6. Cadence

The network is queried every 2 rounds and may set every control (v1: every 3). The doctrine
chooser still runs every 10 rounds. Between queries the modules use the held values. A network
forward pass is microseconds; a game round costs seconds, so the cadence is free.

Jumping controls are acceptable (decision: no smoothing by default). A smoothing option
(exponential average over the last values) is kept as a flag in case training shows that
flicker hurts. Feeding the previous controls back as input is optional and decided by an
ablation.

## 7. Network

- Input: today's 54 numbers (turn, cities, army, economy, research, buildings, air, 3 opponents
  with 7 numbers each, and more) plus, per opponent, library present, tower cover, reachability
  (is there a path, or walls), age of the relation; own library state; optionally the last
  controls. About 110 to 120 inputs.
- Hidden layer(s): 32 to 48 tanh units.
- Output: A to F from the main head (about 32 values).
- Per-opponent head: one small sub-network applied to each opponent's feature vector, with the
  same weights for every opponent, outputs the 4 values of G. This keeps the parameter count
  low and generalises to more opponents (the game allows up to 8) and to any order of
  opponents.
- Last layers start at zero: an untrained v2 equals plain doctrine play.
- Size: about 5,000 to 8,000 weights (v1: 2,222). Evolution strategies need more candidates and
  more games per generation as this grows; see 8.

## 8. Training

Same method as v1 (`tool/train_es.dart`: evolution strategy, antithetic pairs, centred ranks,
games run in parallel isolates, the same games for all candidates of a generation).

1. Stage 1: groups A to F trainable, G frozen at 0. Fewer effective dimensions, quicker
   first progress.
2. Stage 2: unfreeze G, continue from the stage 1 weights.
3. Opponents: veryEasy, easy, medium (twice), mediumRich, erratic, erraticRich, turtle, rusher; later
   `mediumNext`. Games of 2 to 4 players, any seat, near/medium/far start.
4. Schedule: round limits per generation by cycle (200, 200, 500, 200, 1000, 200, 200, 500, 300,
   1000 for the last digit 1 to 9 and 0), 5 games per candidate up to 500 rounds, 3 in marathons.
5. Fixed evaluation against a fixed opponent set (so the yardstick does not move) and against
   the neutral network; best network kept apart; checkpoints on `nn-checkpoints`.
6. Possible extension if evolution strategies stall at this size: a policy-gradient method or
   behaviour cloning from strong rule play (needs a separate tool chain; out of scope here).

## 9. Evaluation and the decision whether v2 is needed

At the acceptance tests after generation 20, 40 and 60 of v1:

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

## 12. Open questions for the review

- Is 2 rounds the right cadence, or should some controls (economy, research) be slower and
  others (retreat, concentration) faster, with separate heads?
- Is the proposed per-opponent selection (3 most relevant, by threat) the right one, or should it
  be all opponents with a shared head and a cap in the game?
- Should the doctrine mix replace the doctrine chooser or only offset it?
- Which controls are redundant or missing?
- Is evolution strategy the right method at 5,000 to 8,000 weights?
