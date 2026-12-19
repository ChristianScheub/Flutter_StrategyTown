"""Merges the manifest fragments of the model families into assets/models/manifest.json.

Each family keeps its entries in tools/models/manifest_<family>.json (a JSON list of entries, same fields
as the manifest). Run from the repository root (the same entries as before keep their place): python3 tools/models/merge_manifest.py
An entry with an id that is already in the manifest replaces it. Files named in entries must exist in
flutter_app/assets/models/.
"""
import glob, json, os, sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
target = os.path.join(root, 'flutter_app', 'assets', 'models', 'manifest.json')
data = json.load(open(target))
entries = data['models'] if isinstance(data, dict) else data
by_id = {e['id']: e for e in entries}
for frag in sorted(glob.glob(os.path.join(root, 'tools', 'models', 'manifest_*.json'))):
    for e in json.load(open(frag)):
        by_id[e['id']] = e
merged = list(by_id.values())
missing = [e['file'] for e in merged if not os.path.exists(os.path.join(root, 'flutter_app', 'assets', 'models', e['file']))]
if missing:
    print('missing files:', missing); sys.exit(1)
out = {**data, 'models': merged} if isinstance(data, dict) else merged
json.dump(out, open(target, 'w'), indent=2); open(target, 'a').write('\n')
print(len(merged), 'entries')
