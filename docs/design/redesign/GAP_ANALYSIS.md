# What the first hybrid dropped (checked against the code)

The first function map was made from what is visible on the first screens. This list comes from the code (`flutter_app/lib/ui3d/hud`, `widgets`, `screens`, `services/autopilot`). "Lost" means: no place in the first hybrid. "Thinned" means: the entry exists but the depth is gone.

| Area | What the game has today | First hybrid | Verdict |
|---|---|---|---|
| Statistics | 7 tabs: Overview (ranking by total score, split into economy, military, cities, buildings, research), Economy (4 resources, production and share, income statement, production per round for every player, all resources), Military (army by strength, civilians vs military, kills and losses), Buildings (cities and buildings, own buildings by type, own units by type), Research, Timeline (share of score, production, army, cities per round as graphs), Events (weather and event history) | one row "Statistics" | **lost** |
| Autopilot | 3 modes; Full: level, play style, hand back at round N, round digest (confirm, run 5 rounds, take over); 7 areas each with its own window: Workers (per unit type, taken over, give back), Research (goal, era, tech, preference, rival, era gift, mastery, more libraries), Architects (reserve, defence first, train architect, off cities, build orders with sites), Training (order queue: unit, count, every round, until N cities, when, reserve, per city), Upgrades (building types, payback limit, per round), Repair (scope), Rotation (retreat below, return at); order of the money | 7 switches | **thinned** |
| Diplomacy | rivals with era comparison; pact, alliance, war, end deals; opinion, forecast, "what would help", expected reactions; deal builder (payments, trade every round, border guarantee, share sight, technology deals, chance); counter, accept, decline; deals in force; era gift | one card, two buttons | **thinned** |
| Research | Research and Mastery tabs; era chips 0 to V; filter; recommended; research autopilot; gate bar; tree lanes; details with cost and time; research slots; mastery (buy, recommended, what the words mean); era view and era gift | tab with tree | mostly kept; mastery, slots and gift missing |
| Army | army overview (busy, ready, garrison, on the way to build, send guard, stop all marches), reminders, march cards, send-build sheet (on arrival), troop panel (also attack with, units to send, ranks), fight preview, jump to rival capital | only the badge on END TURN | **lost** |
| City and units | train, upgrade, Plan (architects auto place or pick on map; training every round or keep in store), market, self-repair, tear down, lay sea mine, wall and dam plans, found city and its confirms, auto-harvest, auto-explore, travel route, unit settings | Train, Build, Info, Upgrade | **thinned** |
| Map | minimap, world overview, jump to rival capital, jump to settler, zoom, defence view, explore marks | minimap, Defence, World map | kept; jumps need a place |
| Menu | new game dialog, save and load dialog with slots, quick save, load last autosave, multiplayer setup, manage players, switch player, AI difficulty dialog, recording, 3D map, main menu, how to play, first steps, options | tiles in More | kept |
| Round | round report, weather and event report with decisions (drought coming, ruin found), era banner, promotion banner, research-done banner, game over | report sheet | events and decisions missing |
| Keys | Enter end turn, Esc clear selection, R research, C first city, T defence view, N next unit, D diplomacy, S statistics | invented keys on the desktop mock | wrong |

## The fix (kept inside the hybrid)

1. **Empire is the whole statistics window.** Its tab strip scrolls: Overview, Economy, Military, Buildings, Research, Timeline, Events (only when events are on), Eras. Nothing from the 7 tabs is removed; the graphs stay.
2. **Autopilot is a page with a row per area.** Each row shows its current setting in one line and opens the full window of that area (the windows exist today). Mode, Full settings, the order of the money and the round digest stay on the first page.
3. **Diplomacy:** list of rivals, a rival opens its own page with Overview, Deals and Details tabs; the deal builder is a page.
4. **Army:** the badge on END TURN opens the army overview; "Army" is also a tile in More.
5. **City and unit cards** keep every action: chips for Build, Plan, Market, Info, Upgrade and a ⋯ menu for self-repair, tear down, sea mine, wall and dam plans.
6. **Keys** are the real ones: Enter, Esc, R, C, T, N, D, S.
