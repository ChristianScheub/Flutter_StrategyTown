#!/usr/bin/env python3
"""Which UI lines of a change did the crawler run?

  reach.py --base <ref>      lcov...   lines the head changes against <ref> (what CI does on a pull request)
  reach.py --merge <commit>  lcov...   lines that merge brought in and that still exist (to look back)

Run from the repository root. Several lcov files are united (a line counts when any run executed it).
The GPU map (lib/ui_scene) is left out: a headless test cannot draw it."""
import re
import subprocess
import sys

APP = 'flutter_app/'
SKIP = (APP + 'lib/ui_scene/',)


def git(*args):
    return subprocess.run(['git', *args], check=True, capture_output=True, text=True).stdout


def hits(files):
    lines = {}
    for path in files:
        current = None
        for row in open(path):
            if row.startswith('SF:'):
                current = APP + row[3:].strip()
            elif row.startswith('DA:'):
                number, count = row[3:].split(',')[:2]
                seen = lines.setdefault(current, {})
                seen[int(number)] = max(int(count), seen.get(int(number), 0))
    return lines


def changed(mode, ref):
    """{file: set of line numbers in HEAD}"""
    if mode == '--base':
        out, current = {}, None
        for row in git('diff', '-U0', f'{ref}...HEAD', '--', APP + 'lib').splitlines():
            if row.startswith('+++ '):
                current = row[6:] if row.startswith('+++ b/') else None
            elif row.startswith('@@') and current:
                start, count = re.match(r'@@ .*?\+(\d+)(?:,(\d+))?', row).groups()
                out.setdefault(current, set()).update(range(int(start), int(start) + int(count or 1)))
        return out
    commits = set(git('rev-list', f'{ref}^1..{ref}^2').split())
    out = {}
    for name in git('diff', '--name-only', f'{ref}^1', ref, '--', APP + 'lib').split():
        try:
            blame = git('blame', '--line-porcelain', 'HEAD', '--', name)
        except subprocess.CalledProcessError:
            continue  # removed or renamed since
        for row in blame.splitlines():
            head = re.match(r'^([0-9a-f]{40}) \d+ (\d+)', row)
            if head and head.group(1) in commits:
                out.setdefault(name, set()).add(int(head.group(2)))
    return out


def main():
    mode, ref, *lcov = sys.argv[1:]
    executed = hits(lcov)
    total = ran = 0
    rows = []
    for name, lines in sorted(changed(mode, ref).items()):
        if name.startswith(SKIP) or not name.endswith('.dart'):
            continue
        data = executed.get(name)
        if data is None:
            rows.append((name, None, None))  # never loaded, or no executable line
            continue
        runnable = [n for n in lines if n in data]
        if not runnable:
            continue
        done = sum(1 for n in runnable if data[n])
        total, ran = total + len(runnable), ran + done
        rows.append((name, done, len(runnable)))
    for name, done, n in sorted(rows, key=lambda r: (r[1] is None, (r[1] or 0) / (r[2] or 1))):
        print(f'  {name[len(APP):]:58s}', 'not loaded' if n is None else f'{done:4d}/{n:<4d} {100 * done / n:3.0f}%')
    print(f'TOTAL {ran}/{total} changed UI lines run ({100 * ran / max(total, 1):.0f} %)')


main()
