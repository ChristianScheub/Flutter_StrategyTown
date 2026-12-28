#!/usr/bin/env python3
"""Checks the layers of section 11.1 against the real imports of the computer players.

Run from the root of the repository: python3 docs/concept/central_ai/analysis/layers.py
It reads packages/game_core/lib/src and prints
  1. the import cycles of the engine today and after the planned cuts,
  2. every import inside agents/ that points to a higher layer, before and after the planned cuts,
  3. who outside agents/ imports agents/, and what agents/ needs that the engine does not export.
It changes nothing. A cut is an import that disappears because the named symbols move to another file (stage 2).
"""
import os
import re
import sys
from collections import Counter

ROOT = 'packages/game_core/lib'
sys.setrecursionlimit(20000)

# The layers from the bottom up. A file may import its own layer and those below.
LAYERS = ['dials', 'session', 'picture', 'mind', 'combat', 'empire', 'orders', 'brains', 'training']
LAYER = {
    'dials': 'ai_profile ai_levels deal_policy strategy_knobs',
    'session': 'agent_session combat_session player_agent upgrade_batch build_helper',
    'picture': 'ai_view map_scan unit_places cell_index land_parts land_set ring_planner farm_work fort_memory counter_picker',
    'mind': 'ai_memory air_intel ai_threat ai_plan idle_army doctrine',
    'combat': 'tactics military_module front_builder siege_module fleet_module carrier_module air_module covert_module '
              'strike_module defence_module fortify_module event_response passage_exit',
    'empire': 'economy_module expansion_module settle_water research_module training_module trade_module diplomacy_module '
              'diplomacy_texts upgrade_module unit_upgrade_module capital_module explore_module ruin_module hazard_module '
              'cyber_module hunt_module',
    'orders': 'scripted_agents',
    'brains': 'rule_based_agent erratic_agent settler_pilot turn_orchestrator ai_difficulty neural_agent observation '
              'legacy_techs mlp hard_weights agents',
    'training': 'game_env episode features extended_model',
}
OF = {f: l for l, names in LAYER.items() for f in names.split()}

# Planned cuts: (importing file, imported file) -> what moves, and where to.
CUTS = {
    ('ai_view', 'ai_plan'): 'AiPlan.capitalBonus -> picture',
    ('ai_view', 'counter_picker'): 'matchupPower, matchupPowerOf: callers ask CounterPicker',
    ('ai_memory', 'doctrine'): 'enum Doctrine -> engine (names only)',
    ('ai_memory', 'idle_army'): 'LandReach -> picture',
    ('idle_army', 'ai_plan'): 'land search -> picture',
    ('air_module', 'rule_based_agent'): 'RuleBasedAgent.timed -> session',
}


def read():
    files = [os.path.relpath(os.path.join(d, f), ROOT) for d, _, fs in os.walk(ROOT) for f in fs if f.endswith('.dart')]
    known, graph, exports = set(files), {}, {}
    for f in files:
        graph[f], exports[f] = set(), set()
        for kind, uri in re.findall(r"^(import|export|part)\s+'([^']+)'", open(os.path.join(ROOT, f)).read(), re.M):
            if uri.startswith('package:game_core/'):
                target = uri[len('package:game_core/'):]
            elif ':' in uri:
                continue
            else:
                target = os.path.normpath(os.path.join(os.path.dirname(f), uri))
            if target in known:
                graph[f].add(target)
                if kind == 'export':
                    exports[f].add(target)
    return graph, exports


def cycles(graph):
    index, low, stack, on, found = {}, {}, [], set(), []

    def visit(v):
        index[v] = low[v] = len(index)
        stack.append(v)
        on.add(v)
        for w in graph[v]:
            if w not in index:
                visit(w)
                low[v] = min(low[v], low[w])
            elif w in on:
                low[v] = min(low[v], index[w])
        if low[v] == index[v]:
            group = []
            while True:
                w = stack.pop()
                on.discard(w)
                group.append(w)
                if w == v:
                    break
            if len(group) > 1:
                found.append(sorted(group))

    for v in sorted(graph):
        if v not in index:
            visit(v)
    return sorted(found, key=len, reverse=True)


