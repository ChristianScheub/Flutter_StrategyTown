#!/usr/bin/env python3
"""The headline figures of section 21.1 from trial_results.csv. A cell reads: result, round, first damage.

"3* r25 h9" = won with three stars in round 25, the player was first hurt in round 9; "lost" = lost,
"open" = not decided within 90 rounds (60 for the idle player).
"""
import csv
import os
import re
from collections import Counter

rows = list(csv.reader(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'trial_results.csv'))))
names = rows[0][2:]
cell = {(r[0], r[1], n): c for r in rows[1:] for n, c in zip(names, r[2:])}
missions = sorted({r[0] for r in rows[1:]})
stars = lambda c: int(c[0]) if c[1] == '*' else 0
hit = lambda c: int(m.group(1)) if (m := re.search(r'h(\d+)', c)) else None

print(f'{"variant":15} {"solution wins":>13} {"same":>5} {"fewer*":>6} {"loses":>5} | {"blunt wins":>10} | idle first hurt: <=8  9-15  16+  never')
for n in names:
    new = {m: stars(cell[m, 'solution', n]) for m in missions}
    old = {m: stars(cell[m, 'solution', 'today']) for m in missions}
    kind = Counter('loses' if old[m] and not new[m] else 'fewer' if new[m] < old[m] else 'same' for m in missions)
    h = [hit(cell[m, 'idle', n]) for m in missions]
    print(f'{n:15} {sum(v > 0 for v in new.values()):13} {kind["same"]:5} {kind["fewer"]:6} {kind["loses"]:5} | '
          f'{sum(stars(cell[m, "blunt", n]) > 0 for m in missions):10} | {sum(x is not None and x <= 8 for x in h):20} '
          f'{sum(x is not None and 8 < x <= 15 for x in h):5} {sum(x is not None and x > 15 for x in h):4} {sum(x is None for x in h):6}')

print('\nrework in the variant "standard", per chapter [loses, fewer stars, same]')
for chapter in dict.fromkeys(r[0].rsplit('_', 1)[0] for r in rows[1:]):
    k = Counter()
    for m in missions:
        if m.rsplit('_', 1)[0] == chapter:
            a, b = stars(cell[m, 'solution', 'today']), stars(cell[m, 'solution', 'standard'])
            k['loses' if a and not b else 'fewer' if b < a else 'same'] += 1
    print(f'  {chapter:12} {k["loses"]} {k["fewer"]} {k["same"]}')
