#!/usr/bin/env python3
"""The tests about the computer players move to packages/game_ai/test, into the folders of lib/src (stage 3c).

    python3 docs/concept/central_ai/analysis/move_tests.py

Tests of the engine and the computer players together stay in game_core, and so do those whose small worlds other tests
of the engine use, or which use a tool or a helper of the engine: a test does not import a file of another package.
"""
import os
import re
import subprocess
import sys

FROM, TO = 'packages/game_core/test', 'packages/game_ai/test'
FOLDERS = {
    'dials': 'ai_dials ai_level_names ai_levels difficulty_ladder',
    'perception': 'ai_unit_places ai_view_part_followed',
    'perception/land': 'land_parts land_reach_memo',
    'analysis': 'ai_matchup_air ring_planner threat_reach_and_strength',
    'planning': 'ai_idle_army ai_war_chance doctrine',
    'session': 'combat_defend_only',
    'modules/army': 'ai_breaks_walls ai_no_step_back ai_open_city ai_stack_march',
    'modules/sea_air': 'ai_air_orders ai_air_roles ai_carrier_moves ai_sea_air',
    'modules/economy': 'research_priority',
    'modules/expansion': 'settle_water',
    'modules/diplomacy': 'diplomacy_factors',
    'orders': 'scripted_air',
    'agents': 'ai_insight combat_turn computer_players enemy_beside_me erratic lookout_strike medium_next medium_strategy '
              'settler_pilot',
    'agents/network': 'neural',
    'learning': 'extended_model features',
}

names = {name: folder for folder, all_ in FOLDERS.items() for name in all_.split()}
for name in names:
    if not os.path.exists(f'{FROM}/{name}_test.dart'):
        sys.exit(f'no test {name}')
tests = [os.path.join(d, f) for d, _, fs in os.walk(FROM) for f in fs if f.endswith('.dart')]
for path in tests:
    name = os.path.basename(path)[:-len('_test.dart')]
    for uri in re.findall(r"^import '([^':]+)'", open(path).read(), re.M):
        other = os.path.basename(uri)[:-len('_test.dart')] if uri.endswith('_test.dart') else None
        if name in names and names.get(other) is None:
            sys.exit(f'{path} would lose {uri}')
        if name not in names and other in names:
            sys.exit(f'{path} stays and imports {uri}, which moves')
for name, folder in names.items():
    os.makedirs(f'{TO}/{folder}', exist_ok=True)
    target = f'{TO}/{folder}/{name}_test.dart'
    subprocess.run(['git', 'mv', f'{FROM}/{name}_test.dart', target], check=True)

    def to_sibling(match):
        other = names.get(os.path.basename(match[1])[:-len('_test.dart')])
        if other is None:
            return match[0]
        return f"import '{os.path.relpath(f'{TO}/{other}/{os.path.basename(match[1])}', os.path.dirname(target))}'"

    source = open(target).read()
    open(target, 'w').write(re.sub(r"^import '([^':]+_test\.dart)'", to_sibling, source, flags=re.M))
print(f'moved {len(names)} tests')
