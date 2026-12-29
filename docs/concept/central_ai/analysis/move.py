#!/usr/bin/env python3
"""The move of the computer players into packages/game_ai (stage 3b of the concept of the central AI), so that it can be
played again on the state before it and checked.

    python3 docs/concept/central_ai/analysis/move.py move             moves the files and rewrites imports and the two names
    python3 docs/concept/central_ai/analysis/move.py imports DIR      adds the imports the analyzer misses in the package DIR
                                                                      and drops those nothing needs any more
    python3 docs/concept/central_ai/analysis/move.py verify BASE HEAD the lines of moved files that differ by more than
                                                                      import and export lines and the two names

Run from the root of the repository. `move` works on the state it finds: it stops at a file of agents/ it has no folder
for. What it does not write are the new files of the package (pubspec.yaml, the two public libraries, the README).
`imports` needs `dart pub get` in DIR.
"""
import difflib
import os
import re
import subprocess
import sys

OLD = 'packages/game_core/lib/src/agents/'
NEW = 'packages/game_ai/lib/src/'
ENGINE = 'packages/game_core/lib/'
SUPPORT = 'package:game_core/ai_support.dart'
RENAMES = {'TurnOrchestrator': 'CentralPlayers', 'AgentSession': 'PlayerSession'}

# Folder -> the files of agents/ that go there (without .dart). The tree of section 11.1.
FOLDERS = {
    'dials': 'rule_based/ai_profile rule_based/ai_levels rule_based/ai_difficulty rule_based/strategy_knobs '
             'rule_based/deal_policy',
    'perception': 'rule_based/ai_view rule_based/unit_places',
    'perception/grid': 'rule_based/cell_index',
    'perception/land': 'rule_based/land_field rule_based/land_parts rule_based/land_set rule_based/land_reach',
    'analysis': 'rule_based/tactics rule_based/counter_picker rule_based/ring_planner rule_based/farm_work',
    'memory': 'rule_based/ai_memory rule_based/air_intel rule_based/fort_memory',
    'planning': 'rule_based/ai_threat rule_based/idle_army rule_based/doctrine rule_based/ai_plan',
    'session': 'combat_session player_agent ai_timing',
    'actions': 'rule_based/build_helper upgrade_batch',
    'modules/army': 'rule_based/military_module rule_based/front_builder rule_based/siege_module',
    'modules/sea_air': 'rule_based/fleet_module rule_based/air_module rule_based/carrier_module',
    'modules/arsenal': 'rule_based/strike_module rule_based/covert_module rule_based/cyber_module',
    'modules/safety': 'rule_based/hazard_module rule_based/event_response rule_based/passage_exit',
    'modules/economy': 'rule_based/economy_module rule_based/training_module rule_based/research_module '
                       'rule_based/trade_module rule_based/upgrade_module rule_based/unit_upgrade_module '
                       'rule_based/capital_module',
    'modules/expansion': 'rule_based/expansion_module rule_based/explore_module rule_based/ruin_module '
                         'rule_based/hunt_module rule_based/settle_water',
    'modules/defence': 'rule_based/defence_module rule_based/fortify_module',
    'modules/diplomacy': 'rule_based/diplomacy_module rule_based/diplomacy_texts',
    'orders': 'scripted/scripted_agents',
    'agents': 'turn_orchestrator central_ai ai_insight ai_forecast rule_based/rule_based_agent erratic_agent '
              'settler_pilot combat_turn',
    'agents/network': 'neural/neural_agent neural/observation neural/legacy_techs neural/mlp neural/hard_weights',
    'learning': 'neural/game_env neural/episode neural/features neural/extended_model notifier_dials',
}
# Files called after their main class.
NEW_NAMES = {'turn_orchestrator': 'central_players', 'rule_based/doctrine': 'planning/doctrine_chooser'}
NAMES_OF_FILE = {'rule_based/doctrine': 'doctrine_chooser', 'turn_orchestrator': 'central_players'}
# Gone: the barrel (the two libraries of the package replace it) and, once step 2e has moved the session into the
# engine, the old name it left behind.
DELETED = {'agents', 'agent_session'}

DIRECTIVE = re.compile(r"^(import|export)\s+'([^']+)'((?:\s+(?:show|hide|as|deferred)\s[^;]*)?);[ \t]*\n", re.M)


def git(*args):
    return subprocess.run(['git', *args], check=True, capture_output=True, text=True).stdout


