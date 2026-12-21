> See [FINAL.md](FINAL.md) for merged gameplay and outstanding verification. This earlier handover records the starting point.

# Arsenal implementation: handover (2026-12-21)

The implementation of [ConceptArsenal.md](ConceptArsenal.md) was run autonomously by one coordinator session with implementing
subagents. The run was cut cleanly after stage 2 because the owner's token budget ran out. This file is everything a new agent needs to
continue. The concept stays authoritative (section 16 = plan, 12.7 = dependencies, Appendix A = code map, Appendix C = unverified facts).
Where code and concept disagree: read the code, correct the concept with a small doc change and a reason, never deviate silently.

## 1. Where things stand

The truth is the status table at the end of section 16 of the concept and the stage files in `stages/` (one exit checklist per stage,
boxes ticked only with evidence). Summary at the cut:

| Stage | State | Pull requests (merged) |
|---|---|---|
| 0 Guardrails, ArsenalSkill | done | 319-327, 329, 330, 333 |
| 1 Counter system, land counters | done (+ fix, see 4) | 334, 336, 338, 341, 343, 345, 354, 355, 357 |
| 2 Stealth core, submarines | done, two boxes open (below, section 4) | 358, 359, 364, 369, 375, 376, 377 and the closing record |
| 3 Era VI base | done (+ fix 352, 353) | 335, 337, 342, 346, 348, 350 |
| 4 Cyber warfare | done (+ fix 370) | 351, 356, 360, 361, 362, 365, 366, 367 |
| 12 Ladder IIIa | **stopped early: only the stage file is merged; 12.1 and 12.2 are DRAFT pull requests** (see 1a) | 368; drafts 373, 374 |
| 5-11, 13-16 | not started | |

### 1a. Open work at the cut

- **Stage 2, two open boxes** (marked in `stages/stage-02.md`, evidence in `analysis/stage-02-exit.md`): (1) the AI trains no submarine or
  destroyer in seeded games (covert move and destroyer wish are only unit-tested); (2) own concealed units are not drawn translucent and
  the submarine and destroyer have no manifest entry (capsule fallback). Stage 2 has had **no stage-level Opus review**.
- **Stage 12, two DRAFT pull requests, tests green only on the agent's machine, CI not seen**:
  [373](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/373) (12.1: seven units, four technologies, area attack, D-60:
  heavy tank 34/13/220, mechanised infantry cost 270) and [374](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/374)
  (12.2, stacked on 12.1: carrier hangar in `game_core`, `carrier_hangar_test`). Left over: 12.1 `golden --check`, determinism procedure,
  CI, merge; 12.2 the app lines and the `mastery_test` pin; 12.3, 12.4 (with the tournament measurement) and the closing record are not
  started. Commands and boxes: `stages/stage-12.md` and `stages/stage-12-handover.md`. Rebase both on the newest `origin/main` first;
  take the next free decision ids (ranges collided before: D-60.. and D-70.. exist).
- **Counter AI is weaker than no counter AI (D-72, found by the stage-1 fix, PR 371):** Hard with `ArsenalSkill.advanced` against Hard
  with `none` scores 0.425 and is behind in 85 of 100 games; the agent's diagnosis is the ordering in `CounterPicker.rank`, not the
  air-matchup fix. The adjacent-level tournament gate cannot see this. **First task for the next agent:** read D-72, fix the ranking,
  re-measure same-level advanced vs none until it is at least even (tool command in `stages/stage-01.md`), then run the stage-level review.
- Stage-level Opus reviews are still missing for stages 2 and 12.

Open pull requests: list them with `gh api "repos/ChristianScheub/Flutter_StrategyTown/pulls?state=open"`
(draft PRs are unfinished work: read their body, then continue on their branch). Do not close and reopen PRs.

## 2. What to do next (order from 12.7)

1. Finish whatever the draft PRs and `stages/stage-02.md` say is open (stage 2 first: it unlocks most of the rest).
2. Then, as dependencies allow: **5** (needs 2, 3), **10** and **11** (need 0, 1, 2), **9** (needs 2, 5), **13** (needs 2, 12),
   **6** and **7** (need 3, 5), **8** (needs 5, 7), **14** (needs 3, 4, 7, 12), **15** (needs 4, 6, 8, 14), **16** (needs 10-14).
   Stage 12 only needs 0 and 1. Stage 15 touches the coordination zone (K-22): read the newest `origin/main` first.
3. After the last stage: the final figures are asserted literally by the **last stage to merge** (122 technologies, 82 unit types,
   19 roles, thresholds 9/10/8/11/13; `era_rules_test`, `unit_specs_table_test`). Count pins are relative until then.

## 3. How the run worked (reuse it)

- One agent per stage, one pull request per item of the stage row of section 16 (`<n>.0`, `<n>.1`, ...), each from a fresh
  `origin/main` on `claude/arsenal-stage-<n>-<topic>`, in its own git worktree under `/home/user/wt/<name>` (never run git in a
  shared checkout). SDK: `. tool/sdk_env.sh` from the repo root (Flutter 3.50.3, Dart 3.14.3 in `/opt/flutter`, installs if missing).
- First PR of a stage: `stages/stage-<nn>.md` (exit checklist as boxes, copy the format of `stage-04.md`). Last PR: closing record
  (tournament/measurements, status row in section 16, ticks).
