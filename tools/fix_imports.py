"""Sets import options for generated textures (VRAM compression, mipmaps, normal maps, texture arrays) and links GLB materials
to the shared res://assets/textures/mat_*.tres. Run after `godot --import` has created the .import files, then import again."""
import re, glob, os, sys, json, struct
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'
def setk(s, k, v): return re.sub(r'(?m)^'+re.escape(k)+r'=.*$', lambda m: f'{k}={v}', s) if re.search(r'(?m)^'+re.escape(k)+'=', s) else s+f'{k}={v}\n'
n = 0
for f in glob.glob(R+'assets/textures/*.png'):
    b = os.path.basename(f)[:-4]; i = f+'.import'; old = open(i).read() if os.path.exists(i) else ''; s = old
    if b in ('terrain_a', 'terrain_n'):
        if '2d_array_texture' not in s: s = f'[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[deps]\n\nsource_file="res://assets/textures/{b}.png"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/hdr_compression=1\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal=1\nslices/vertical=6\n'
    elif s:
        splat = b.startswith('splat')
        for k, v in {'compress/mode': 0 if splat else 2, 'mipmaps/generate': 'false' if splat else 'true', 'compress/normal_map': 1 if b.endswith('_n') else 2, 'detect_3d/compress_to': 0, 'process/fix_alpha_border': 'false'}.items(): s = setk(s, k, v)
    if s != old: open(i, 'w').write(s); n += 1
for f in glob.glob(R+'assets/props/*.glb'):
    i = f+'.import'
    if not os.path.exists(i): continue
    d = open(f, 'rb').read(); j = json.loads(d[20:20+struct.unpack('<I', d[12:16])[0]]); old = s = open(i).read()
    m = {x['name']: {"use_external/enabled": True, "use_external/path": f"res://assets/textures/mat_{x['name']}.tres"} for x in j.get('materials', []) if os.path.exists(R+f"assets/textures/mat_{x['name']}.tres")}
    s = setk(s, '_subresources', json.dumps({"materials": m})); s = setk(s, 'meshes/light_baking', 0); s = setk(s, 'animation/import', 'false')
    if s != old: open(i, 'w').write(s); n += 1
print('changed', n)
