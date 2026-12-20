#!/usr/bin/env python3
"""Sums up the tournament sets of measure.sh: per level the mean standing and its standard error, how often each level
had the best standing, agent errors, rounds. Two summaries are compared by eye: a difference smaller than two
standard errors is noise."""
import glob, json, math, os, sys

def mean_se(xs):
    n = len(xs)
    if n == 0:
        return float('nan'), float('nan')
    m = sum(xs) / n
    if n < 2:
        return m, float('nan')
    var = sum((x - m) ** 2 for x in xs) / (n - 1)
    return m, math.sqrt(var / n)

out = sys.argv[1]
for path in sorted(glob.glob(os.path.join(out, 'set_*.jsonl'))):
    games = [json.loads(l) for l in open(path) if l.strip()]
    name = os.path.basename(path)[4:-6]
    print(f'== {name}: {len(games)} games')
    by_level = {}
    best = {}
    errors = 0
    rounds = []
    for g in games:
        errors += g.get('errors', 0)
        rounds.append(g['rounds'])
        standing = g['standing']
        top = max(range(len(standing)), key=lambda i: standing[i])
        best[g['levels'][top]] = best.get(g['levels'][top], 0) + 1
        for lvl, s in zip(g['levels'], standing):
            by_level.setdefault(lvl, []).append(s)
    for lvl, xs in sorted(by_level.items()):
        m, se = mean_se(xs)
        print(f'   {lvl:10s} standing {m:+.3f} +- {se:.3f}   best in {best.get(lvl, 0)} games')
    m, se = mean_se(rounds)
    print(f'   rounds {m:.1f} +- {se:.1f}   agent errors {errors}')
det = os.path.join(out, 'determinism_lines.txt')
if os.path.exists(det):
    print(f'== determinism lines: {sum(1 for _ in open(det))}')
eu = os.path.join(out, 'europe_sim.txt')
if os.path.exists(eu):
    print('== europe_sim (last lines)')
    for l in open(eu).read().strip().splitlines()[-4:]:
        print('   ' + l)
