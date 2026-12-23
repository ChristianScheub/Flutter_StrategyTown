"""Moves the textures out of the model glb files into small shared files, so every distinct image is loaded once.

Run (Pillow is not needed; standard library only), from the repository root:

    python3 tools/models/share_textures.py            # all glb files in flutter_app/assets/models
    python3 tools/models/share_textures.py --check    # report only

Why: every model file embeds its own copy of the textures it uses, and the engine decodes and uploads each copy again (inflate and
mip chain in Dart on the main thread, 1.3 MB of graphics memory each at 512 px). 62 files carry 374 images, only 90 of which differ.
After this step the model files have no images. The folder `textures/` holds one tiny glb per distinct image (`base_<id>.glb` for a
colour map, `normal_<id>.glb` for a normal map; the id is a short hash of the image bytes), and `manifest.json` says for each model
file which id sits in which slot of which material (`"textures": {"<file>": {"<material>": {"base": "<id>", "normal": "<id>"}}}`) and
where the texture files are (`"sharedTextures": "textures"`). The game (`TextureSharing` in `lib/ui_scene/models/`) loads the
files a model needs when it loads the model, each one once however many models use it, and puts the textures into the materials.
Only the textures of the models that are on the map are loaded, and they can be loaded early, while the game is being set up.

A glb that still has embedded images (a new model straight from Blender) is processed the next time the tool runs: its images are
added as texture files when they are new, and the index is extended. Running it twice changes nothing. Only the colour map
and the normal map of a material are moved (that is all the models use); a file that uses another texture slot, a texture
transform or its own sampler is reported and left alone.
"""
import glob, hashlib, json, os, struct, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
MODELS = os.environ.get('MODELS_DIR') or os.path.join(ROOT, 'flutter_app', 'assets', 'models')
SHARED = 'textures'
SLOTS = (('base', ('pbrMetallicRoughness', 'baseColorTexture')), ('normal', ('normalTexture',)))


def read_glb(path):
    b = open(path, 'rb').read()
    magic, version, _ = struct.unpack('<4sII', b[:12])
    assert magic == b'glTF' and version == 2, path
    jlen, _ = struct.unpack('<II', b[12:20])
    doc = json.loads(b[20:20 + jlen])
    pos = 20 + jlen
    blen, _ = struct.unpack('<II', b[pos:pos + 8])
    return doc, b[pos + 8:pos + 8 + blen]


def write_glb(path, doc, binary):
    j = json.dumps(doc, separators=(',', ':')).encode()
    j += b' ' * (-len(j) % 4)
    binary += b'\0' * (-len(binary) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(j) + 8 + len(binary)))
        f.write(struct.pack('<II', len(j), 0x4E4F534A) + j)
        f.write(struct.pack('<II', len(binary), 0x004E4942) + binary)


def view_bytes(doc, binary, index):
    v = doc['bufferViews'][index]
    return binary[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]


def slot_ref(material, path):
    node = material
    for key in path[:-1]:
        node = node.get(key, {})
    return node, path[-1]


def extract(doc, binary):
    """The images of the materials of one glb: {material name: {slot: (id, bytes, mime)}}, or None when a texture is used
    in a way this tool does not move."""
    found = {}
    used = set()
    for m in doc.get('materials', []):
        for slot, path in SLOTS:
            parent, key = slot_ref(m, path)
            ref = parent.get(key)
            if ref is None:
                continue
            if set(ref) - {'index'}:  # a texture transform or another texture coordinate set
                return None
            tex = doc['textures'][ref['index']]
            if set(tex) - {'source', 'sampler'}:
                return None
            image = doc['images'][tex['source']]
            if 'bufferView' not in image:
                return None
            data = view_bytes(doc, binary, image['bufferView'])
            found.setdefault(m['name'], {})[slot] = (hashlib.md5(data).hexdigest()[:10], data, image.get('mimeType', 'image/jpeg'))
            used.add(tex['source'])
    # Every image of the file must be one of those (nothing else refers to textures here).
    if len(used) != len(doc.get('images', [])):
        return None
    for m in doc.get('materials', []):
        for key in ('emissiveTexture', 'occlusionTexture'):
            if key in m:
                return None
        if 'metallicRoughnessTexture' in m.get('pbrMetallicRoughness', {}):
            return None
    return found


def strip(doc, binary):
    """The glb without images, textures and samplers, and without the bytes of the images."""
    for m in doc.get('materials', []):
        for _, path in SLOTS:
            parent, key = slot_ref(m, path)
            parent.pop(key, None)
    image_views = {im['bufferView'] for im in doc.get('images', [])}
    for key in ('images', 'textures', 'samplers'):
        doc.pop(key, None)
    remap, views, pieces, offset = {}, [], [], 0
    for i, v in enumerate(doc['bufferViews']):
        if i in image_views:
            continue
        data = view_bytes(doc, binary, i)
        remap[i] = len(views)
        nv = dict(v)
        nv['byteOffset'] = offset
        views.append(nv)
        pad = -len(data) % 4
        pieces.append(data + b'\0' * pad)
        offset += len(data) + pad
    doc['bufferViews'] = views
    for a in doc.get('accessors', []):
        if 'bufferView' in a:
            a['bufferView'] = remap[a['bufferView']]
    doc['buffers'][0]['byteLength'] = offset
    return b''.join(pieces)


