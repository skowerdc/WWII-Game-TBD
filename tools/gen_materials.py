"""Writes the shared materials assets/textures/mat_<name>.tres and world/*_mat.tres. python3 tools/gen_materials.py"""
import os
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'
# name: (texture, tint, roughness, metallic, normal scale)
M = dict(stone=('stone', (1, 1, 1), .9, 0, .75), brick=('brick', (1, 1, 1), .9, 0, 1), ashlar=('ashlar', (1, 1, 1), .9, 0, .5), glass=('glass', (1, 1, 1), .25, 0, 1), plaster=('plaster', (.94, .93, .90), .92, 0, .4), slate=('slate', (1.02, 1.04, 1.06), .6, 0, 1), tile=('tile', (1, 1, 1), .75, 0, 1),
    planks=('planks', (1, 1, 1), .85, 0, 1), wood=('planks', (.62, .52, .42), .85, 0, 1), charred=('planks', (.17, .16, .15), .95, 0, 1), shutter=('planks', (.34, .60, .56), .7, 0, .7), shutter_b=('planks', (.62, .34, .24), .7, 0, .7), cream=('plaster', (1.05, 1.03, .96), .75, 0, .5),
    trim=('plaster', (1.1, 1.06, .97), .85, 0, 1), paint=('paint', (1, 1, 1), .55, 0, 1), concrete=('plaster', (.78, .80, .77), .92, 0, 1), crate=('crate', (1, 1, 1), .85, 0, 1), bark=('bark', (1, 1, 1), .95, 0, 1), sandbag=('sandbag', (1, 1, .98), .95, 0, 1), straw=('straw', (1, 1, 1), .95, 0, 1), dirt=('dirt', (1, 1, 1), .95, 0, 1), mud=('mud', (1, 1, 1), .8, 0, 1), cobble=('cobble', (1, 1, 1), .85, 0, 1),
    canvas=('canvas', (.86, .82, .70), .95, 0, 1), canvas_us=('canvas', (.52, .55, .34), .95, 0, 1), canvas_de=('canvas', (.52, .56, .54), .95, 0, 1), rust=('rust', (1, 1, 1), .85, .2, 1), dark=('dark', (.74, .78, .74), .12, 0, .3),
    paint_olive=('paint', (.44, .48, .27), .55, 0, 1), paint_grey=('paint', (.44, .49, .50), .55, 0, 1), paint_blue=('paint', (.22, .46, .78), .5, 0, 1), paint_orange=('paint', (.90, .33, .14), .5, 0, 1), paint_red=('paint', (.72, .20, .13), .5, 0, 1), metal=('paint', (.30, .31, .32), .45, .4, 1), rubber=('paint', (.13, .13, .13), .95, 0, .5))
for n, (t, c, r, m, ns) in M.items():
    open(R+f'assets/textures/mat_{n}.tres', 'w').write(f'''[gd_resource type="StandardMaterial3D" load_steps=3 format=3]
[ext_resource type="Texture2D" path="res://assets/textures/{t}.png" id="1"]
[ext_resource type="Texture2D" path="res://assets/textures/{t}_n.png" id="2"]
[resource]
resource_name = "{n}"
vertex_color_use_as_albedo = true
albedo_color = Color({c[0]}, {c[1]}, {c[2]}, 1)
albedo_texture = ExtResource("1")
metallic = {m}
metallic_specular = 0.35
roughness = {r}
normal_enabled = true
normal_scale = {ns}
normal_texture = ExtResource("2")
texture_filter = 5
''')
def shader(path, sh, tex, par=''):
    s = f'[gd_resource type="ShaderMaterial" load_steps={len(tex)+2} format=3]\n[ext_resource type="Shader" path="res://world/{sh}.gdshader" id="s"]\n'
    for i, (k, (ty, f)) in enumerate(tex.items()): s += f'[ext_resource type="{ty}" path="res://assets/textures/{f}.png" id="t{i}"]\n'
    s += '[resource]\nshader = ExtResource("s")\n'+''.join(f'shader_parameter/{k} = ExtResource("t{i}")\n' for i, k in enumerate(tex))+par; open(R+path, 'w').write(s)
T = 'Texture2D'; A = 'CompressedTexture2DArray'
shader('assets/textures/mat_foliage.tres', 'foliage', dict(atlas=(T, 'foliage')))
shader('world/terrain_mat.tres', 'terrain', dict(alb=(A, 'terrain_a'), nrm=(A, 'terrain_n'), splat0=(T, 'splat0'), splat1=(T, 'splat1'), noise=(T, 'noise')))
shader('world/grass_mat.tres', 'grass', dict(blades=(T, 'blade_grass'), splat=(T, 'splat1'), noise=(T, 'noise')))
shader('world/wheat_mat.tres', 'grass', dict(blades=(T, 'blade_wheat'), splat=(T, 'splat1'), noise=(T, 'noise')), 'shader_parameter/channel = 1\nshader_parameter/size = Vector2(0.95, 0.98)\nshader_parameter/tint = Color(0.84, 0.80, 0.74, 1)\n')
shader('world/water_mat.tres', 'water', dict(noise=(T, 'noise')))
shader('world/smoke_mat.tres', 'smoke', dict(tex=(T, 'smoke')))
