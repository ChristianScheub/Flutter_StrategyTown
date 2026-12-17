# Autopilot hub, Research, Architects, Training: integration notes (v3)

Design only, nothing here is implemented. Pictures are in this folder (`screens.html` renders them, `shot.js` takes the PNGs). The Workers screen is designed separately in `../v2/`; this folder reuses its look (`base.css`, `wa.css`) and adds `v3.css`.

| Picture | What it shows |
|---|---|
| `h01` | Game menu (phone): "Autopilot" replaces "Auto-upgrade" and "Worker autopilot" |
| `h02`, `h03` | Autopilot hub, phone and desktop |
| `h04` | Round report with the new sources and the reason of every line |
| `r01`, `r02` | Research autopilot, phone (top and scrolled) and desktop |
| `r03` | The tech tree with the autopilot strip, a "NEXT" tag and a queue note |
| `a01`, `a02` | City panel, new "Plan" tab, Build section (phone) and Build next to Train (desktop) |
| `a03` | Add a build job, and the goals of a city (phone) |
| `a04` | Architects settings (phone, top and scrolled) |
| `t01`, `t02`, `t03` | Training: phone list, desktop "Add a training line", first use and barracks line (phone) |

All numbers in the pictures that describe a running game (store, "12 of 30 iron", "5 jobs in 3 cities", rounds left) are **examples**. Costs, limits and names come from the code where marked "(code)".

---

## Rules that hold for every area

These come from the owner and are shown in the hub (`h02`, `h03`):

1. Off by default. One switch per area; the area keeps its settings when switched off.
2. A unit or building the player handles by hand is left alone.
3. Everything goes through the ordinary commands (`dispatch`), so costs, rules and the recording see what a click would give. The round report lists every action with its reason.
4. Nothing is limited per city unless the player sets a limit.
5. No stock targets ("keep 8 spearmen"). Queues, rules and goals only.

---

## A. Autopilot hub

**Where it lives today (code):**
- `lib/screens/game_screen.dart`, the popup menu: `PopupMenuItem` with `value: 'auto_upgrade'` (key `menu-auto-upgrade`, around line 1438) and `value: 'worker_autopilot'` (key `menu-worker-autopilot`, around line 1448); the handler is the `switch` near line 1302 (`AutoUpgradeSheet.show`, `WorkerAutopilotSheet.show`).
- `lib/widgets/worker_autopilot_sheet.dart` (modal bottom sheet, 123 lines) and `lib/widgets/auto_upgrade_sheet.dart` (147 lines).
- State: `autoHarvestProvider` (`services/auto_harvest/auto_harvest_provider.dart`, holds `WorkerAutopilot`) and `autoUpgradeProvider` (`services/auto_upgrade/auto_upgrade_provider.dart`, holds `AutoUpgradeSettings`).

**What changes:**
- Menu: the two entries become one `PopupMenuItem(value: 'autopilot')` with the label "Autopilot" and, when anything is on, a small "3 on" pill (today the label gets an "(on)" suffix; see `h01`).
- New `AutopilotHubSheet` (suggested file `lib/ui3d/hud/autopilot_hub.dart`, HUD style like `diplomacy_3d.dart` / `stats_3d.dart`, not the plain Material sheet). Five rows: Workers, Upgrades, Architects, Training, Research. Each row: icon, name, state line, switch (hit area 56 px wide, separated by a hairline), chevron. Tapping the row opens that area's screen; tapping the switch toggles it.
- "Stop all": phone at the bottom (thumb reach), desktop in the header. It sets one hub flag `paused`; every area keeps its own `on` value, so "Resume" restores exactly what was on. While paused the hub shows a gold "Paused · Resume" strip and the runners do nothing.
- Area screens: `WorkerAutopilotSheet` is replaced by the v2 screen; `AutoUpgradeSheet` is re-skinned and gets the same header and switch; the three new screens are below. All five open from the hub and have a back/close that returns to the hub.
- State lines (examples): Workers "Lumberjacks: build · Farmers: harvest" (from `WorkerAutopilot.modeOf`), Upgrades "Off" or "Farms, mines, camps · back in 20 rounds", Architects "5 jobs in 3 cities · 1 architect free", Training "3 queues active · next round 200 food", Research "Goal: Era III · Archery, 2 rounds left". The "Last round" line on desktop comes from the round report notices.