def name(path):
    return os.path.basename(path)[:-len('.dart')]


def folder(path):
    parts = path.split('/')
    return parts[1] if len(parts) > 2 else path


def upward(graph):
    out = []
    for f, targets in graph.items():
        for t in targets:
            if LAYERS.index(OF[name(t)]) > LAYERS.index(OF[name(f)]):
                out.append((OF[name(f)], name(f), OF[name(t)], name(t)))
    return sorted(out)


def used(f, t):
    """The members of the classes of [t] that [f] names, to see what a cut has to move."""
    body = open(os.path.join(ROOT, t)).read()
    code = re.sub(r'//.*', '', open(os.path.join(ROOT, f)).read())
    names = re.findall(r'^(?:abstract |final |sealed |base )*(?:class|enum|typedef|mixin|extension type) (\w+)', body, re.M)
    return sorted({m for n in names for m in re.findall(r'\b%s(?:\.\w+)?' % n, code)})


graph, exports = read()
agents = {f for f in graph if f.startswith('src/agents/')}
missing = sorted(name(f) for f in agents if name(f) not in OF)
if missing:
    sys.exit(f'no layer for: {missing}')

print('1. import cycles (files, by folder)')
strength = {('src/rules/army_strengths.dart', 'src/agents/rule_based/ai_view.dart'),
            ('src/services/stats_service.dart', 'src/agents/rule_based/ai_view.dart')}
show = lambda g: [(len(c), dict(Counter(folder(x) for x in c))) for c in cycles(g)]
print('   engine today:             ', show(graph))
moved = {f: {t for t in ts if (f, t) not in strength} for f, ts in graph.items()}
print('   unit strength in rules/:  ', show(moved))
inner = {f: {t for t in graph[f] if t in agents and not f.endswith('agents/agents.dart')} for f in agents}
print('   inside agents/ today:     ', [[name(x) for x in c] for c in cycles(inner)])
cut = {f: {t for t in ts if (name(f), name(t)) not in CUTS} for f, ts in inner.items()}
print('   inside agents/ after cuts:', [[name(x) for x in c] for c in cycles(cut)])

print('2. imports that point to a higher layer')
print('   today:     ', *[f'{a}/{f} -> {b}/{t}' for a, f, b, t in upward(inner)], sep='\n     ')
print('   after cuts:', *[f'{a}/{f} -> {b}/{t}' for a, f, b, t in upward(cut)] or ['none'], sep='\n     ')
print('   what the cuts have to move:')
for (f, t), what in CUTS.items():
    src = next(x for x in agents if name(x) == f)
    dst = next(x for x in agents if name(x) == t)
    print(f'     {f} -> {t}: {what}; names used: {used(src, dst)}')

print('3. the border of agents/')
outside = sorted((f, name(t)) for f in graph if f not in agents for t in graph[f] if t in agents)
print(f'   {len({f for f, _ in outside})} files outside import agents/:')
for f, t in outside:
    print(f'     {f} -> {t}')
public, queue = set(), ['game_core.dart']
while queue:
    f = queue.pop()
    if f not in public:
        public.add(f)
        queue += exports[f]
need = {t for f in agents for t in graph[f] if t not in agents}
print(f'   agents/ imports {len(need)} engine files {dict(Counter(folder(f) for f in need))}, not exported: {sorted(need - public)}')
loc = lambda fs: sum(len(open(os.path.join(ROOT, f)).readlines()) for f in fs)
print('   lines per layer:', {l: (len([f for f in agents if OF[name(f)] == l]), loc([f for f in agents if OF[name(f)] == l])) for l in LAYERS})