def dart_files():
    # The analyses of the concepts are records of their time and stay as they were written.
    return [f for f in git('ls-files', '-co', '--exclude-standard', '*.dart').split('\n')
            if f and os.path.exists(f) and not f.startswith('docs/concept/')]


def target_of(old_key):
    for folder, names in FOLDERS.items():
        if old_key in names.split():
            name = NAMES_OF_FILE.get(old_key, os.path.basename(old_key))
            return f'{NEW}{folder}/{name}.dart'
    return None


def plan():
    moves, deleted, unknown = {}, [], []
    for f in dart_files():
        if not f.startswith(OLD):
            continue
        key = f[len(OLD):-len('.dart')]
        if key in DELETED:
            if key == 'agent_session' and re.search(r'\bclass AgentSession\b', open(f).read()):
                unknown.append(f'{f}: still the session itself; step 2e moves it into the engine first')
                continue
            deleted.append(f)
        elif target_of(key):
            moves[f] = target_of(key)
        else:
            unknown.append(f'{f}: no folder for it in the tree')
    if unknown:
        sys.exit('cannot move:\n  ' + '\n  '.join(unknown))
    if not moves:
        sys.exit(f'nothing to move under {OLD}')
    return moves, deleted


def resolve(source, uri):
    if uri.startswith('package:game_core/'):
        return ENGINE + uri[len('package:game_core/'):]
    if ':' in uri:
        return None
    return os.path.normpath(os.path.join(os.path.dirname(source), uri))


def public_library(path):
    """The library of game_ai a file outside the package imports."""
    in_product = re.match(r'(flutter_app/lib|backend_service/(lib|bin))/', path)
    return 'package:game_ai/game_ai.dart' if in_product else 'package:game_ai/internals.dart'


def merge(source):
    """One directive per library where several became the same: plain wins, else the names shown are joined."""
    seen = {}
    for m in DIRECTIVE.finditer(source):
        seen.setdefault((m[1], m[2]), []).append(m)
    edits = []
    for (kind, uri), found in seen.items():
        rests = [m[3].strip() for m in found]
        if len(found) < 2 or any(r and not r.startswith('show ') for r in rests):
            continue
        rest = ''
        if all(rests):
            names = sorted({n.strip() for r in rests for n in r[len('show '):].split(',')})
            rest = ' show ' + ', '.join(names)
        edits.append((found[0].start(), found[0].end(), f"{kind} '{uri}'{rest};\n"))
        edits += [(m.start(), m.end(), '') for m in found[1:]]
    for start, end, text in sorted(edits, reverse=True):
        source = source[:start] + text + source[end:]
    return source


def rewrite(old_path, new_path, moves, deleted, source, notes):
    inside = new_path.startswith(NEW)

    def one(m):
        kind, uri, rest = m[1], m[2], m[3]
        target = resolve(old_path, uri)
        if target is None:
            return m[0]
        if target in moves:
            if inside:
                moved = moves[target]
                new_uri = ('package:game_ai/' + moved[len('packages/game_ai/lib/'):] if uri.startswith('package:')
                           else os.path.relpath(moved, os.path.dirname(new_path)))
            elif new_path.startswith(ENGINE):
                notes.append(f'dropped from the engine: {new_path}: {m[0].strip()}')
                return ''
            else:
                new_uri = public_library(new_path)
        elif target in deleted:
            if new_path.startswith(ENGINE):
                notes.append(f'dropped from the engine: {new_path}: {m[0].strip()}')
                return ''
            if target.endswith('/agent_session.dart'):
                if inside:
                    new_uri, rest = SUPPORT, ''
                else:
                    new_uri, rest = 'package:game_core/game_core.dart', ''
            elif inside:
                notes.append(f'imports the old barrel: {new_path}')
                return m[0]
            else:
                new_uri = public_library(new_path)
        elif inside and target.startswith(ENGINE):
            new_uri = SUPPORT if target == ENGINE + 'ai_support.dart' else 'package:game_core/game_core.dart'
        else:
            return m[0]
        return f"{kind} '{new_uri}'{rest};\n"

    return merge(DIRECTIVE.sub(one, source))


