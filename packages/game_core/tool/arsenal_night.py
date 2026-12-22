"""Section 17 historical ladder. Run only in a dedicated local worktree."""
import argparse
import concurrent.futures as cf
import fcntl
import json
import math
import os
from pathlib import Path
import statistics
import subprocess as sp
import time

ROOT = Path(__file__).resolve().parents[3]
DATA = ROOT / 'docs/concept/arsenal/analysis/tournament'
RUN = ROOT / '.arsenal-night'
REVS = {'12': ('8ed0421c', '8a941c7c'), '14': ('a3335316', '6eb355d7'),
        '16': ('ddba408a', '60889900')}
LEVELS = {'ve-e': 'veryEasy,easy', 'e-m': 'easy,medium',
          'm-h': 'medium,hardRules', 'h-vh': 'hardRules,mediumEnhanced'}
SIDES = ['base', 'head']
KEYS = [(stage, pair) for pair in LEVELS for stage in REVS]


def tag(key, side):
    return f'{key[0]}-{side}-{key[1]}'


def validate(row, key, side, seed):
    expected = LEVELS[key[1]].split(',')
    if seed % 2 == 0:
        expected.reverse()
    if (row['seed'] != seed or row['tag'] != tag(key, side)
            or row['levels'] != expected or not row['fog'] or not row['deep']
            or row['distance'] != 'medium' or row['events'] != 'off'
            or row['errors'] or (not row['winners'] and row['rounds'] != 401)):
        raise ValueError(row)


def score(row):
    seat = row['seed'] % 2
    if row['winners']:
        return float(seat in row['winners'])
    x = row['standing'][seat]
    return 1 if x >= .2 else 0 if x <= -.2 else .5


def metrics(rows, cap):
    # Compare only contiguous paired seats. Never select by finishing time.
    b, h = rows
    n = 0
    while n < cap and n+1 in b and n+1 in h:
        n += 1
    n -= n % 2
    if n < 2:
        raise ValueError('Missing historical sample')
    base, head = [[score(r[i]) for i in range(1, n+1)] for r in rows]
    diff = [y-x for x, y in zip(base, head)]
    m = statistics.mean(diff)
    spread = 1.2816 * statistics.stdev(diff) / math.sqrt(n)
    a, z = statistics.mean(base), statistics.mean(head)
    order = a < .5 or z + 1.2816 * math.sqrt(z*(1-z)/n) >= .5
    return n, a, z, m, m-spread, m+spread, order


def decision(rows, expired=False):
    for cap in (100, 200, 400):
        stats = metrics(rows, cap)
        n, _, _, m, low, high, order = stats
        if n < cap:
            if not expired:
                return stats, 'running'
            passed = low >= -.10 or (n >= 100 and abs(m) <= .05)
        elif low >= -.10:
            passed = True
        elif high < -.10 or (cap == 200 and m < -.10):
            passed = False
        elif cap == 400 or (cap == 200 and abs(m) <= .05):
            passed = abs(m) <= .05
        else:
            continue
        return stats, 'fail' if not passed else ('pass' if order else 'order failed')


def atomic(path, text):
    tmp = path.with_suffix(path.suffix + '.tmp')
    tmp.write_text(text)
    tmp.replace(path)


def git(*args):
    return sp.check_output(['git', *args], cwd=ROOT, text=True).strip()