**New:** `AutopilotHub` settings object (`paused`, per-area `enabled`), the hub widget, `autopilotCount` for the menu pill.

**One data change to flag:** `AutoUpgradeSettings.isOn` is `types.isNotEmpty`; there is no separate switch, so "switch off but keep my settings" does not exist yet. The hub switch needs either an `enabled` field (migrate: `types` non-empty means enabled) or the hub remembers the last types.

**Storage:** hub flags in the app, next to the save, like the existing autopilot data: new key `auto_hub_<saveKey>` in `AutoHarvestSave` (same pattern as `auto_upgrade_` and `auto_workers_`: a static `toSave` callback and a `pending…` value for the game screen).

**Commands:** none of its own.

---

## B. Research autopilot (`r01`, `r02`, `r03`)

**Rules used (code):** research runs in universities, one technology each (`ResearchRules`, header comment). `StartResearch(universityId, techId)`; a university can only have one at a time (`ActionError.universityBusy`). A city may hold 1 university, 2 from Lv 3 (`CityArea.universitiesFor`), libraries 3 per player (`build_rules.dart`). The era gate is 60 % of the era plus a key technology (`Technology.eraProgress`, `eraKeys`). Catch-up for technologies a rival or ally has: shown in the diplomacy window as "−30 % time". `EraView.recommended(state, me)` is the star in the tree (`ui3d/hud/era_view.dart`, used by `tech_tree_3d.dart`). `ChooseEraGift(line)`, `BuyMastery(line)`; mastery lines are `infantry, ranged, cavalry, siege, fortification, armour, navy, air` (`MasteryLine`); a mastery level uses a free university like a technology (comment on `BuyMastery`).

**Options, and what I kept (fewer, better):**

| Option | Default | Why it earns its place |
|---|---|---|
| Autopilot (switch) | off | Owner rule. |
| What to research: Recommended path / Reach an era (II to V) / Reach one technology | Recommended path | The three questions a player actually has. "Recommended" costs no thinking and is what the tree already shows; an era or one technology is for players with a plan. For a technology, its prerequisites come first. |
| When several fit, prefer: Balanced / Economy / Defence / Military | Balanced | Only breaks ties; the goal always wins. Four values map to the technology categories already in the tree (Economy, Science, Land military and so on). |
| Rival or ally technologies: Prefer them / Treat the same | Prefer | They are cheaper (−30 % time). One switch, one sentence. |
| Era gift: Ask me / Pick for me | Ask me | A free choice with a lasting effect: ask by default. "Pick" uses the same rule as the dialog's advice (`EraGiftDialog.recommended`: the line with most units). |
| Buy mastery levels (switch) + "Line first" | off, "Most used" | Mastery uses a university slot, so it competes with technologies; the player should choose. |
| No university free? Build more | off | A shortcut to the Architects area, not a second implementation (see below). |

**Dropped on purpose:**
- "Fill every free university": that is the whole point of the area, so it is a fact (subtitle on the master row), not an option.
- "Keep N universities free for me": any university the player starts by hand is already left alone (rule 2); a count would be a limit nobody asked for.

**"Build more" is one stored flag, two doors.** The switch on the research screen and the goal "Research buildings" in the Architects area (`a03`, `a04`) are the same setting; the research screen only shows it, with the live numbers (Libraries 1 of 3, Universities 1 of 1 and why). Storing it twice would let the two screens disagree. It only does something when the Architects area is on; if not, the row shows "Architects are off. Turn on?".

