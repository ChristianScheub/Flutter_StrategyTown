#!/usr/bin/env python3
"""Compares two runs of measure.sh (base and head) game by game. The games are deterministic per seed, so the same
seeds are paired: per level, the mean difference of the standing (head minus base) and its standard error. A difference
beyond two standard errors is marked; anything else is noise of the sample. Also prints changed determinism lines."""
import glob, json, math, os, sys

def load(path):
    return {g['seed']: g for g in (json.loads(l) for l in open(path) if l.strip())}

def level_means(g):
    by = {}
    for lvl, s in zip(g['levels'], g['standing']):
        by.setdefault(lvl, []).append(s)
    return {k: sum(v) / len(v) for k, v in by.items()}

base_dir, head_dir = sys.argv[1], sys.argv[2]
status = 0
for bpath in sorted(glob.glob(os.path.join(base_dir, 'set_*.jsonl'))):
    name = os.path.basename(bpath)
    hpath = os.path.join(head_dir, name)
    if not os.path.exists(hpath):
        print(f'{name}: missing in head'); status = 1; continue
    base, head = load(bpath), load(hpath)
    seeds = sorted(set(base) & set(head))
    print(f'== {name[4:-6]}: {len(seeds)} paired games, agent errors base {sum(g.get("errors", 0) for g in base.values())} head {sum(g.get("errors", 0) for g in head.values())}')
    diffs = {}
    for s in seeds:
        b, h = level_means(base[s]), level_means(head[s])
        for lvl in b:
            if lvl in h:
                diffs.setdefault(lvl, []).append(h[lvl] - b[lvl])
    for lvl, d in sorted(diffs.items()):
        n = len(d)
        m = sum(d) / n
        se = math.sqrt(sum((x - m) ** 2 for x in d) / (n - 1) / n) if n > 1 else float('nan')
        flag = '  <-- beyond 2 standard errors' if se == se and se > 0 and abs(m) > 2 * se else ''
        print(f'   {lvl:10s} mean difference {m:+.4f} +- {se:.4f}{flag}')
        if flag:
            status = 2
bdet, hdet = os.path.join(base_dir, 'determinism_lines.txt'), os.path.join(head_dir, 'determinism_lines.txt')
if os.path.exists(bdet) and os.path.exists(hdet):
    b, h = open(bdet).read().splitlines(), open(hdet).read().splitlines()
    same = sum(1 for x, y in zip(b, h) if x == y)
    print(f'== determinism lines: {same} of {len(b)} identical')
sys.exit(status)
