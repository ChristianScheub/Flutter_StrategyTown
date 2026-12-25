#!/usr/bin/env python3
"""Sums up the games of run.sh: python3 summarise.py <results.jsonl or a directory of .json files>."""
import json
import pathlib
import statistics
import sys

ARMS = ['off', 'open', 'cap', 'tight', 'brake25', 'brake50']


def load(path):
    path = pathlib.Path(path)
    games = []
    if path.is_dir():
        for f in sorted(path.glob('*.json')):
            arm, seed, mode = f.stem.split('-')
            text = f.read_text().strip()
            if not text:
                continue
            game = json.loads(text.splitlines()[-1])
            game['arm'] = arm
            games.append(game)
    else:
        games = [json.loads(line) for line in path.read_text().splitlines() if line.strip()]
    return games


def median(values):
    values = list(values)
    return statistics.median(values) if values else None


def fmt(v):
    if v is None:
        return '-'
    return f'{v:,.0f}'


def main():
    games = load(sys.argv[1])
    arms = [a for a in ARMS if any(g['arm'] == a for g in games)]
    rows = {}
    for arm in arms:
        mine = [g for g in games if g['arm'] == arm]
        slots = [s for g in mine for s in g['slots']]
        alive = [s for s in slots if s['out'] is None]
        r = {}
        r['games'] = len(mine)
        r['games decided before round 500'] = sum(1 for g in mine if g['winners'])
        r['median last round'] = fmt(median(g['end'] for g in mine))
        r['players alive at the end'] = f"{len(alive)} of {len(slots)}"
        for era in '23456':
            reached = [s['eraAt'][era] for s in slots if era in s['eraAt']]
            r[f'era {era}: players who got there'] = len(reached)
            r[f'era {era}: median round'] = fmt(median(reached))
        for era in '123456':
            seen = [s['maxStock'][era] for s in alive if era in s['maxStock']]
            r[f'era {era}: median largest stock'] = fmt(median(seen))
            r[f'era {era}: largest stock of anybody'] = fmt(max(seen) if seen else None)
        for round_ in ('100', '200', '300'):
            r[f'technologies at round {round_} (median)'] = fmt(median(s['techsAt'][round_] for s in slots if round_ in s['techsAt'] and s['out'] is None))
        for round_ in ('100', '200', '300', '400', '500'):
            seen = [s['stockAt'][round_] for s in slots if round_ in s.get('stockAt', {}) and s['out'] is None]
            if seen:
                r[f'largest stock at round {round_} (median)'] = f'{fmt(median(seen))} (n={len(seen)})'
        r['cities at the end (median, alive)'] = fmt(median(s['cities'] for s in alive))
        r['army at the end (median, alive)'] = fmt(median(s['army'] for s in alive))
        r['warehouses (median, alive)'] = fmt(median(s['warehouses'] for s in alive))
        r['warehouse levels (median, alive)'] = fmt(median(s['storeLevels'] for s in alive))
        r['income lost to full stores (median, alive)'] = fmt(median(s['wasted'] for s in alive))
        rows[arm] = r
    keys = list(dict.fromkeys(k for a in arms for k in rows[a]))
    print('| | ' + ' | '.join(arms) + ' |')
    print('|---|' + '---|' * len(arms))
    for k in keys:
        print(f'| {k} | ' + ' | '.join(str(rows[a].get(k, '-')) for a in arms) + ' |')


if __name__ == '__main__':
    main()
