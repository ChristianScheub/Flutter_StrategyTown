"""Shrinks the images embedded in glb files to at most N pixels per side (default 512), in place.

Run (Pillow is the only dependency; no Blender needed), from the repository root:

    python3 tools/models/shrink_textures.py flutter_app/assets/models/*.glb [--max 512] [--check]

Why: the model textures cover one world unit (one tile) each. At the closest zoom a tile is about 280 device
pixels wide, so 512 texels still give about 1.8 texels per pixel; the 1024 px versions only cost graphics memory (5.3 MB
each with mips) and loading time (the engine inflates them and builds the mip chain in Dart on the main thread).
Images that are already small enough are left alone, so running it twice changes nothing. Images keep their
format (JPEG stays JPEG at quality 92, PNG stays PNG); only the pixel size changes. The geometry and everything else in
the file stays byte for byte the same.

--check only reports what would change (sizes before and after) and writes nothing.
"""
import io, json, struct, sys

from PIL import Image


def read_glb(path):
    b = open(path, 'rb').read()
    magic, version, _total = struct.unpack('<4sII', b[:12])
    assert magic == b'glTF' and version == 2, path
    jlen, jtype = struct.unpack('<II', b[12:20])
    assert jtype == 0x4E4F534A
    doc = json.loads(b[20:20 + jlen])
    pos = 20 + jlen
    blen, btype = struct.unpack('<II', b[pos:pos + 8])
    assert btype == 0x004E4942
    return doc, b[pos + 8:pos + 8 + blen]


def write_glb(path, doc, binary):
    jbytes = json.dumps(doc, separators=(',', ':')).encode()
    jbytes += b' ' * (-len(jbytes) % 4)
    binary += b'\0' * (-len(binary) % 4)
    total = 12 + 8 + len(jbytes) + 8 + len(binary)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, total))
        f.write(struct.pack('<II', len(jbytes), 0x4E4F534A) + jbytes)
        f.write(struct.pack('<II', len(binary), 0x004E4942) + binary)


def shrink(path, limit, write):
    doc, binary = read_glb(path)
    views = doc['bufferViews']
    replaced = {}
    before = after = 0
    for im in doc.get('images', []):
        v = im['bufferView']
        view = views[v]
        data = binary[view.get('byteOffset', 0):view.get('byteOffset', 0) + view['byteLength']]
        img = Image.open(io.BytesIO(data))
        before += len(data)
        if max(img.size) <= limit:
            after += len(data)
            continue
        scale = limit / max(img.size)
        size = (max(1, round(img.width * scale)), max(1, round(img.height * scale)))
        small = img.resize(size, Image.LANCZOS)
        out = io.BytesIO()
        if img.format == 'JPEG':
            small.convert('RGB').save(out, 'JPEG', quality=92, subsampling=0)
        else:
            small.save(out, 'PNG', optimize=True)
        replaced[v] = out.getvalue()
        after += len(replaced[v])
    if replaced and write:
        pieces, offset = [], 0
        for i, view in enumerate(views):
            old = binary[view.get('byteOffset', 0):view.get('byteOffset', 0) + view['byteLength']]
            data = replaced.get(i, old)
            view['byteOffset'] = offset
            view['byteLength'] = len(data)
            pad = -len(data) % 4
            pieces.append(data + b'\0' * pad)
            offset += len(data) + pad
        doc['buffers'][0]['byteLength'] = offset
        write_glb(path, doc, b''.join(pieces))
    return len(replaced), before, after


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    limit = int(sys.argv[sys.argv.index('--max') + 1]) if '--max' in sys.argv else 512
    if '--max' in sys.argv:
        args.remove(str(limit))
    write = '--check' not in sys.argv
    n = b = a = 0
    for p in sorted(args):
        c, before, after = shrink(p, limit, write)
        n += c; b += before; a += after
        if c:
            print(f'{p}: {c} images, {before // 1024} -> {after // 1024} KB')
    print(f'{n} images shrunk to at most {limit} px; embedded image bytes {b // 1024} -> {a // 1024} KB' + ('' if write else ' (check only)'))