**Status and preview.** "Researching now: Archery, 2 rounds left of 4, 1 of 1 university busy, next: Medicine" and a three-line "Next up" list, each with a reason tag (recommended, era key, catch-up). The list is a forecast: the runner's planner is run without giving commands. It can change when a rival learns something or money runs out, so the list says "preview, can change".

**Tech tree (`r03`).** A strip in the header row of `tech_tree_3d.dart` (there is free room right of the era chips) shows "Autopilot · Recommended path" with the switch; the technology the autopilot will take next gets a "NEXT" tag; the running one gets "AUTO · catch-up"; the disabled "Research · 4 R" button gets a note under it ("Medicine starts by itself when Archery is done"). A technology started by hand is not touched.

**New / extended:** `ResearchAutopilotSettings` (goal enum + era or tech id, preference, preferRivalTechs, eraGift mode, masteryOn, masteryLine, buildMore is delegated), `ResearchAutopilotRunner` (planner + executor, `services/autopilot/`), `ResearchAutopilotScreen`. Extends `tech_tree_3d.dart` (strip, tags) and `era_gift.dart` (when "Pick for me" is on, the dialog is skipped and the pick is reported).

**Storage:** `auto_research_<saveKey>`, same pattern as above.

**Commands the runner gives, at the start of the player's turn, after the other areas that spend money in the order below:** `StartResearch(universityId, techId)` for every free university; `BuyMastery(line)` when mastery is on and a university would otherwise be idle; `ChooseEraGift(line)` when "Pick for me" is on and a gift is waiting. Selection reuses what the tree already computes (recommended technology, `ResearchRules.available`, `turnsFor`); `agents/rule_based/research_module.dart` (computer players) is a reference for a priority list, not something to copy.

---

## C. Architects per city (`a01` to `a04`)

**What an architect builds (code, `build_rules.dart` `_buildSpecs`):** defensive tower, wall, library, university, sawmill, mill, mason's lodge, market, fortress, harbour, airfield, flak tower. Housing and city growth are separate city actions and are not part of the plan (said on the settings screen). Base costs from `baseBuildingCosts` (tower 60 stone 30 wood 20 iron; wall 40 stone 10 wood; library 100 wood 80 stone 20 iron; university 120 wood 100 stone 60 iron; sawmill 80 wood 30 stone). Tech gates come from `buildingRequiresTech` (sawmill: sawmilling, mill: milling, mason's lodge: quarrying, market: trade, fortress: fortification, harbour: shipbuilding, dam, airfield: flight, flak tower: anti_air). Zone limits from `BuildRules.zoneError` (university: 1 per city, 2 from Lv 3).

**Where the per-city plan lives.** City panel = `ActionPanel3D` (`ui3d/hud/action_panel_3d.dart`, state `_ActionPanel3DState`); the "Details" button (phone: the tune icon) toggles `_details`. The tile strip (Settler, Farmer, Lumberjack, …) is what the owner sees today. Proposal:

- A tab row under the header, only for an own city: **Actions | Plan (n)**. "Actions" is today's strip, unchanged. "Plan" is new; the number is all lines of that city (build jobs plus training lines). "Details" stays where it is.
- Inside Plan, on a phone a two-way switch **Build | Train**; on desktop (the panel is about 760 px wide, grown to about 980 for the plan) both sections stand side by side, so one look shows the whole plan.
- The panel grows upward on open (it is bottom-anchored today); closing returns to the normal height.

**One "Plan" area with two sections, not two tabs.** Reasons: (1) the phone header row has no room for a third tab next to the close and details buttons; (2) both lists draw from the same store, so one "Next round" summary that covers both is the honest number; (3) both are the same pattern (ordered lines, status, Add, a rule) so one list widget serves both; (4) the question "what should this city do next?" is one question. The cost: the Build/Train switch is one more tap on a phone; the tab count (7) tells the player there is something in the other section.

