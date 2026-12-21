# The hack window (stage 4, PR 4.3)

The measurement of the criterion of checklist 4 of [`ConceptArsenal.md`](../ConceptArsenal.md): over the ten rounds of a hack the research ticks that the victim's
universities apply are **70 % of the unhacked sum, within one tick per university** (drag 300), and **85 % within one tick with `cryptography`** (drag 150); plus the
state "hacked all the time" and the price of one hack against the income of its author (6.2.5 rule 4). Made with `tool/cyber_window.dart` on the head of PR 4.3
(SDK Dart 3.14.3).

## How it was played

```bash
cd packages/game_core
dart run tool/cyber_window.dart --games 50
```

Fifty seeded games (seeds 1 to 50) of three computer players (Hard, Hard, Medium; `--start-era 6`, so that every player has opened era VI and its universities work on
technologies of 14 to 18 rounds), the realistic world, near start distance. Every game is saved (JSON text and back) at the rounds 60, 77 and 95 plus `seed % 7`
(so that the windows start at every phase of the tick pattern); a game that ended earlier gives fewer saved states. From each saved state every player with a library and a
university becomes the victim in turn (one **window** each): another player (not its ally: the alliance is ended in the copy) gets what a hack needs (a data centre,
`computers`, `cyber_warfare` and the price), the victim gets `networks`, is not hacked and has neither `cryptography` nor `firewalls` (unless the run is the one with
`cryptography`), plenty of everything, and a research at every university that is not at work (`StartResearch` of the longest technology it can start: the first
command of the measurement). Then the **same state is played twice** with the computer players off, only the commands of the measurement are given, and the rounds are the
rounds of the game (`GameState.nextTurn`): unhacked, and with the command `Hack` in the first round. A university counts when its research runs through all ten rounds
(163 of 520 end inside the window and are not counted: their ticks stop whether they are hacked or not); the number of technologies finished in the window is **reported and
not gated** (an era VI technology takes 14 to 18 rounds, so a victim finishes 0 to 3 in ten rounds, and the numbers depend on the phase of each running research).

"Hacked all the time": every university of the victim researches a technology of exactly 14, 16 or 18 rounds, the victim is hacked in round 0 and again at every
cooldown (rounds 0, 8, 16 ...), and the rounds until each research is done are counted, without resistance, with `cryptography`, and with `firewalls` on top.

## Result

The command ran 3 m 16 s on the shared machine and printed `RESULT PASS` over **307 windows** (the per-window lines are reproduced by the command; a few of them, for the form):

```
seed 2: round 63, victim ai_player_1 (2 universities through the window), hacker ai_player_2: ticks 20 free, 14 hacked (70 %), 18 with cryptography (90 %); technologies finished 0 / 0 / 0
seed 2: round 63, victim ai_player_2 (2 universities through the window), hacker ai_player_1: ticks 20 free, 14 hacked (70 %), 18 with cryptography (90 %); technologies finished 0 / 0 / 0
seed 2: round 63, victim ai_player_3 (2 universities through the window), hacker ai_player_1: ticks 20 free, 14 hacked (70 %), 18 with cryptography (90 %); technologies finished 0 / 0 / 0
seed 2: round 80, victim ai_player_1 (1 universities through the window), hacker ai_player_2: ticks 10 free, 7 hacked (70 %), 8 with cryptography (80 %); technologies finished 2 / 1 / 1
seed 2: round 80, victim ai_player_2 (1 universities through the window), hacker ai_player_1: ticks 10 free, 7 hacked (70 %), 8 with cryptography (80 %); technologies finished 1 / 1 / 0
seed 2: round 98, victim ai_player_1 (0 universities through the window), hacker ai_player_2: ticks 0 free, 0 hacked (-), 0 with cryptography (-); technologies finished 3 / 1 / 1
seed 2: round 98, victim ai_player_2 (0 universities through the window), hacker ai_player_1: ticks 0 free, 0 hacked (-), 0 with cryptography (-); technologies finished 4 / 1 / 3
seed 15: round 62, victim ai_player_1 (1 universities through the window), hacker ai_player_2: ticks 10 free, 7 hacked (70 %), 9 with cryptography (90 %); technologies finished 0 / 0 / 0
```

