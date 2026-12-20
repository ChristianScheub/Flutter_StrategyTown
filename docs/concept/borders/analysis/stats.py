"""Shared helpers of summarize.py and compare.py: reading the games of a measure.sh run and simple statistics."""
import glob
import json
import math
import os


def set_files(directory):
    """The tournament files of a run (set_<name>.jsonl), sorted by name."""
    return sorted(glob.glob(os.path.join(directory, 'set_*.jsonl')))


def set_name(path):
    """`set_medium_vs_easy.jsonl` -> `medium_vs_easy`."""
    return os.path.basename(path)[len('set_'):-len('.jsonl')]


def set_levels(name):
    """The (stronger, weaker) levels of a `<strong>_vs_<weak>` set, or None for a mirror set."""
    parts = name.split('_vs_')
    return (parts[0], parts[1]) if len(parts) == 2 else None


def load_games(path):
    """The games of one set by seed (a seed occurs once per set)."""
    games = {}
    with open(path) as f:
        for line in f:
            if line.strip():
                game = json.loads(line)
                games[game['seed']] = game
    return games


def level_means(game):
    """Per level the mean standing of its slots in one game. One value per level and game keeps the
    samples independent: the slots of one game are correlated (their standings add up to zero)."""
    by_level = {}
    for level, standing in zip(game['levels'], game['standing']):
        by_level.setdefault(level, []).append(standing)
    return {level: sum(v) / len(v) for level, v in by_level.items()}


def mean_se(values):
    """Mean and standard error of the mean (nan for fewer than two values)."""
    n = len(values)
    if n == 0:
        return float('nan'), float('nan')
    mean = sum(values) / n
    if n < 2:
        return mean, float('nan')
    var = sum((x - mean) ** 2 for x in values) / (n - 1)
    return mean, math.sqrt(var / n)