def move():
    moves, deleted = plan()
    sources = {f: open(f).read() for f in dart_files()}
    notes = []
    for old, new in moves.items():
        os.makedirs(os.path.dirname(new), exist_ok=True)
        git('mv', old, new)
    for f in deleted:
        git('rm', '-q', f)
    for old, source in sources.items():
        if old in deleted:
            continue
        new = moves.get(old, old)
        text = rewrite(old, new, moves, set(deleted), source, notes)
        # Tools that write or name a file of the AI, run from the folder of the engine.
        for was, now in moves.items():
            text = text.replace(was[len('packages/game_core/'):], '../' + now[len('packages/'):])
        # The tables of the architecture rules name files and classes; they are rewritten by hand.
        if not old.startswith('tool/arch/'):
            for was, now in RENAMES.items():
                text = re.sub(rf'\b{was}\b', now, text)
        if text != source:
            open(new, 'w').write(text)
        for number, line in enumerate(text.split('\n'), 1):
            if 'src/agents/' in line and not old.startswith('tool/arch/'):
                notes.append(f'names the old folder: {new}:{number}: {line.strip()}')
    print(f'moved {len(moves)} files, deleted {len(deleted)}')
    print('\n'.join(notes))


def imports(folder):
    """Names that came through the engine's barrel are not there any more: the analyzer says where they are missing."""
    root = os.path.abspath(folder)

    def analyze():
        out = subprocess.run(['dart', 'analyze', '--format=machine'], cwd=folder, capture_output=True, text=True)
        rows = [line.split('|') for line in (out.stdout + out.stderr).split('\n') if line.count('|') >= 7]
        return [(r[2], os.path.relpath(r[3]), int(r[4]), r[7]) for r in rows]

    added = set()
    while True:
        found = analyze()
        missing = sorted({f for code, f, _, _ in found
                          if code.startswith(('UNDEFINED_', 'NON_TYPE_', 'CREATION_WITH_NON_TYPE', 'CONST_WITH_NON_TYPE',
                                              'NOT_A_TYPE', 'CAST_TO_NON_TYPE', 'TYPE_TEST_WITH_UNDEFINED'))} - added)
        if not missing:
            break
        for f in missing:
            added.add(f)
            if f.startswith(('packages/game_core/lib/', NEW)):
                print(f'to be looked at by hand: {f}')
                continue
            source = open(f).read()
            line = f"import '{public_library(f)}';\n"
            if f"'{public_library(f)}';" in source:
                print(f'imports the library and still misses a name: {f}')
                continue
            directives = list(DIRECTIVE.finditer(source))
            if directives:
                at = directives[-1].end()
                source = source[:directives[0].start()] + merge(source[directives[0].start():at] + line) + source[at:]
            else:
                # Before the first declaration, after the comment of the library.
                at = re.search(r'^(?!///|//|library|@|\s*$)', source, re.M).start()
                source = source[:at] + line + '\n' + source[at:]
            open(f, 'w').write(source)
    drop = {}
    for code, f, number, _ in analyze():
        if code in ('UNUSED_IMPORT', 'UNNECESSARY_IMPORT', 'DUPLICATE_IMPORT'):
            drop.setdefault(f, []).append(number)
    for f, numbers in drop.items():
        lines = open(f).read().split('\n')
        for number in sorted(numbers, reverse=True):
            assert lines[number - 1].startswith(('import ', 'export ')), (f, number, lines[number - 1])
            del lines[number - 1]
        open(f, 'w').write('\n'.join(lines))
    print(f'{len(added)} files got an import, {len(drop)} lost one ({root})')
    for code, f, number, message in analyze():
        print(f'left: {f}:{number}: {message}')


def verify(base, head):
    """Moved files: what differs beyond import and export lines and the two names."""
    renamed = [line.split('\t') for line in git('diff', '-M30', '--name-status', base, head).split('\n')
               if line.startswith('R') and line.endswith('.dart')]
    changed = 0
    for _, old, new in renamed:
        def code(ref, path):
            text = re.sub(r"^(import|export)\s[^;]*;[ \t]*\n", '', git('show', f'{ref}:{path}'), flags=re.M)
            for was, now in RENAMES.items():
                text = re.sub(rf'\b{was}\b', now, text)
            return [line for line in text.split('\n') if line.strip()]

        diff = [line for line in difflib.unified_diff(code(base, old), code(head, new), lineterm='', n=0)
                if line[:1] in '+-' and not line.startswith(('+++', '---'))]
        if diff:
            changed += 1
            print(f'{old} -> {new}')
            print('\n'.join('    ' + line for line in diff))
    print(f'{len(renamed)} moved files, {changed} with a change beyond imports and names')


if __name__ == '__main__':
    command, args = (sys.argv[1] if len(sys.argv) > 1 else ''), sys.argv[2:]
    if command == 'move' and not args:
        move()
    elif command == 'imports' and len(args) == 1:
        imports(args[0])
    elif command == 'verify' and len(args) == 2:
        verify(*args)
    else:
        sys.exit(__doc__)