- Merge (merge commit) when tests and the **web build** are green. The mobile jobs (`ipa`, `apk`) are ignored by the owner's rule.
  The `determinism` job is red only on a pull request that changes games on purpose and says so in its description.
  A pull request takes about 30-45 minutes of CI. Four agents on four cores is the limit; run tests sequentially per agent;
  never use a broad `pkill` (other agents' test runs share the container).
- Gates per pull request (stage files name the commands): `dart test` in `packages/game_core`, `flutter test` in `flutter_app`,
  analyzer not above the baselines (114 and 79 findings), `tool/determinism_base_vs_head.sh` and `determinism_head_twice.sh`,
  golden checks. Never skip, disable or quarantine a test; no empty commits; no force-push except `--force-with-lease` on your own
  merged branch.
- **Review rule that paid off:** after each finished stage one read-only Opus review over the merged diff (agents often have no
  subagent tool, so the coordinator spawns it). It found a real major defect in every stage reviewed (stage 1: AI strength
  comparisons counted unhittable aircraft as zero; stage 3: technology trade value ~8x the research cost in era VI; stage 4:
  cryptography attribution inert without deep diplomacy). Fixes went in as small follow-up pull requests. **Stage 2 and stage 12
  have had no stage-level review yet.**
- Decision ids in section 9 of the concept: take the next free id (`grep -o "D-[0-9]*" | sort -n | tail -1`); parallel agents were
  given separate ranges (D-50.., D-60.., D-70..) to avoid duplicates, so check for duplicates when you rebase.
- Conflict zones with the parallel scenario session (map, start/setup, `game_state`, `game_screen`, workflows, `pubspec.yaml`,
  `models.dart` exports): minimal one-line edits, announced in the PR description. Stages 1, 2, 7, 9, 10, 11, 12, 13 add technologies
  of eras I to V: the PR description tells the scenario session which ids arrive and which thresholds move (K-19).
- Rules of the repo owner that still apply: no feature flags, no `implemented:false`, no old-save compatibility (D-17); units and
  technologies go straight into the central game, scenario-neutral (D-24); no new callers of `EuropeStartService`, `NationView`,
  `nationIndexAt`, `europe_*`, `TileMap.scenario`; no new direct `TileMap(...)` calls; do not change what the start draws from
  `GameRng`; no `package:game_core/game_core.dart` import inside `game_core/lib/src`. Repo docs and code comments in English.
- Pull requests only through `gh api` REST (no GraphQL, no `gh pr`); name a PR with a markdown link and the full URL.
  The sessions used `merge_method=merge` (the repo history uses merge commits).

## 4. Decisions and open points the owner should look at

- **D-45** (stage 3): the era-VI pace box was measured wrong; "within 80 rounds" became 120 (1 of 10 vs 10 of 10 games).
- **D-46 / D-47** (stage 3 + fix): era VI base costs are about half of an era V technology (1/20 of the first design); the AGI cost
  estimate fell from about 15 M to about 0.85 M per resource, and era VI technologies got their own trade factor (75). D-46 was edited
  in place after acceptance (flagged). **Stage 15's balance run (K-21) must show that the research victory is reachable in a long
  game and not before a stated round count; "no victory before round 300" is an unmeasured proposal.**
- **D-42 / D-43** (stage 1): the neural-score freeze covers the research inputs and `stats.total`; inputs that read live history
  scores still move (accepted limitation of the unretrained network, Q-05, K-05).
- **D-48 / D-49 / D-70** (stage 4): the hack slows technology research only (not mastery); the hacker is stored in
  `PlayerResearch.hackedBy` and shown to a victim with cryptography whether or not deep diplomacy is on.
- Stage 1 fix (finding: AI counted unhittable aircraft as zero strength) and its same-level advanced-vs-none measurement: see
  `stages/stage-01.md` for whether it was merged or is a draft pull request.
- **Stage 2** (D-50, D-51; record `analysis/stage-02-exit.md`): the submarine costs 420 (about a cruiser), check (b) of `counter_matrix`
  does not count the types of a role that the unit hard-counters; one stealth scan serves every viewer of a state. **Open, with how
  to continue** (`stages/stage-02.md`): (1) the Hard levels research the submarine line and wish for destroyers, but the fleet never
  trains a submarine or a destroyer in 12 seeded Hard games (`ai_units.dart --mix`, roles `submarine` and `escort` 0.0), so the covert
  move and the destroyer wish are unit-tested and never seen in a game: let `FleetModule` train one submarine for `crossesCovertly`
  levels once `submarines` is known, then regenerate `golden.json` and measure the gate again; (2) own concealed units are not drawn
  translucent and the submarine and destroyer have no manifest entry (the 2D painter draws ships). No stage-level review of stage 2 yet.
- Not done as written, by design: the advisory three-run test-time medians; the attack helicopter and data centre use fallback
  models (capsule, `warehouse.glb`); counter lines only in the large foreign card.

## 5. Prompt template for a stage agent

> You implement STAGE <n> ("<title>") of the accepted concept `docs/concept/arsenal/ConceptArsenal.md` (authoritative; read section 16
> rules, the stage rows and checklist, the parts of section 6 the stage names, 12.7, and the finished stage files for the format and
> the decisions found while implementing). Implement ALL of it as separate pull requests exactly as section 16 splits it, in
> dependency order, rebasing on the newest `origin/main` before every merge. Work in your own worktree `/home/user/wt/stage-<n>`
> (`. tool/sdk_env.sh`), branches `claude/arsenal-stage-<n>-<topic>`. Rules: section 3 above. Include the AI minimum (D-14,
> `ArsenalSkill.none` exactly as before), tests, docs, UI (capsule/generic fallback is fine for missing models), the stage file, and
> the closing record with the status row. Final report under 250 words: merged PR links, boxes ticked, measurements, ignored checks,
> concept corrections, anything not done as written.

Then, when the stage is merged, start one read-only Opus reviewer over the merged diff (the review prompts of this run asked for:
correctness against the concept, determinism risks, vacuous tests, conflict-zone edits, balance arithmetic; output a ranked list with
severity, file:line, failure scenario, smallest fix, and a verdict), and fix its findings in one small pull request.