**Build plan lines (`a01`, `a02`).** Row: drag handle, building icon, name with detail ("Tower ×2 · front side"), status line, cost, ⋯ menu (move to top, skip, remove). Reorder by drag, or "move to top" in the menu (drag is hard on a phone). A "goal" tag marks lines a goal added. Status values: *Architect on the way*, *Building*, *Waiting for stone/wood/iron (have of need)*, *Waiting for a free architect*, *Queued*, and a red one for a line that cannot work (no site, lost, needs a technology). "Add job" opens a sheet (`a03`, left) that lists only what is possible in this city now, with cost; what is not possible is listed below, greyed with the reason ("City limit: 1 of 1", "Needs Trade"), because a player who sees why a thing is missing does not think the game is broken. A tower row opens a count and a place ("Front side / Anywhere / Wall side"), a wall opens a ring, the others add at once. A "Goals" row (`a03`, right) switches goals on per city: Research buildings (libraries up to 3, universities up to the city limit), Towers (N, plus a wall ring when at war), Economy (sawmill, mill, mason's lodge, market as researched), Coast and air (harbour, airfield, flak tower as researched). Each goal says what it would add now. A goal adds lines at the end of the queue; the player can reorder or skip them.

**Where an architect builds a line.** `BuildWithUnit(architectId, type)` builds where the architect stands, so the runner has to pick a site, send the architect (`MoveUnit`, the same walking `send_build.dart` / `auto_travel_service.dart` already do for "Travel and build") and give the build command on arrival. Site choice ("front side", wall ring) can start from `agents/rule_based/front_builder.dart`, `defence_module.dart` and `fortify_module.dart` and from `WallChain` / `wall_plan_3d.dart`. I did not read these in enough depth to promise they can be reused as they are; treat site choice as the largest piece of work in this area.

**Architects settings (`a04`), reachable from the hub:** master switch; status; money kept in the store; at war defence first; what to do when no architect is free; ask before an expensive job; goals for every city (a starting point); the cities list (on/off per city, tap opens that city's plan).

### Architect options: what I recommend and why

| Option | Default | Why |
|---|---|---|
| Architects autopilot | off | Owner rule. |
| Money kept in the store: 0 / 10 / 25 / 40 % | 25 % | Same share Upgrades keeps today (`AutoUpgradeSettings.reserveShare`), so building and training never starve each other; the player can lower it. Applied to what the store held at the start of the round, like the upgrades. (Upgrades has it fixed; showing it as a choice here is new, and Upgrades could take the same choice.) |
| At war: defence first | on | Towers and walls jump the queue only while someone is at war with the player; without it a library can take the stone a tower needs. Only towers and walls move; the player's order is otherwise kept. |
| No architect free: Wait / Train one (55 food, code: city centre price) | Train one | A job that waits forever for an architect is the commonest way the plan would feel broken. A new architect is free until the next job, so the count follows the number of parallel jobs. "At most N" is available but empty (no limit, per the owner). An architect costs upkeep (1, `UnitSpec`); this is why it is visible, not hidden. |
| Ask before an expensive job (cost above N) | off (400 as the first value) | The player queued the line or chose the goal; asking every time is noise. For the few big ones (fortress 150 wood 250 stone 80 iron) it is a good safety net, so it is one switch away. The question appears in the round report with Build it / Skip (`h04`). |
| Goals for every city | all off | "Off by default". A city's own plan can differ; the settings row is only the starting point for plans created later. |
| Per city: on / off | follows the hub | The only per-city override worth having. Reserve, war rule and ask-limit stay global: a per-city copy of each would triple the settings for little gain. |

**New:** `ArchitectSettings`, `BuildPlan` per city id (list of `BuildJob`: type, count, place, source = player or goal name, progress), `ArchitectAutopilotRunner`, `ArchitectsScreen`, `ui3d/hud/plan_panel.dart` (the Plan tab: `BuildPlanView`, `AddJobSheet`, `GoalsSheet`).

**Storage:** `auto_architects_<saveKey>` (settings and plans by city id). Plans survive a load; a plan line whose city is lost is dropped and reported.

**Commands:** `MoveUnit`, `BuildWithUnit`, `TrainUnit(cityCenterId, architect)` when "Train one" is on, `Demolish` never.

---

## D. Training queue per city (`t01` to `t03`)

**Rules used (code):** `TrainUnit(buildingId, unitType)` (`training_rules.dart`) needs a `UnitTrainer` building, the unit researched (`ResearchRules.canTrain`), the cost in the store, and for boats a free water tile. The buildings and what they train, from the code:
- **City centre:** settler, farmer, lumberjack, miner, commander, architect (food prices 100, 50, 40, 60, 70, 55); mercenary needs its technology and iron.
- **Barracks:** archer, soldier troop, rider, battering ram, musketeer, dragoon, cannon, tank, and knight from Lv 3 (each needs its technology).
- **Fortress:** archer, soldier troop, musketeer, knight.
- **Harbour:** scout boat, fishing boat, warship, cruiser, minelayer, minesweeper, galleon, flak cruiser.
- **Airfield:** scout plane, fighter, bomber, transport plane, patrol bomber, paratrooper.
There are no stable, workshop or shipyard buildings in the code: horsemen and siege engines are trained in the barracks, boats in the harbour. The pictures use these real names ("Soldier Troop" is the in-game name; the owner's "spearman" is not a unit type).

**Plan lines (`t01`).** "3 × Soldier Troop · Barracks", "2 × Commander · Town centre", "1 × Settler every round, until 6 cities". A line is either a count done once or "every round" with an end (until N cities, for N rounds, or none). A line trains from the first able building of the city, or from a chosen one. Status values: *Next round*, *Waiting for iron (12 of 30)*, *2 of 3 trained*, *Paused (at war only)*, *Done* (the line then disappears next round). The handle and ⋯ menu are the same as for build jobs.

**Rule row (per city, applied to all its lines):** Train: Now / If affordable / At war only; Keep in store: 0 / 10 / 25 / 40 %; "Per building a round": No limit (see open question 2). On a phone the third control sits behind a "more rules" row to keep the list on screen; on desktop all three show (`a02`).

**"Next round" summary:** units and total cost, what is held back and why, and "25 % of the store stays". Computed by the same planner the runner uses, without giving commands, so the preview is the plan.

**Add a line (`t02`, `t03`).** Opens grouped by building (Town centre / Barracks / …). Only what the building can train now is offered, with cost. A row opens a count (or "every round, until …") and Add. The rest is behind "11 locked by research or buildings · Show why", greyed with the reason ("Needs Archery · 2 rounds left"). Locked units cannot be queued (see open question 3).

**First use (`t03`, left).** An empty Plan tab explains in one sentence what a line is and that nothing happens until one is added, shows "Add line", and three examples that can be taken with one tap ("3 × Soldier Troop", "1 Settler each round until 6 cities", "1 Architect when none is free"). The last one is the same rule as the Architects option "Train one" and is stored there, not twice.

**New:** `TrainingPlan` per city (`TrainLine`: unit type, count, mode once/every round, end rule, building id or any, progress), `TrainingSettings` (rule row values per city), `TrainingAutopilotRunner`, `TrainPlanView` and `AddLineSheet` in `plan_panel.dart`, `TrainingScreen` (hub, with the area switch and a list of the cities and their line counts).

**Storage:** `auto_training_<saveKey>`.

**Commands:** `TrainUnit(buildingId, unitType)`, one per unit, in line order. Settlers are trained here; founding the city (`FoundCity`) stays with the player (and the existing founding helpers).

---

## UI-technical approach, in plain words

- **Look.** Every new screen is built like the real diplomacy and statistics windows: dark panel with a thin gold rim, gold title, round close button, pill tabs and chips, 44 px minimum touch height. The mocks use `hud_style.dart` colours and the screenshots as backdrops. No white and green sheet styling.
- **One list widget, three lists.** Build jobs, training lines and the research preview share one row look (handle, icon, name, status, cost, menu). Write it once.
- **Plan = thinking part + doing part.** For each area write one pure function that takes the game and the settings and returns the list of commands it would give. The runner executes that list at the start of the player's turn (like `AutoUpgradeRunner` does with `AutoUpgradeResult.run`); the screens call the same function to show "Next round" and "Next up". That keeps the preview and the real result identical and makes the logic testable without any widget.
- **Order of running** (suggested, not decided): Workers, Research, Architects, Training, Upgrades; each area leaves its reserve untouched, and Upgrades goes last because it already keeps a quarter in the store. "Stop all" skips all of them.
- **Settings live next to the save**, not in the game state: one JSON per area under its own key (`auto_hub_`, `auto_architects_`, `auto_training_`, `auto_research_`), written by `AutoHarvestSave.saveFor` and read back through the same `pending…` hand-over the game screen already uses. A save without them loads as "everything off". Old saves change nothing.
- **Round report.** `AutoNotice` has a unit id, a kind and a text. It needs an optional `reason` (shown as the second line) and new kinds (architect built, trained, research started, needs you). "Needs you" items that carry buttons (Build it / Skip) are new `ReportEntry` variants. The existing "needs you" and "done" sections in `round_report.dart` stay.
- **Phone and desktop.** On a phone the hub and the area screens are full-width windows; the Plan tab is a panel that grows upward with the Build | Train switch. On desktop the windows are 800 to 1000 px wide with two columns, and Plan shows Build and Train side by side.
- **Not touched:** game rules, formulas, commands, the save format of the game itself.

---

## What I verified, and what I could not

Verified in the code: menu entries and handler lines in `game_screen.dart`; the existing storage pattern in `AutoHarvestSave`; `AutoUpgradeSettings` (reserve 25 %, defaults); the command list and fields (`TrainUnit`, `StartResearch`, `BuyMastery`, `ChooseEraGift`, `BuildWithUnit`); building and unit lists per trainer; tech gates for buildings; the university and library limits; base building costs; city centre unit prices; era key and 60 % gate; `EraView.recommended`.

Not verified or only partly:
- **A per-building-per-round training limit.** I found none in `TrainingRules.trainUnit` or the executor; the only cap I found is the computer players' own per-turn limit in `training_module.dart`. The pictures therefore show the limit as an optional, empty setting.
- Whether towers and walls have a technology gate through `ResearchRules.canBuild` (the explicit table `buildingRequiresTech` does not list them).
- Real unit costs in the barracks (`_unitTypeCosts` was not read): "100 food, 30 iron" for the Soldier Troop is an example. Building costs shown are base costs; research can change them (`ResearchRules.buildCost`).
- Technology names beyond Era I in the research preview ("Ironworking, era key" comes from its description in `technology.dart`).
- Reusability of the computer players' site-choice modules (see C).
- All pictures are mock-ups drawn over real screenshots; the backdrops show the game's test stock (3000k) while the plan examples use small numbers.

---

## Open questions (6)

1. **Who gets the money first** when several areas want it in one round? Suggested: Research, Architects, Training, Upgrades, each leaving its reserve. Is that the order you want, or should training come before building?
2. **Units per building per round:** the brief says a limit exists, but I could not find it in `TrainUnit`. Is it something to add (as a setting that defaults to no limit), or does it live somewhere I did not look?
3. **Queue a unit that is not yet researched?** The pictures say no (it appears locked with the reason). The alternative is a line that waits for the technology, which is nicer for a research-then-train plan but makes "what can be trained now" less strict.
4. **Goal "Towers N"** counts the towers already standing (it adds up to N). That is a kind of stock target, though for buildings, not units. Keep it, or make goals add a fixed number of new jobs once?
5. **Defaults when an area is first switched on:** should "Train one architect when none is free" and "Build more libraries and universities" start on or off? I chose on and off.
6. **Upgrades switch:** OK to change the Upgrades settings so that it has its own on/off flag (so "switch off, keep settings" works in the hub)?
