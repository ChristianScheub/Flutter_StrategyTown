# Era VI pace and affordability (stage 3, PR 3.3)

The measurement of the exit criterion of checklist 3 of [`ConceptArsenal.md`](../ConceptArsenal.md) ("seeded three-player AI games started with
`--start-era 5` reach era VI ... and the `basic` or `advanced` players complete 3 era VI technologies within 60 rounds of reaching it"), made with
`tool/ai_duel.dart` on the head of PR 3.3 (`main` after PR 342: the ten technologies of PR 3.2 with their costs, and stage 1 up to PR 1.3).

## How it was played

```bash
cd packages/game_core
for seed in 1 2 3 4 5 6 7 8 9 10; do
  dart run tool/ai_duel.dart --seed $seed --players 3 --distance medium --levels hardRules,medium,easy \
      --start-era 5 --turns 220 --every 100
done
```

Three players, the realistic world, Hard (`hardRules`, `advanced`), Medium (`basic`) and Easy (`none`), every player starts with `EraPresets.techsFor(5)`
(all of eras I to IV and 6 of the 11 technologies of era V, with `radar`), and research goes on (`--start-era`, `tool/start_era.dart`). `ai_duel` prints a line when a
player enters an era, one for every technology of the last era that a player completes, and at the end the cost of each technology of the last era in **rounds of
the income of each player** (the cost of each resource over its production per round; the largest of the three is the number, and the resource is named).

## The result of seeds 1 to 10

| seed | first player in era VI (round) | Hard: era VI / third technology | Medium: era VI / third technology | Easy: era VI |
|---|---|---|---|---|
| 1 | 105 | 106 / 180 (+74) | 105 / 142 ok | never |
| 2 | 110 | 110 / 158 ok | 113 / 146 ok | never |
| 3 | 96 | 96 / 133 ok | 116 / 148 ok | never |
| 4 | 76 | 119 / 160 ok | 76 / 113 ok | never |
| 5 | 107 | 108 / 150 ok | 107 / 139 ok | never |
| 6 | 96 | 96 / 164 (+68) | 140 / 181 ok | 176 |
| 7 | 93 | 103 / 137 ok | 93 / 169 (+76) | never |
| 8 | 94 | 105 / 162 ok | 94 / 151 ok | never |
| 9 | 89 | 109 / 141 ok | 89 / 148 ok | never |
| 10 | 83 | 102 / 140 ok | 83 / 139 ok | never |

| criterion (checklist 3) | proposal | measured |
|---|---|---|
| a player reaches era VI within 80 rounds, in at least 8 of 10 games | 8 of 10 | **1 of 10** (the first player opens era VI between rounds 76 and 110: a decision row replaces the number, D-45) |
| the same within 120 rounds | (the turns of the late-era determinism set of PR 3.4) | **10 of 10** (an earlier run of seeds 11 to 20, on the head of PR 3.2 before stage 1.2: 10 of 10, rounds 85 to 116) |
| at least 8 of the 10 `basic` or `advanced` players complete 3 era VI technologies within 60 rounds of reaching it | 8 of 10 | **17 of 20** players of Hard and Medium, 85 % (Hard 8 of 10, Medium 9 of 10) |
| the games finish without an exception | 10 of 10 | **10 of 10** (no line with `Exception`) |

Why the first number cannot be met: the seeded players start with nothing built, so a library, universities and an economy come first (the first technology starts
around round 20 to 30), and the technologies of era V cost 40 000 wood, 35 000 stone and 30 000 iron each at factor 150, which is what the AI saves for. One more technology of era V
opens era VI, and the first player gets there between rounds 76 and 116 whichever levels play (a second run with Very hard, Hard and Medium: rounds 80 to 110; with the Adaptive AI
and two Medium: rounds 76 to 115). The cost of era V is not stage 3's to change ("must not change: the content and costs of eras I to V").

## The cost of the technologies of era VI, in rounds of income

For Hard and Medium the incomes per round at the end of the runs (round 221) are wood 12 014 to 41 722, stone 9 575 to 25 407 and iron 3 590 to 9 348; the first technology of the era, `computers`
(about 21 000 wood, 18 000 stone and 16 500 iron), costs **1.8 to 4.6 rounds of the income of the scarcest resource, which is iron** (Hard 1.9 to 4.3, Medium 1.8 to 4.6; Easy 26.2 to 158.7, which is why an Easy player does not play era VI, as it does not
play era V). The lines are printed at the end of every run (`era VI costs in rounds of the income of #1 ...`).

## The base costs

Tried on the head of PR 3.2 before the merge of stage 1.2 (20 seeded games each, the same levels, 220 rounds, a scratch tool that printed the same facts): at the cost of a technology of era V (base 28 / 24 / 22, which is 42 000 / 36 000 / 33 000 at the factor 1500 and so as dear as an era V technology; the concept's first text called it "base costs of era V's size", but era V's base costs are about 280 / 240 / 220 and the first design assumed about 270, so this base was already a tenth of the first design) **7 of 20** basic or advanced players got 3 technologies in 60 rounds (the iron and the stone are the limit); at half of it, the base costs of `techs_digital_age.dart` (14 / 12 / 11 for a plain
technology), **16 of 20 and 17 of 20** in two sets of ten seeds (33 of 40); a third of that (about 7 / 6 / 5) gave 16 of 20, and a cheap entry (`computers` 9 / 8 / 7, `automation` 11 / 9 / 8) gave 31 of 40,
so below this level the cost is no longer what limits the AIs: the wait for the first technology and the 14 to 18 rounds of each research are. The base costs of PR 3.2 stay (D-46): a twentieth of the first design, about half the price of a technology of era V (corrected after the review of stage 3; D-46 has the figures).
