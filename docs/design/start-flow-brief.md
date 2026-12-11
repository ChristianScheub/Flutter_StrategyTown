# Start flow: design brief

The design page is `docs/design/start-flow-design.html` (open it in a browser: desktop and phone mockups,
the new game screen, the rival sheet, load game, edge states). It went through two rounds of independent
design review (desktop and phone, looked at rendered).

## What it is
A real start screen in the look of the 3D interface (dark see-through panels, thin gold rim, over a landscape):
Continue (newest autosave or quick save), New game, Load game, How to play, Options. New game lets the player set
the world (rivals 1 to 8, start distance, starting zoom) and, for every rival, the **difficulty** and the
**playstyle**.

## Decisions
- The top level is called **Adaptive AI** (a trained network that adapts its playstyle). It plays differently from
  Hard rather than harder: it has no bonus start.
- There is **no quick start** as the standard path. The full setup is the way; setups (First game, Mixed table,
  Last setup) are optional shortcuts.
- A **playstyle can only be chosen for Medium, Hard and Very hard** (the levels that play doctrines). Very easy
  and Easy play their own way; the Adaptive AI adapts by itself.
- One **rival sheet** holds difficulty and playstyle together (a dialog on a wide screen, a bottom sheet with two
  tabs on a phone).
- The difficulty list shows a challenge meter and an honest **Bonus start / No bonus** badge. The order of the list
  is a proposal until a tournament between the levels confirms it.

## Playstyles (display names; the game keeps the doctrine names)
| Shown as | Doctrine | One line |
|---|---|---|
| Strategist | none (adaptive) | Reads the game and changes its style. |
| Warlord | rusher | Hits the nearest rival early and hard. |
| Bastion | turtle | Towers, walls and pacts. Hard to dislodge. |
| Pioneer | boomer | Many cities first, the army comes later. |
| Admiral | skyAndSea | Researches ships and aircraft, then uses them. |
| Raider | raider | Raids the weakest rival, however far away. |

A fixed playstyle is more predictable than the adaptive one (a Bastion never attacks, a Warlord rushes in any
situation), so the Strategist is the default.

## In this draft
Engine: `GameSetup.styles` (a play style per rival, saved with the setup, old setups still load), the level
`allowsPlaystyle`, the new game applies a fixed doctrine only where it is allowed, "Adaptive AI" as the name.
App: start screen, new game screen with the rival sheet, load game screen (with round, players and level from the
save list), the game screen opens on the player's units at the chosen zoom, a "Main menu" entry in the game menu
(saves first).

## Not in this draft
A Wildcard playstyle (needs an engine hook), renaming a save, more options than the 3D map switch, a tutorial,
rival names, the in-game "New game" dialog (it still sets levels only), the language setting.