## Result

| measure | value |
|---|---|
| windows measured | 307 |
| universities whose research runs through the window | 357 |
| universities whose research ends inside it (not counted) | 163 |
| ticks in 10 rounds, unhacked | 3570 |
| ticks hacked (drag 300) | 2500 = 70.0 % of the unhacked sum (criterion: 70 % within one tick per university) |
| ticks hacked with cryptography (drag 150) | 3056 = 85.6 % (criterion: 85 % within one tick per university) |
| technologies finished in the window (reported, not gated) | unhacked 161, hacked 87, with cryptography 99 |
| hacked again at every cooldown, a research of 14 rounds: share of the ticks lost (rounds it takes) | no resistance 28.5 % (19.6 rounds), cryptography 14.2 % (16.3 rounds), cryptography and firewalls 7.6 % (15.1 rounds) (474 researches) |
| hacked again at every cooldown, a research of 16 rounds: share of the ticks lost (rounds it takes) | no resistance 28.5 % (22.4 rounds), cryptography 14.0 % (18.6 rounds), cryptography and firewalls 7.9 % (17.4 rounds) (474 researches) |
| hacked again at every cooldown, a research of 18 rounds: share of the ticks lost (rounds it takes) | no resistance 28.6 % (25.2 rounds), cryptography 14.4 % (21.0 rounds), cryptography and firewalls 7.9 % (19.5 rounds) (474 researches) |
| one hack, wood, as a share of the hacker's income of a round | mean 22.5 %, median 17.7 %, from 4.4 % to 585.9 % (307 games) |
| one hack, stone, as a share of the hacker's income of a round | mean 52.2 %, median 32.1 %, from 2.8 % to 1250.0 % (307 games) |
| one hack, iron, as a share of the hacker's income of a round | mean 111.6 %, median 76.3 %, from 7.1 % to 3103.4 % (307 games) |

307 windows measured in 50 games, 0 saved states without a victim, 189 s
RESULT PASS: every window is within one tick per university of 70 % (drag 300) and 85 % (drag 150, cryptography)

## Reading it

* **The criterion holds.** 357 universities ran through their window: 3 570 ticks unhacked, **2 500 hacked (70.0 %)**, **3 056 with `cryptography` (85.6 %)**, every one
  of them within one tick of 70 % and 85 % (the tool fails otherwise). At drag 300 any ten rounds in a row skip exactly three ticks; at 150 one or two, so a single
  university shows 80 or 90 % and the sum 85 %.
* **Hacked all the time** (a hack at every cooldown of 8 rounds against a duration of 10, so the victim is never free): a research that takes 14, 16 or 18 rounds
  takes about **19.6, 22.4 and 25.2** rounds, a loss of **28.5 % of the ticks** (the drag of 300 less the rounding); with `cryptography` **14.2 %** (16.3, 18.6, 21.0 rounds),
  with `firewalls` too **7.6 to 7.9 %** (15.1, 17.4, 19.5 rounds). So "always a malus" costs the victim about three rounds on a technology and the counters work as the concept
  says: `cryptography` halves it, `firewalls` takes about half of what is left; there is no lock (a research never stops).
* **The price.** One hack costs 1 125 wood, 975 stone and 900 iron. In the games at rounds 60 to 100 that is a median **18 % of the wood, 32 % of the stone and 76 % of the iron**
  that its author earns in one round (the means are higher: a few authors have almost no income), so a hack every 8 rounds is about a tenth of the iron income of a Hard
  player at that time: a price that is a decision and not a tax, and a small share of the technology it delays (5 % of `cyber_warfare`). The numbers are proposals (6.2.5
  rule 4): the measurement gives no reason to change them.
* **What it does not show.** The finished technologies (161 unhacked, 87 hacked, 99 with `cryptography` over 307 windows) fall by about 45 % because of the universities that finish
  inside the window: a research with a few rounds left is finished in the unhacked run and not yet in the hacked one. They are reported, not gated.