def texture_glb(name, data, mime):
    """A glb with one material (called [name], `slot:id`) that has the image as its colour map or normal map, on one triangle."""
    positions = struct.pack('<9f', 0, 0, 0, 1, 0, 0, 0, 1, 0)
    indices = struct.pack('<3H', 0, 1, 2) + b'\0\0'
    image = data + b'\0' * (-len(data) % 4)
    slot = name.split(':')[0]
    material = {'name': name, 'doubleSided': True, 'pbrMetallicRoughness': {}}
    if slot == 'base':
        material['pbrMetallicRoughness'] = {'baseColorTexture': {'index': 0}}
    else:
        material['normalTexture'] = {'index': 0}
    doc = {'asset': {'version': '2.0', 'generator': 'share_textures.py'}, 'scene': 0, 'scenes': [{'nodes': [0]}],
           'nodes': [{'mesh': 0, 'name': name}],
           'accessors': [{'bufferView': 0, 'componentType': 5126, 'count': 3, 'type': 'VEC3', 'min': [0, 0, 0], 'max': [1, 1, 0]},
                         {'bufferView': 1, 'componentType': 5123, 'count': 3, 'type': 'SCALAR'}],
           'bufferViews': [{'buffer': 0, 'byteOffset': 0, 'byteLength': 36}, {'buffer': 0, 'byteOffset': 36, 'byteLength': 6},
                           {'buffer': 0, 'byteOffset': 44, 'byteLength': len(data)}],
           'buffers': [{'byteLength': 44 + len(image)}],
           'materials': [material], 'textures': [{'sampler': 0, 'source': 0}], 'images': [{'bufferView': 2, 'mimeType': mime}],
           'samplers': [{'magFilter': 9729, 'minFilter': 9987}],
           'meshes': [{'primitives': [{'attributes': {'POSITION': 0}, 'indices': 1, 'material': 0}]}]}
    return doc, positions + indices + image


def file_of(key):
    return os.path.join(MODELS, SHARED, key.replace(':', '_') + '.glb')


def existing_by_content():
    """'slot:hash of the image bytes' -> id of the texture file that holds them. A file keeps its id when shrink_textures.py
    makes its image smaller, so the id alone does not say what is in it: without this look-up such an image is added twice."""
    found = {}
    for path in sorted(glob.glob(os.path.join(MODELS, SHARED, '*.glb'))):
        slot, iid = os.path.basename(path)[:-4].split('_', 1)
        doc, binary = read_glb(path)
        data = view_bytes(doc, binary, doc['images'][0]['bufferView'])
        found[f'{slot}:{hashlib.md5(data).hexdigest()[:10]}'] = iid
    return found


def main():
    check = '--check' in sys.argv
    manifest_path = os.path.join(MODELS, 'manifest.json')
    manifest = json.load(open(manifest_path))
    index = manifest.get('textures', {})
    todo, skipped = [], []
    for p in sorted(glob.glob(os.path.join(MODELS, '*.glb'))):
        if os.path.basename(p) == SHARED:
            continue
        doc, binary = read_glb(p)
        if not doc.get('images'):
            continue
        found = extract(doc, binary)
        if found is None:
            skipped.append(os.path.basename(p))
            continue
        todo.append((p, doc, binary, found))
    known = existing_by_content()
    for _, _, _, found in todo:
        for slots in found.values():
            for slot, (iid, data, mime) in slots.items():
                slots[slot] = (known.get(f'{slot}:{iid}', iid), data, mime)
    new_images = {}
    for p, doc, binary, found in todo:
        for mat, slots in found.items():
            for slot, (iid, data, mime) in slots.items():
                key = f'{slot}:{iid}'
                if not os.path.exists(file_of(key)):
                    new_images[key] = (data, mime)
    print(f'{len(todo)} files with images; {len(new_images)} of their images are new to {SHARED}/ ({len(glob.glob(os.path.join(MODELS, SHARED, "*.glb")))} there); skipped: {skipped or "none"}')
    if check or not todo:
        return
    os.makedirs(os.path.join(MODELS, SHARED), exist_ok=True)
    for key, (data, mime) in new_images.items():
        write_glb(file_of(key), *texture_glb(key, data, mime))
    for p, doc, binary, found in todo:
        index[os.path.basename(p)] = {mat: {slot: iid for slot, (iid, _, _) in slots.items()} for mat, slots in found.items()}
        write_glb(p, doc, strip(doc, binary))
    manifest['textures'] = dict(sorted(index.items()))
    manifest['sharedTextures'] = SHARED
    json.dump(manifest, open(manifest_path, 'w'), indent=2)
    open(manifest_path, 'a').write('\n')
    print(f'wrote {len(new_images)} texture files into {SHARED}/ and the index of {len(index)} files into manifest.json')


if __name__ == '__main__':
    main()
