#!/usr/bin/env python3
"""Compares two runs of measure.sh (base and head) game by game: the games are deterministic per seed, so the same seeds are
paired. Per set: the paired difference (head minus base) of each level's standing, of the gap between the two levels of a
`<strong>_vs_<weak>` set, of the standing per seat in a mirror set, and of the rounds per game.

Exit code: 0 nothing flagged; 1 the two runs do not hold the same sets or seeds; 2 flagged: the gap shrank by more than two
standard errors, the rounds per game moved by more than 10 %, or the head has agent errors; 3 with --strict the determinism lines
are not byte-identical (the rule for a PR that must not change the game). A move of one level alone is printed, not flagged:
a border rule changes the standing of both levels, and the gap is what measures the strength of the play."""
import argparse
import os
import sys

from stats import load_games, level_means, mean_se, set_files, set_levels, set_name

ROUNDS_BAND = 0.10


def paired(base, head, value):
    """Mean and standard error of value(head game) - value(base game) over the seeds both have."""
    seeds = sorted(set(base) & set(head))
    return mean_se([value(head[s]) - value(base[s]) for s in seeds])


def beyond(mean, se, sign=0):
    """Whether the difference is beyond two standard errors (sign -1: only downwards, +1: only upwards, 0: either way)."""
    if mean == 0 or mean != mean:
        return False
    if se != se or se == 0:
        return sign == 0 or mean * sign > 0
    return abs(mean) > 2 * se and (sign == 0 or mean * sign > 0)


def compare_set(name, base, head):
    status = 0
    seeds = set(base) & set(head)
    if set(base) != set(head):
        print(f'   WARNING: only {len(seeds)} of {len(base)} base / {len(head)} head games share a seed')
        status = 1
    errors = sum(g.get('errors', 0) for g in head.values())
    if errors:
        print(f'   FLAG: {errors} agent errors in the head games')
        status = max(status, 2)
    levels = set_levels(name)
    if levels:
        strong, weak = levels
        for level in levels:
            m, se = paired(base, head, lambda g, level=level: level_means(g)[level])
            print(f'   {level:10s} standing moved {m:+.4f} +- {se:.4f}')
        m, se = paired(base, head, lambda g: level_means(g)[strong] - level_means(g)[weak])
        flag = beyond(m, se, sign=-1)
        print(f'   gap {strong} - {weak} moved {m:+.4f} +- {se:.4f}' + ('   FLAG: the gap shrank' if flag else ''))
        if flag:
            status = max(status, 2)
    else:
        for seat in range(len(next(iter(base.values()))['standing'])):
            m, se = paired(base, head, lambda g, seat=seat: g['standing'][seat])
            print(f'   seat {seat}     standing moved {m:+.4f} +- {se:.4f}')
    base_rounds = sum(g['rounds'] for g in base.values()) / len(base)
    head_rounds = sum(g['rounds'] for g in head.values()) / len(head)
    flag = abs(head_rounds - base_rounds) > ROUNDS_BAND * base_rounds
    print(f'   rounds per game {base_rounds:.1f} -> {head_rounds:.1f}' + ('   FLAG: more than 10 % apart' if flag else ''))
    return max(status, 2 if flag else 0)


def read_lines(directory):
    path = os.path.join(directory, 'determinism_lines.txt')
    if not os.path.exists(path):
        return None
    with open(path) as f:
        return f.read().splitlines()


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('base_dir')
    parser.add_argument('head_dir')
    parser.add_argument('--strict', action='store_true', help='the determinism lines must be byte-identical')
    args = parser.parse_args()
    status = 0
    base_sets = {set_name(p): p for p in set_files(args.base_dir)}
    head_sets = {set_name(p): p for p in set_files(args.head_dir)}
    if set(base_sets) != set(head_sets):
        print(f'WARNING: the runs hold different sets: base {sorted(base_sets)}, head {sorted(head_sets)}')
        status = 1
    for name in sorted(set(base_sets) & set(head_sets)):
        base, head = load_games(base_sets[name]), load_games(head_sets[name])
        print(f'== {name}: {len(base)} base / {len(head)} head games')
        status = max(status, compare_set(name, base, head))
    base_lines, head_lines = read_lines(args.base_dir), read_lines(args.head_dir)
    if base_lines is not None and head_lines is not None:
        same = len(base_lines) == len(head_lines) and base_lines == head_lines
        count = sum(1 for a, b in zip(base_lines, head_lines) if a == b)
        print(f'== determinism lines: {count} of {len(base_lines)} identical' + ('' if same else '   (differs)'))
        if args.strict and not same:
            status = 3
    return status


if __name__ == '__main__':
    sys.exit(main())