def play(job, folders, end):
    key, slot, seed = job
    name = tag(key, SIDES[slot])
    folder = folders[REVS[key[0]][slot]]
    stem = RUN / f'{name}-{seed:03d}'
    raw = stem.with_suffix('.jsonl')
    # One shard of a 50-game block preserves --swap even on an odd offset.
    offset = (seed-1) % 50
    cmd = [str(folder/'tournament'), '--games', '50', '--seed', str(seed-offset),
           '--shard', f'{offset}/50', '--players', '2', '--turns', '400',
           '--swap', '--fog', '--deep', '--levels', LEVELS[key[1]],
           '--tag', name, '--jsonl', str(raw)]
    if not raw.exists() or not raw.stat().st_size:
        with stem.with_suffix('.log').open('a') as log:
            print(time.ctime(), *cmd, file=log, flush=True)
            sp.run(cmd, cwd=folder/'packages/game_core', stdout=log,
                   stderr=sp.STDOUT, timeout=max(.1, end-time.time()), check=True)
    row = json.loads(raw.read_text())
    validate(row, key, SIDES[slot], seed)
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prefix', required=True, help='path prefix before revision')
    parser.add_argument('--workers', type=int, default=5, choices=range(1, 9))
    parser.add_argument('--commit', action='store_true', help='local hourly data commits')
    args = parser.parse_args()
    RUN.mkdir(exist_ok=True)
    lock = (RUN/'lock').open('a')
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    if args.commit and (not git('branch', '--show-current').startswith('arsenal-stage-16-overnight')
                        or git('diff', '--cached', '--name-only')):
        raise RuntimeError('Use a dedicated overnight branch with an empty index')
    folders = {}
    for pair in REVS.values():
        for rev in pair:
            folder = Path(args.prefix + rev).resolve()
            if not git('-C', str(folder), 'rev-parse', 'HEAD').startswith(rev) or not os.access(folder/'tournament', os.X_OK):
                raise ValueError(folder)
            folders[rev] = folder
    paths = {(k,i): DATA/(tag(k,s)+'.jsonl') for k in KEYS for i,s in enumerate(SIDES)}
    rows = {k: [{}, {}] for k in KEYS}
    for (k,i), path in paths.items():
        for line in path.read_text().splitlines():
            row = json.loads(line)
            seed = row['seed']
            validate(row,k,SIDES[i],seed)
            if seed in rows[k][i]:
                raise ValueError((path,seed))
            rows[k][i][seed] = row
    clock = RUN/'deadline'
    if not clock.exists():
        atomic(clock, str(time.time()+36000))
    end = float(clock.read_text())
    last_commit = time.time()
    pending, errors = {}, {}
    print('Started', time.ctime(), 'deadline', time.ctime(end), flush=True)
    with cf.ThreadPoolExecutor(args.workers) as pool:
        while True:
            expired = time.time() >= end
            stop = (RUN/'STOP').exists() or expired
            states = {k: decision(rows[k],expired) for k in KEYS}
            if not stop:
                for seed in range(3,401):
                    if len(pending) >= args.workers:
                        break
                    for k in KEYS:
                        (n,*_),status = states[k]
                        if (status != 'running' or k in errors or seed > (n//50+1)*50):
                            continue
                        for i in range(2):
                            job = k,i,seed
                            if len(pending) < args.workers and seed not in rows[k][i] and job not in pending.values():
                                pending[pool.submit(play,job,folders,end)] = job
            count = sum(len(side) for pair in rows.values() for side in pair)
            lines = [f'{time.ctime()} | {count} games incl. 48 prior | {len(pending)} active | deadline {time.ctime(end)}',
                     'stage pair matched base head delta L U order status']
            for k, ((n,*scores,order),status) in states.items():
                lines.append(' '.join([*k,str(n),*(f'{x:.3f}' for x in scores),str(order),errors.get(k,status)]))
            lines.extend(str(j) for j in pending.values())
            atomic(RUN/'status.txt','\n'.join(lines)+'\n')
            if args.commit and (not pending or time.time()-last_commit >= 3300):
                files = [str(p.relative_to(ROOT)) for p in paths.values()]
                if git('diff','--name-only','--',*files):
                    print(git('commit','-m',f'Checkpoint Arsenal ladder at {count} games','--',*files), flush=True)
                last_commit = time.time()
            if not pending:
                print(*lines,sep='\n',flush=True)
                return
            done,_ = cf.wait(pending,timeout=30,return_when=cf.FIRST_COMPLETED)
            for future in done:
                k,i,seed = pending.pop(future)
                try:
                    row = future.result()
                except Exception as exc:
                    errors[k] = 'ERROR '+repr(exc)
                    print(time.ctime(),k,i,seed,repr(exc),flush=True)
                    continue
                side = rows[k][i]
                side[seed] = row
                atomic(paths[k,i], ''.join(json.dumps(side[j],separators=(',',':'))+'\n' for j in sorted(side)))
                print(time.ctime(),k,i,seed,row['rounds'],row['seconds'],flush=True)


if __name__ == '__main__':
    main()
