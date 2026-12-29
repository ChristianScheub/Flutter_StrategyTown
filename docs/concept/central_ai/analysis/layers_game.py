"""Which part of the game imports which: the packages, the folders of the app and those of the engine (`lib/` only).

Run from the root of the repository: python3 docs/concept/central_ai/analysis/layers_game.py
"""
import collections
import os
import re

PACKAGES = {
    'game_core': 'packages/game_core',
    'game_world': 'packages/game_world',
    'game_scenarios': 'packages/game_scenarios',
    'backend_service': 'backend_service',
}
APP = next(line.split()[1] for line in open('flutter_app/pubspec.yaml') if line.startswith('name:'))
PACKAGES[APP] = 'flutter_app'
DIRECTIVE = re.compile(r"^\s*(?:import|export|part)\s+'([^']+)'", re.M)

files = {}
for package, folder in PACKAGES.items():
    for place, _, names in os.walk(folder + '/lib'):
        for name in names:
            if name.endswith('.dart'):
                files[os.path.join(place, name)] = package


def target(file, uri):
    if uri.startswith('package:'):
        package, _, rest = uri[8:].partition('/')
        return f'{PACKAGES[package]}/lib/{rest}' if package in PACKAGES else None
    return None if ':' in uri else os.path.normpath(os.path.join(os.path.dirname(file), uri))


def part(file):
    package, path = files[file], file.split('/lib/')[1].split('/')
    if package == 'game_core':
        return 'core/' + (path[1] if path[0] == 'src' and len(path) > 2 else '(public library)')
    if package == APP:
        return 'app/' + (path[0] if len(path) > 1 else '(start-up)')
    return package


uses = collections.defaultdict(set)
for file in files:
    for uri in DIRECTIVE.findall(open(file).read()):
        other = target(file, uri)
        if other in files and part(other) != part(file):
            uses[part(file), part(other)].add(file.split('/lib/')[1])
for (a, b), users in sorted(uses.items()):
    print(f'{a:22} -> {b:22} {len(users):4}', '' if len(users) > 5 else ' '.join(sorted(users)))
