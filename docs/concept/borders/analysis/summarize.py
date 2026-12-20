#!/usr/bin/env python3
"""Sums up the tournament sets of measure.sh. Per set: for a `<strong>_vs_<weak>` set the mean standing of each level (one
value per level and game) and the gap between the two; for a mirror set the mean standing per seat; rounds and agent errors.
Two runs are compared with compare.py."""
import os
import sys

from stats import load_games, level_means, mean_se, set_files, set_levels, set_name


def summarize_set(path):
    name = set_name(path)
    games = list(load_games(path).values())
    print(f'== {name}: {len(games)} games')
    levels = set_levels(name)
    if levels:
        strong, weak = levels
        means = [level_means(g) for g in games]
        for level in levels:
            m, se = mean_se([x[level] for x in means])
            print(f'   {level:10s} standing {m:+.3f} +- {se:.3f}')
        gap, gap_se = mean_se([x[strong] - x[weak] for x in means])
        wins = sum(1 for x in means if x[strong] > x[weak])
        print(f'   gap {strong} - {weak}: {gap:+.3f} +- {gap_se:.3f}   {strong} ahead in {wins} of {len(games)} games')
    else:
        for seat in range(len(games[0]['standing'])):
            m, se = mean_se([g['standing'][seat] for g in games])
            print(f'   seat {seat}     standing {m:+.3f} +- {se:.3f}')
    rounds, rounds_se = mean_se([g['rounds'] for g in games])
    errors = sum(g.get('errors', 0) for g in games)
    print(f'   rounds {rounds:.1f} +- {rounds_se:.1f}   agent errors {errors}')


def main():
    if len(sys.argv) != 2:
        sys.exit('usage: summarize.py <run-dir>')
    out = sys.argv[1]
    for path in set_files(out):
        summarize_set(path)
    det = os.path.join(out, 'determinism_lines.txt')
    if os.path.exists(det):
        with open(det) as f:
            print(f'== determinism lines: {sum(1 for _ in f)}')
    europe = os.path.join(out, 'europe_sim.txt')
    if os.path.exists(europe):
        print('== europe_sim (last lines)')
        with open(europe) as f:
            for line in f.read().strip().splitlines()[-4:]:
                print('   ' + line)


if __name__ == '__main__':
    main()
