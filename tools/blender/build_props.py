"""Builds assets/props/*.glb. python3 tools/blender/build_props.py [names...]
Coordinates here are Godot's: x right, y up, -z forward (building fronts face -z). UVs are in texture repeats, from TILE metres.
Materials are names only; tools/fix_imports.py links them to assets/textures/mat_<name>.tres."""
import bpy, math, random, sys, os
from mathutils import Vector as V, Matrix as M
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'assets/props')
TILE = dict(stone=2.5, brick=2.4, plaster=3, slate=3, tile=2.7, planks=2, wood=2, shutter=1.6, bark=1.2, canvas=2.5, canvas_us=2.5, canvas_de=2.5, rust=2, straw=1.8, dirt=3, trim=2.2, ashlar=2.2, dress=2.2, frame=2.2, plaster_in=3, door=2, door_b=2, glass=1.1, cobble=3)
# tinted variants share one texture and one material (fewer draw calls); the tint goes into vertex colour
ALIAS = dict(dress=('ashlar', (1, 1, 1)), frame=('ashlar', (.86, .86, .82)), plaster_in=('plaster', (.97, .96, .93)), door=('planks', (.55, .62, .56)), door_b=('planks', (.66, .48, .40)), iron=('paint', (.24, .24, .25)), zinc=('paint', (.60, .60, .57)), trim=('ashlar', (.96, .95, .90)), cream=('ashlar', (1, .98, .90)), concrete=('plaster', (.76, .79, .77)), wood=('planks', (.80, .70, .58)), charred=('planks', (.19, .17, .16)), shutter=('planks', (.74, .83, .74)), shutter_b=('planks', (.78, .55, .47)),
    paint_olive=('paint', (.55, .58, .38)), paint_grey=('paint', (.60, .66, .67)), paint_blue=('paint', (.30, .60, .98)), paint_orange=('paint', (1, .42, .17)), paint_red=('paint', (.70, .26, .19)), metal=('paint', (.42, .43, .44)), rubber=('paint', (.22, .22, .22)))
LIN = lambda c: tuple(x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4 for x in c)
pi = math.pi
def mt(p=(0, 0, 0), yaw=0, tx=0, tz=0): return M.Translation(V(p))@M.Rotation(yaw, 4, 'Y')@M.Rotation(tx, 4, 'X')@M.Rotation(tz, 4, 'Z')
class B:
    """collects polygons of one mesh"""
    def __init__(s): s.pid = []; s.np = 0; s.v = []; s.f = []; s.uv = []; s.m = []; s.c = []; s.n = []; s.mats = []
    def part(s): s.np += 1       # starts a new part, see buildings.check
    def absorb(s, o, m):
        k = s.np+1; ids = list(o.pid); s.merge(o, m); s.pid[-len(ids):] = [k+i for i in ids]; s.np = k+o.np
    def poly(s, mat, pts, uv=None, col=None, nrm=None, off=(0, 0)):
        pts = [V(p) for p in pts]; n = (pts[1]-pts[0]).cross(pts[2]-pts[0])
        if n.length < 1e-9: n = (pts[2]-pts[0]).cross(pts[-1]-pts[0])
        n.normalize()
        if uv is None:
            t = TILE.get(mat, 2); u = V((0, 1, 0)).cross(n); u = V((1, 0, 0)) if u.length < .05 else u.normalized(); w = n.cross(u); uv = [(p.dot(u)/t+off[0], p.dot(w)/t+off[1]) for p in pts]
        if mat not in s.mats: s.mats.append(mat)
        s.pid.append(s.np); k = len(s.v); s.v += pts; s.f.append(list(range(k, k+len(pts)))); s.uv += uv; s.m.append(s.mats.index(mat)); s.c += col or [None]*len(pts); s.n += nrm or [n]*len(pts)
    def box(s, mat, c, sz, m=None, uv01=False, skip='', col=None):
        """axis box, centre c, size sz, extra matrix m; skip: faces not made, of -x+x-y+y-z+z as letters xXyYzZ"""
        x, y, z = [q/2 for q in sz]; T = (m or M()); c = V(c); P = lambda a, b, d: T@(c+V((a*x, b*y, d*z)))
        F = {'X': ((1,-1,1),(1,-1,-1),(1,1,-1),(1,1,1)), 'x': ((-1,-1,-1),(-1,-1,1),(-1,1,1),(-1,1,-1)), 'Y': ((-1,1,1),(1,1,1),(1,1,-1),(-1,1,-1)), 'y': ((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1)), 'Z': ((-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)), 'z': ((1,-1,-1),(-1,-1,-1),(-1,1,-1),(1,1,-1))}
        t = TILE.get(mat, 2)
        for k, q in F.items():
            if k in skip: continue
            if uv01: uv = [(0,0),(1,0),(1,1),(0,1)]
            else:
                w, h = {'x': (sz[2], sz[1]), 'y': (sz[0], sz[2]), 'z': (sz[0], sz[1])}[k.lower()]; o = c.x*.37+c.y*.21+c.z*.29
                uv = [(o, o), (o+w/t, o), (o+w/t, o+h/t), (o, o+h/t)]
                if mat in ('planks', 'wood', 'bark', 'shutter') and w > h*1.6: uv = [(o, o), (o, o+w/t), (o+h/t, o+w/t), (o+h/t, o)]
            s.poly(mat, [P(*a) for a in q], uv, [col]*4 if col else None)
    def prism(s, mat, prof, z0, z1, m=None, caps=True, smooth=False, uv=None):
        """extrudes closed profile [(x,y)] ccw seen from +z along z"""
        T = m or M(); n = len(prof); t = TILE.get(mat, 2); l = 0
        for i in range(n):
            a, b = prof[i], prof[(i+1) % n]; d = math.dist(a, b); nr = None
            if smooth: cx = sum(p[0] for p in prof)/n; cy = sum(p[1] for p in prof)/n; na, nb = [(T.to_3x3()@V((p[0]-cx, p[1]-cy, 0))).normalized() for p in (a, b)]; nr = [na, nb, nb, na]
            s.poly(mat, [T@V((*a, z1)), T@V((*b, z1)), T@V((*b, z0)), T@V((*a, z0))][::-1], [(l/t, z0/t), ((l+d)/t, z0/t), ((l+d)/t, z1/t), (l/t, z1/t)][::1] if False else [(l/t, z0/t), ((l+d)/t, z0/t), ((l+d)/t, z1/t), (l/t, z1/t)], None, nr[::-1] if nr else None); l += d
        if caps: s.poly(mat, [T@V((*p, z1)) for p in prof]); s.poly(mat, [T@V((*p, z0)) for p in prof[::-1]])
    def tube(s, mat, a, b, r0, r1=None, seg=8, caps=True, uvrect=None, v0=0):
        a, b = V(a), V(b); r1 = r0 if r1 is None else r1; d = (b-a); L = d.length; d.normalize(); u = d.orthogonal().normalized(); w = d.cross(u); t = TILE.get(mat, 2)
        R = [(math.cos(2*pi*i/seg), math.sin(2*pi*i/seg)) for i in range(seg+1)]; dr = [u*x+w*y for x, y in R]
        for i in range(seg):
            U0, U1 = [q/seg*max(1, round(2*pi*max(r0, r1)/t)) if not uvrect else uvrect[0]+uvrect[2]*q/seg for q in (i, i+1)]
            V0, V1 = (v0/t, (v0+L)/t) if not uvrect else (uvrect[1], uvrect[1]+uvrect[3])
            s.poly(mat, [a+dr[i]*r0, a+dr[i+1]*r0, b+dr[i+1]*r1, b+dr[i]*r1], [(U0, V0), (U1, V0), (U1, V1), (U0, V1)], None, [dr[i], dr[i+1], dr[i+1], dr[i]])
        if caps:
            f = lambda x, y: (.5+x*.5, .5+y*.5)
            if r1 > .001: s.poly(mat, [b+dr[i]*r1 for i in range(seg)], [f(*R[i]) for i in range(seg)])
            if r0 > .001: s.poly(mat, [a+dr[i]*r0 for i in range(seg)][::-1], [f(*R[i]) for i in range(seg)][::-1])
    def merge(s, o, m):
        q = m.to_3x3()
        for i, f in enumerate(o.f): s.poly(o.mats[o.m[i]], [m@o.v[k] for k in f], [o.uv[k] for k in f], [o.c[k] for k in f], [(q@o.n[k]).normalized() for k in f])
    def ao(s, k=.55, h=.9):
        """grounded look: darker near the ground"""
        for i, p in enumerate(s.v):
            if s.c[i] is None: s.c[i] = k+(1-k)*min(1, max(0, p.y)/h)
    def obj(s, name, loc=(0, 0, 0)):
        mats = list(dict.fromkeys(ALIAS.get(m, (m,))[0] for m in s.mats)); tint = [LIN(ALIAS[m][1]) if m in ALIAS else (1, 1, 1) for m in s.mats]; cc = []; k = 0
        for i, f in enumerate(s.f):
            for _ in f: c = s.c[k]; k += 1; c = (1, 1, 1) if c is None else (c, c, c) if not hasattr(c, '__len__') else c; cc += [min(1, a*q) for a, q in zip(c, tint[s.m[i]])]+[1]
        s.m = [mats.index(ALIAS.get(s.mats[i], (s.mats[i],))[0]) for i in s.m]; s.mats = mats
        me = bpy.data.meshes.new(name); g = lambda p: (p[0], -p[2], p[1]); me.from_pydata([g(p) for p in s.v], [], s.f)
        for m in s.mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set('material_index', s.m); uv = me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv', [q for t in s.uv for q in t])
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); ca.data.foreach_set('color', cc)
        me.color_attributes.active_color = ca; me.color_attributes.render_color_index = 0
        me.normals_split_custom_set([g(n) for n in s.n]); o = bpy.data.objects.new(name, me); o.location = g(loc); bpy.context.scene.collection.objects.link(o); return o
def reset():
    for c in (bpy.data.objects, bpy.data.meshes, bpy.data.materials):
        for x in list(c): c.remove(x)
def export(name, objs):
    """objs: {node name: B or (B, origin)}; names ending -colonly / -convcolonly become colliders"""
    tris = 0
    for n, b in objs.items():
        b, loc = b if isinstance(b, tuple) else (b, (0, 0, 0)); b.obj(n, loc)
        if 'colonly' not in n: tris += sum(len(f)-2 for f in b.f)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', export_apply=True, export_yup=True, export_vertex_color='ACTIVE', export_materials='EXPORT', export_animations=False, export_tangents=False)
    reset(); print(name, 'tris', tris)
# --------------------------------------------------------------- buildings
def wall(b, col, a, c, h, th, holes, mo, mi, base=0., tops=None):
    """wall from a to c (x,z), outer side to the right of a->c when seen from above with -z up. holes: (s0,s1,y0,y1). tops: function s->height for ruins"""
    a, c = V((a[0], 0, a[1])), V((c[0], 0, c[1])); L = (c-a).length; d = (c-a)/L; o = V((0, 1, 0)).cross(d)*-1   # outward
    S = sorted({0, L, *[q for x in holes for q in x[:2]]}); Yc = sorted({base, h, min(base+.9, h), *[q for x in holes for q in x[2:]]})
    if tops: S = sorted({*S, *[L*i/round(L/.55) for i in range(round(L/.55)+1)]})
    S = [S[0]]+[q for p, q in zip(S, S[1:]) if q-p > .03]
    P = lambda s, y, k: a+d*s+V((0, y, 0))-o*(th*k); prev = None
    for i in range(len(S)-1):
        s0, s1 = S[i], S[i+1]; sm = (s0+s1)/2; H = min(h, tops(sm)) if tops else h; ys = [y for y in Yc if y < H-.05]+[H]
        for y0, y1 in zip(ys, ys[1:]):
            ym = (y0+y1)/2; inh = [q for q in holes if q[0] < sm < q[1] and q[2] < ym < q[3]]
            if inh: continue
            for B_, m0, m1 in ((b, mo, mi), (col, 'stone', 'stone')):
                if B_ is None: continue
                B_.poly(m0, [P(s0, y0, 0), P(s1, y0, 0), P(s1, y1, 0), P(s0, y1, 0)]); B_.poly(m1, [P(s1, y0, 1), P(s0, y0, 1), P(s0, y1, 1), P(s1, y1, 1)])
        if tops:
            for B_ in (b, col):
                B_.poly(mo, [P(s0, H, 1), P(s1, H, 1), P(s1, H, 0), P(s0, H, 0)])
                if prev is not None and abs(prev-H) > .02:
                    lo, hi = sorted((prev, H)); q = [P(s0, lo, 0), P(s0, lo, 1), P(s0, hi, 1), P(s0, hi, 0)]; B_.poly(mo, q if prev > H else q[::-1])
            prev = H
    for s0, s1, y0, y1 in holes:     # reveals
        e0, e1 = (min(y1, tops(s0-.08)), min(y1, tops(s1+.08))) if tops else (y1, y1)
        if min(e0, e1) <= y0+.05: continue
        for B_ in (b, col):
            if B_ is None: continue
            m = 'trim' if B_ is b else 'stone'
            B_.poly(m, [P(s0, y0, 1), P(s0, y0, 0), P(s0, e0, 0), P(s0, e0, 1)][::-1]); B_.poly(m, [P(s1, y0, 0), P(s1, y0, 1), P(s1, e1, 1), P(s1, e1, 0)][::-1])
            if not tops and y1 < h-.01: B_.poly(m, [P(s0, y1, 0), P(s1, y1, 0), P(s1, y1, 1), P(s0, y1, 1)][::-1])
            if y0 > base+.05: B_.poly(m, [P(s0, y0, 1), P(s1, y0, 1), P(s1, y0, 0), P(s0, y0, 0)][::-1])
    return a, d, o, L
def frame(b, a, d, o, s, y0, y1, w, kind, shutter, th=.35):
    """sill, lintel, frame, glass and shutters of an opening centred at s"""
    m = M((( d.x, 0, o.x, 0), (0, 1, 0, 0), (d.z, 0, o.z, 0), (0, 0, 0, 1))); m.translation = a+d*s     # local x along wall, z outward
    if m.determinant() < 0: m = m@M.Diagonal((-1, 1, 1, 1))
    ym = (y0+y1)/2; h = y1-y0
    b.box('trim', (0, y1+.11, .02), (w+.4, .22, .16), m)
    if kind == 'door':
        for q in (-1, 1): b.box('trim', (q*(w/2+.1), ym, .02), (.2, h, .14), m)
        b.box('trim', (0, .05, .2), (w+.3, .1, .5), m)
        return
    b.box('trim', (0, y0-.07, .06), (w+.36, .14, .26), m)
    if kind == 'glass':
        b.poly('dark', [m@V(p) for p in ((-w/2, y0, -.12), (w/2, y0, -.12), (w/2, y1, -.12), (-w/2, y1, -.12))], [(0, 0), (1, 0), (1, 1), (0, 1)])
        for x in (-w/2+.04, 0, w/2-.04): b.box('cream', (x, ym, -.09), (.07, h, .06), m, skip='zyY')
        for y in (y0+.04, y0+h*.62, y1-.04): b.box('cream', (0, y, -.085), (w, .07, .06), m, skip='zxX')
    if shutter:
        for q in (-1, 1): b.box(shutter, (q*(w*.75+.03), ym, .05), (w*.48, h+.04, .06), m, skip='z'); b.box(shutter, (q*(w*.75+.03), ym+h*.25, .09), (w*.44, .1, .03), m, skip='zyY')
def quoins(b, w, d, h):
    n = int(h/.42)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for i in range(n):
                l = .62 if i % 2 else .36; k = .36 if i % 2 else .62; b.box('trim', (sx*(w/2+.035-l/2), .21+i*.42, sz*(d/2+.035-k/2)), (l, .39, k), skip='yY')
def roof(b, col, w, d, h, rise, mat, over=.45, under='planks', th=.16):
    """gable roof, ridge along x"""
    e = d/2+over; y0 = h-rise*over/(d/2); x = w/2+over*.7
    for s in (-1, 1):
        o = [(-x, y0, s*e), (x, y0, s*e), (x, h+rise, 0), (-x, h+rise, 0)]; u = [(p[0], p[1]+th, p[2]) for p in o]
        if s < 0: o, u = [q[::-1] for q in (o, u)]; 
        b.poly(mat, u, [((p[0])/TILE[mat]*(-s)*-1, (p[1]-h)/TILE[mat]*math.hypot(rise, d/2)/rise) for p in u]); b.poly(under, o[::-1])
        lo = [(-x, y0, s*e), (x, y0, s*e), (x, y0+th, s*e), (-x, y0+th, s*e)]; b.poly('wood', lo if s > 0 else lo[::-1])
        for sx in (-1, 1): q = [(sx*x, y0, s*e), (sx*x, h+rise, 0), (sx*x, h+rise+th, 0), (sx*x, y0+th, s*e)]; b.poly('cream', q if s*sx < 0 else q[::-1])
        if col: col.poly('stone', u); col.poly('stone', o[::-1])
    k = int(2*x/.45)
    for i in range(k): b.box(mat, (-x+(i+.5)*2*x/k, h+rise+th+.02, 0), (2*x/k*.96, .16, .34), skip='y')
def chimney(b, x, y0, y1, z=0, mat='brick'):
    b.box(mat, (x, (y0+y1)/2, z), (.8, y1-y0, .7), skip='y'); b.box('trim', (x, y1+.06, z), (.98, .14, .88)); 
    for q in (-.2, .2): b.tube('tile', (x+q, y1+.1, z), (x+q, y1+.45, z), .13, .11, 6)
def house(w, d, h, rise, mo, rf, shutter, open_=False, floors=2, doors=((0, -1),), nwin=3, bdoor=None, chim=(-1, 1), quo=True, chmat='brick'):
    b, c = B(), B(); th = .35; W, D = w/2, d/2; wy = [1.0, 2.2]; up = 3.55
    # corners clockwise from above (looking down, -z up): front wall runs +x -> -x
    sides = [((W, -D), (-W, -D)), ((-W, -D), (-W, D)), ((-W, D), (W, D)), ((W, D), (W, -D))]
    for si, (a, q) in enumerate(sides):
        L = math.dist(a, q); holes = []; fr = []; lng = si in (0, 2); dw = 1.9
        if lng:
            n = nwin; dpos = [x for x, s in doors if (s < 0) == (si == 0)]
            for i in range(n):
                sx = (i+.5)/n*L; xpos = (W-sx) if si == 0 else (-W+sx); isd = any(abs(xpos-p*w) < w/n*.5 for p in dpos)
                if isd: holes.append((sx-dw/2, sx+dw/2, 0, 2.25)); fr.append((sx, 0, 2.25, dw, 'door', None))
                else: holes.append((sx-.5, sx+.5, *wy)); fr.append((sx, *wy, 1.0, 'open' if open_ else 'glass', shutter))
                if floors > 1: holes.append((sx-.45, sx+.45, up, up+1.15)); fr.append((sx, up, up+1.15, .9, 'glass', shutter))
        else:
            if bdoor and si in bdoor: holes.append((L/2-dw/2, L/2+dw/2, 0, 2.25)); fr.append((L/2, 0, 2.25, dw, 'door', None))
            elif open_ or floors > 1: holes.append((L*.5-.45, L*.5+.45, *wy)); fr.append((L*.5, *wy, .9, 'open' if open_ else 'glass', None))
            if floors > 1: holes.append((L*.5-.4, L*.5+.4, up, up+1.1)); fr.append((L*.5, up, up+1.1, .8, 'glass', shutter))
        A, dd, o, _ = wall(b, c, a, q, h, th, holes, mo, 'plaster')
        for f in fr: frame(b, A, dd, o, *f[:3], f[3], f[4], f[5])
    for s in (-1, 1):       # gables
        g = [(s*W, h, D), (s*W, h, -D), (s*W, h+rise, 0)]; g = g if s > 0 else g[::-1]; b.poly(mo, g); c.poly('stone', g)
        b.poly('dark', [(s*(W+.02), h+.5, .3), (s*(W+.02), h+.5, -.3), (s*(W+.02), h+1.2, -.3), (s*(W+.02), h+1.2, .3)][::s], [(0, 0), (1, 0), (1, 1), (0, 1)]); b.box('trim', (s*(W+.03), h+.45, 0), (.12, .1, .8))
    b.poly('cobble' if not open_ else 'planks', [(-W, .06, D), (W, .06, D), (W, .06, -D), (-W, .06, -D)]); c.poly('stone', [(-W, .06, D), (W, .06, D), (W, .06, -D), (-W, .06, -D)])
    for q in (b, c): q.box('planks', (0, 2.72, 0), (w-.4, .16, d-.4), skip='xXzZ')
    if open_:
        for i in range(4): b.box('wood', (-W+(i+.5)*w/4, 2.55, 0), (.2, .22, d-.5), skip='Y')
        b.box('planks', (W-1.4, .8, D-.9), (1.6, .08, .8)); 
        for x in (-.65, .65): b.box('wood', (W-1.4+x, .4, D-.9), (.09, .8, .6))
        c.box('stone', (W-1.4, .42, D-.9), (1.6, .84, .8))
    roof(b, c, w, d, h, rise, rf)
    for s in chim: chimney(b, s*(W-.7), h+rise*.6, h+rise+1.0, mat=chmat); c.box('stone', (s*(W-.7), h+rise+.3, 0), (.8, 1.6, .7))
    if quo: quoins(b, w, d, h)
    b.box('trim', (0, .16, 0), (w+.12, .32, d+.12), skip='yYxXzZ'); b.ao(); return b, c
def bld(name, *a, **k): b, c = house(*a, **k); export(name, {name: b, 'col-colonly': c})
P = {}
def prop(f): P[f.__name__] = f; return f
@prop
def house_a(): bld('house_a', 10, 7.6, 5.4, 3.3, 'stone', 'slate', 'shutter', chmat='stone')
@prop
def house_b(): bld('house_b', 8.6, 7, 3.4, 3.5, 'plaster', 'tile', 'shutter', open_=True, floors=1, doors=((0, -1), (0, 1)), chim=(1,))
@prop
def house_c(): bld('house_c', 13, 7, 5.2, 3.1, 'brick', 'slate', 'shutter_b', open_=True, doors=((-.3, -1), (.3, 1)), nwin=5, bdoor=(3,))
@prop
def farmhouse(): bld('farmhouse', 14, 8, 5.4, 3.5, 'stone', 'tile', 'shutter_b', open_=True, doors=((0, -1), (0, 1)), nwin=5, chmat='stone')
def ruin(name, w, d, h, seed, mo, mi):
    r = random.Random(seed); b, c = B(), B(); W, D = w/2, d/2; ph = [r.uniform(0, 9) for _ in range(4)]
    prof = [lambda t: 1.0-.72*t, lambda t: .28+.95*t, lambda t: 1.15-.5*t*t, lambda t: .62-.4*math.sin(t*pi)]
    sides = [((W, -D), (-W, -D)), ((-W, -D), (-W, D)), ((-W, D), (W, D)), ((W, D), (W, -D))]
    for i, (a, q) in enumerate(sides):
        L = math.dist(a, q); rnd = [r.uniform(-.09, .09) for _ in range(60)]; holes = []
        if i == 0: holes = [(L*.58, L*.58+2.1, 0, 9), (L*.2, L*.2+1.1, 1.0, 2.2)]
        if i == 1: holes = [(L*.55, L*.55+1.1, 1.0, 2.3)]
        if i == 2: holes = [(L*.2, L*.2+1.1, 1.0, 2.3), (L*.56, L*.56+2.0, 0, 9)]
        if i == 3: holes = [(L*.33, L*.33+2.2, 0, 9)]
        A, dd, o, _ = wall(b, c, a, q, h+1.2, .45, holes, mo, mi, tops=lambda s, f=prof[i], L=L, R=rnd: max(.7, h*(f(s/L)+R[int(s/.55) % 60])))
        for q_ in holes:
            if q_[3] < 5 and q_[2] > .1 and h*prof[i]((q_[0]+.5)/L) > 2.7: frame(b, A, dd, o, (q_[0]+q_[1])/2, q_[2], q_[3], q_[1]-q_[0], 'open', None)
    b.poly('cobble', [(-W, .05, D), (W, .05, D), (W, .05, -D), (-W, .05, -D)])
    for i in range(46):       # rubble heaps against the low corner and inside
        cx, cz = ((W*.72, -D*.55), (-W*.55, D*.5), (W*.9, D*.7))[i % 3]; s = r.uniform(.16, .62); x, z = r.gauss(cx, .75), r.gauss(cz, .7); k = max(0, .55-math.hypot(x-cx, z-cz)*.4)*r.random()
        b.box(mo if i % 4 else 'trim', (0, 0, 0), (s, s*.6, s*.75), mt((x, s*.2+k, z), r.uniform(0, 6), r.uniform(-.5, .5), r.uniform(-.5, .5)))
    for x, z, s in ((W*.72, -D*.55, 1.3), (-W*.55, D*.5, 1.1)): c.box('stone', (x, .2, z), (s, .4, s))
    for p0, p1 in (((-W+.3, h*.95, -D+.6), (W*.35, .2, -D*.1)), ((-W+.4, h*.8, 0), (W*.2, .3, D*.45)), ((-W+.3, h*.98, D-.5), (W*.1, h*.72, D-.6)), ((-W*.5, h*1.0, -D+.3), (-W*.4, h*.95, D-.3))):
        a, q = V(p0), V(p1); m = (q-a).to_track_quat('Z', 'Y').to_matrix().to_4x4(); m.translation = (a+q)/2; b.box('charred', (0, 0, 0), (.2, .22, (q-a).length), m)
    b.ao(.5); export(name, {name: b, 'col-colonly': c})
@prop
def ruin_a(): ruin('ruin_a', 9.4, 7.4, 4.6, 4, 'stone', 'plaster')
@prop
def ruin_b(): ruin('ruin_b', 8.2, 6.6, 4.0, 11, 'brick', 'plaster')
@prop
def church():
    b, c = B(), B(); th = .5; w, d, h, rise = 18.6, 9.4, 6.4, 4.6; W, D = w/2, d/2; ox = 3.4
    sides = [((W+ox, -D), (-W+ox, -D)), ((-W+ox, -D), (-W+ox, D)), ((-W+ox, D), (W+ox, D)), ((W+ox, D), (W+ox, -D))]
    for i, (a, q) in enumerate(sides):
        L = math.dist(a, q); holes = []; fr = []
        if i in (0, 2):
            for k in range(5):
                s = (k+.5)/5*L
                if k == (3 if i == 0 else 1): holes.append((s-1, s+1, 0, 2.6)); fr.append((s, 0, 2.6, 2.0, 'door'))
                else: holes.append((s-.55, s+.55, 1.9, 5.1)); fr.append((s, 1.9, 5.1, 1.1, 'glass'))
        if i == 3: holes.append((L/2-.9, L/2+.9, 2.2, 5.9)); fr.append((L/2, 2.2, 5.9, 1.8, 'glass'))
        A, dd, o, _ = wall(b, c, a, q, h, th, holes, 'stone', 'plaster')
        for f in fr: frame(b, A, dd, o, *f, None)
        if i in (0, 2):
            for k in range(6): s = min(L-.4, max(.4, k/5*L)); p = A+dd*s+o*.3; b.box('stone', (p.x, 2.4, p.z), (.75, 4.8, .8), skip='y'); b.box('trim', (p.x, 4.86, p.z), (.85, .14, .95)); c.box('stone', (p.x, 2.4, p.z), (.75, 4.8, .8), skip='y')
    g = [(W+ox, h, D), (W+ox, h, -D), (W+ox, h+rise, 0)]; b.poly('stone', g); c.poly('stone', g)
    b.poly('cobble', [(-W+ox, .06, D), (W+ox, .06, D), (W+ox, .06, -D), (-W+ox, .06, -D)])
    rb, rc = B(), B(); roof(rb, rc, w, d, h, rise, 'slate'); b.merge(rb, mt((ox, 0, 0))); c.merge(rc, mt((ox, 0, 0)))
    for k in range(4):
        for s in (-1, 1): b.box('wood', (ox+1+k*1.6, .42, s*2.3), (.45, .84, 2.6)); c.box('stone', (ox+1+k*1.6, .42, s*2.3), (.45, .84, 2.6), skip='y')
    t = 3.2; X = -W+ox-t+.3; H = 14.5     # tower
    b.box('stone', (X, H/2, 0), (t*2, H, t*2), skip='yY'); c.box('stone', (X, H/2, 0), (t*2, H, t*2), skip='y')
    for y in (5.2, 10.2, H-.1): b.box('trim', (X, y, 0), (t*2+.36, .3, t*2+.36))
    for i in range(4):
        m = mt((X, 0, 0), i*pi/2); 
        for x in (-.95, .95): b.box('dark', (x, 12.2, t+.02), (1.1, 2.6, .06), m, uv01=True); b.box('trim', (x, 13.6, t+.05), (1.5, .24, .2), m); b.box('trim', (x, 10.82, t+.05), (1.4, .2, .24), m); [b.box('cream', (x, 11.2+k*.42, t+.07), (1.1, .1, .12), m) for k in range(6)]
        for q in (-1, 1): b.box('trim', (q*(t-.2), H/2, t-.17), (.5, H, .42), m, skip='yY')
        if i != 1: b.box('dark', (0, 7.6, t+.02), (.7, 1.6, .06), m, uv01=True); b.box('trim', (0, 8.5, t+.05), (1.1, .2, .2), m)
        b.poly('slate', [m@V((-t-.35, H, t+.35)), m@V((t+.35, H, t+.35)), m@V((0, H+8.5, 0))], [(-1.2, 0), (1.2, 0), (0, 3)]); c.poly('stone', [m@V((-t, H, t)), m@V((t, H, t)), m@V((0, H+8.5, 0))])
    b.box('rust', (X, H+9.2, 0), (.08, 1.6, .08)); b.box('rust', (X, H+9.5, 0), (.08, .08, .8)); quo = B(); quoins(quo, w, d, h); b.merge(quo, mt((ox, 0, 0)))
    b.ao(.5, 1.2); export('church', {'church': b, 'col-colonly': c})
@prop
def barn():
    b, c = B(), B(); w, d, h, rise = 14, 8.6, 4.2, 3.6; W, D = w/2, d/2
    for i, (a, q) in enumerate([((W, -D), (-W, -D)), ((-W, -D), (-W, D)), ((-W, D), (W, D)), ((W, D), (W, -D))]):
        L = math.dist(a, q); holes = [(L/2-1.7, L/2+1.7, 0, 3.4)] if i in (0, 2) else [(L/2-.5, L/2+.5, 1.3, 2.3)]; lo = [(s0, s1, y0, min(y1, 1.0)) for s0, s1, y0, y1 in holes if y0 < 1]; hi = [(s0, s1, max(1.0, y0), y1) for s0, s1, y0, y1 in holes]
        wall(b, c, a, q, 1.0, .4, lo, 'stone', 'stone'); wall(b, c, a, q, h, .25, hi, 'planks', 'planks', base=1.0)
        if i in (0, 2):
            z = -D-.12 if i == 0 else D+.12
            for s in (-1, 1): b.box('shutter_b', (s*2.65, 1.75, z), (1.8, 3.4, .1)); b.box('cream', (s*2.65, 1.75, z*1.012), (.16, 3.6, .1), mt() if 0 else M.Translation((s*2.65, 1.75, 0))@M.Rotation(s*.48, 4, 'Z')@M.Translation((-s*2.65, -1.75, 0))); [b.box('cream', (s*2.65, y, z*1.012), (1.8, .16, .1)) for y in (.15, 3.35)]
            b.box('wood', (0, 3.55, z), (4, .24, .2))
        for k in range(7 if i in (0, 2) else 5):
            s = k/(6 if i in (0, 2) else 4)*L; pa, pq = V((a[0], 0, a[1])), V((q[0], 0, q[1])); p = pa+(pq-pa)*(s/L); 
            if not (i in (0, 2) and k == 3): b.box('wood', (p.x*1.004, 2.6, p.z*1.006), (.24, 3.2, .24), skip='yY')
    for s in (-1, 1): g = [(s*W, h, D), (s*W, h, -D), (s*W, h+rise, 0)]; g = g if s > 0 else g[::-1]; b.poly('planks', g); b.poly('planks', [V(p)-V((s*.2, 0, 0)) for p in g[::-1]]); c.poly('stone', g)
    fl = [(-W, .05, D), (W, .05, D), (W, .05, -D), (-W, .05, -D)]; b.poly('dirt', fl); c.poly('stone', fl)
    for x, y, z in ((-5.6, .45, 2.6), (-5.6, .45, 1.4), (-5.5, 1.3, 2.1), (5.6, .45, -2.6), (4.2, .45, -2.8), (5.2, .45, 2.6)): b.box('straw', (x, y, z), (1.3, .85, 1.0)); c.box('stone', (x, y, z), (1.3, .85, 1.0))
    roof(b, c, w, d, h, rise, 'tile', .6); b.ao(); export('barn', {'barn': b, 'col-colonly': c})
@prop
def mill():
    b, c = B(), B(); n = 12
    ring = lambda r, y: [V((math.cos(2*pi*(i+.5)/n)*r, y, -math.sin(2*pi*(i+.5)/n)*r)) for i in range(n+1)]
    lv = [(3.7, 0), (3.62, .9), (3.3, 4.5), (2.95, 9.2)]
    for (r0, y0), (r1, y1) in zip(lv, lv[1:]):
        a, q = ring(r0, y0), ring(r1, y1)
        for i in range(n):
            nn = [(p-V((0, p.y, 0))).normalized() for p in (a[i], a[i+1], q[i+1], q[i])]; u0, u1 = i*.75, (i+1)*.75
            for B_ in (b, c): B_.poly('stone', [a[i], a[i+1], q[i+1], q[i]], [(u0, y0/2.5), (u1, y0/2.5), (u1, y1/2.5), (u0, y1/2.5)], None, nn)
    a, q, t = ring(3.35, 9.1), ring(3.35, 9.4), V((0, 12.6, 0))
    for i in range(n): b.poly('cream', [a[i], a[i+1], q[i+1], q[i]]); b.poly('slate', [q[i], q[i+1], t], [(i*.55, 0), (i*.55+.55, 0), (i*.55+.27, 1.5)]); c.poly('stone', [a[i], a[i+1], t]); b.poly('planks', [a[i+1], a[i], V((0, 9.1, 0))])
    f = mt((0, 0, 0)); b.box('trim', (0, 1.15, -3.55), (1.7, 2.3, .4)); b.box('shutter', (0, 1.08, -3.72), (1.25, 2.15, .12)); 
    for y, an in ((4.8, 0), (7.4, .5), (5.5, 2.4), (3.0, 1.7), (6.8, 3.6)): m = mt((0, 0, 0), an); r = 3.7-.082*y; b.box('trim', (0, y, -r), (1.05, 1.35, .3), m); b.box('dark', (0, y, -r-.12), (.7, 1.0, .1), m, uv01=True)
    b.tube('wood', (0, 9.9, -1.5), (0, 9.9, -4.4), .22, .2); 
    for i in range(4):
        m = M.Translation((0, 9.9, -4.2))@M.Rotation(i*pi/2+.42, 4, 'Z'); b.box('wood', (0, 3.5, 0), (.2, 7, .18), m)
        for k in range(13): b.box('cream', (.55, 1.2+k*.45, 0), (1.3, .07, .06), m, skip='xX')
        for x in (.05, .62, 1.2): b.box('cream', (x, 3.9, .03), (.07, 5.6, .06), m, skip='yY')
        b.poly('canvas', [m@V(p) for p in ((.1, 1.2, -.05), (1.15, 1.2, -.05), (1.15, 4.6, -.05), (.1, 4.6, -.05))]); b.poly('canvas', [m@V(p) for p in ((.1, 1.2, -.045), (.1, 4.6, -.045), (1.15, 4.6, -.045), (1.15, 1.2, -.045))])
    for s in (-1, 1): b.box('trim', (s*1.1, .12, -4), (.5, .5, .5))
    b.ao(.5); export('mill', {'mill': b, 'col-colonly': c})
@prop
def bridge():
    """road along z, deck surface at y=0"""
    b, c = B(), B(); Lh, W = 8.2, 3.1; n = 10; ar = [(3.6*math.cos(pi*i/n), -1.9+1.35*math.sin(pi*i/n)) for i in range(n+1)]
    for s in (-1, 1):
        x = s*W; pts = [(-3.6, -3), (-Lh, -3), (-Lh, 0), (Lh, 0), (Lh, -3), (3.6, -3)]
        q = lambda P: [V((x, y, z)) for z, y in P]; f = lambda P: b.poly('stone', q(P) if s < 0 else q(P[::-1])) 
        f([(Lh, 0), (Lh, -3), (3.6, -3), (3.6, -1.9)][::1]); f([(-3.6, -1.9), (-3.6, -3), (-Lh, -3), (-Lh, 0)])
        top = [(3.6*math.cos(pi*i/n), 0) for i in range(n+1)]; f([(Lh, 0), ar[0], top[0]]); f([top[-1], ar[-1], (-Lh, 0)])
        for i in range(n): f([top[i], ar[i], ar[i+1], top[i+1]])
        for i in range(n): a0, a1 = pi*i/n, pi*(i+1)/n; am = (a0+a1)/2; b.box('trim', (x+s*.05, -1.9+1.55*math.sin(am), 3.8*math.cos(am)), (.2, .42, 1.12), M.Translation((0, -1.9, 0))@M() @M.Translation((0, 1.9, 0)) if 0 else (lambda C: M.Translation(C)@M.Rotation(pi/2-am if True else 0, 4, 'X')@M.Translation(-C))(V((x+s*.05, -1.9+1.55*math.sin(am), 3.8*math.cos(am)))))
        b.box('stone', (s*(W-.05), .4, 0), (.5, .84, Lh*2), skip='y'); c.box('stone', (s*(W-.05), .45, 0), (.5, .94, Lh*2))
        for k in range(14): b.box('trim', (s*(W-.05), .88, -Lh+(k+.5)*Lh*2/14), (.62, .16, Lh*2/14*.96))
        for z in (-Lh, Lh): b.box('trim', (s*(W-.05), .5, z), (.8, 1.25, .8)); c.box('stone', (s*(W-.05), .5, z), (.8, 1.25, .8))
    for i in range(n): b.poly('stone', [V((-W, ar[i][1], ar[i][0])), V((-W, ar[i+1][1], ar[i+1][0])), V((W, ar[i+1][1], ar[i+1][0])), V((W, ar[i][1], ar[i][0]))])
    b.poly('cobble', [(-W, 0, Lh+.6), (W, 0, Lh+.6), (W, 0, -Lh-.6), (-W, 0, -Lh-.6)]); c.box('stone', (0, -.5, 0), (W*2, 1.0, Lh*2+1.6))
    for z in (-1, 1): c.box('stone', (0, -1.6, z*6), (W*2, 2.4, 4.4))
    export('bridge', {'bridge': b, 'col-colonly': c})
# --------------------------------------------------------------- cover
def cbox(c, s, m=None): b = B(); b.box('stone', c, s, m); return b
def wallseg(name, L, H, seed, broken=False):
    r = random.Random(seed); b = B(); n = int(L/.5); f = (lambda t: H*(1-.75*max(0, t-.35)/.65)) if broken else (lambda t: H)
    for i in range(n):
        x = -L/2+(i+.5)*L/n; h = f(i/(n-1))-.14; b.box('stone', (x, h/2-.15, 0), (L/n, h+.3, .5), skip='yY'+('' if i == 0 else 'x')+('' if i == n-1 else 'X') if not broken else 'y')
        hh = r.uniform(.13, .22); b.box('trim', (0, 0, 0), (L/n*.95, hh, r.uniform(.56, .64)), mt((x, h+hh/2, 0), r.uniform(-.05, .05), 0, r.uniform(-.04, .04)))
    if broken:
        for _ in range(9): s = r.uniform(.14, .38); b.box('stone', (0, 0, 0), (s, s*.65, s*.8), mt((L/2-r.uniform(-.3, 1), s*.2, r.gauss(0, .45)), r.uniform(0, 6), r.uniform(-.4, .4), 0))
    b.ao(.6, .7); export(name, {name: b, 'c-convcolonly': cbox((0, H/2-.1, 0), (L, H+.2, .5)) if not broken else cbox((-L*.16, H/2-.12, 0), (L*.66, H+.1, .5))})
@prop
def wall_seg(): wallseg('wall_seg', 3, 1.08, 1)
@prop
def wall_broken(): wallseg('wall_broken', 3, 1.05, 2, True)
def bag(b, m, l=.62, w=.36, h=.2, tone=1.):
    pr = [(-.5, -.18), (-.3, -.5), (.3, -.5), (.5, -.18), (.42, .32), (.0, .5), (-.42, .32)]; xs = [(-.5, .55), (-.34, .95), (.34, .95), (.5, .55)]; n = len(pr)
    R = [[V((x*l, y*h*k, z*w*k)) for z, y in pr] for x, k in xs]; N = [V((0, y*1.3, z)).normalized() for z, y in pr]
    for i in range(3):
        for j in range(n):
            k = (j+1) % n; q = [R[i][j], R[i+1][j], R[i+1][k], R[i][k]]; nx = [(-.6, 0, 0, -.6), (0, 0, 0, 0), (0, .6, .6, 0)][i]; nn = [(m.to_3x3()@(N[a]+V((e, 0, 0)))).normalized() for a, e in zip((j, j, k, k), nx)]
            b.poly('sandbag', [m@p for p in q], [(xs[i][0]+.5, j/n), (xs[i+1][0]+.5, j/n), (xs[i+1][0]+.5, (j+1)/n), (xs[i][0]+.5, (j+1)/n)], [tone]*4, nn)
    for e, s in ((0, 1), (3, -1)): b.poly('sandbag', [m@p for p in R[e]][::-s], [(.03, .5)]*n, [tone*.9]*n)
def bags(b, path, rows, seed, w=.42):
    """path: function t (metres) -> (x,z,yaw), rows: list of (t0,t1)"""
    r = random.Random(seed)
    for k, (t0, t1) in enumerate(rows):
        n = max(1, round((t1-t0)/.56)); 
        for i in range(n):
            t = t0+(i+.5)*(t1-t0)/n; x, z, y = path(t); bag(b, mt((x, .1+k*.185, z), y+r.uniform(-.06, .06), 0, r.uniform(-.03, .03)), (t1-t0)/n*1.07, w*r.uniform(.94, 1.06), .22, r.uniform(.84, 1.06)*(.72 if k == 0 else 1))
@prop
def sandbag_wall():
    b = B(); bags(b, lambda t: (t, -.09, 0), [(-1.5, 1.5), (-1.45, 1.4)], 3); bags(b, lambda t: (t, .12, 0), [(-1.55, 1.45)], 4, .4)
    b2 = B(); bags(b2, lambda t: (t, 0, 0), [(-1.45, 1.4), (-1.35, 1.35), (-1.4, 1.3)], 5, .46); b.merge(b2, mt((0, .38, 0))); export('sandbag_wall', {'sandbag_wall': b, 'c-convcolonly': cbox((0, .46, 0), (3, .98, .5))})
@prop
def sandbag_arc():
    """opens toward +z, protects toward -z"""
    b = B(); R = 1.75; f = lambda t: (math.sin(t/R)*R, -math.cos(t/R)*R+.9, -t/R); a = R*1.35
    bags(b, f, [(-a, a), (-a+.1, a-.2), (-a+.1, a-.1), (-a+.3, a-.3), (-a+.3, a-.5)], 8, .48); o = {'sandbag_arc': b}
    for i in range(5): t = (-a+(i+.5)*2*a/5); x, z, y = f(t); o[f'c{i}-convcolonly'] = cbox((0, .46, 0), (1.0, .98, .5), mt((x, 0, z), y))
    export('sandbag_arc', o)
@prop
def crate(): b = B(); b.box('crate', (0, .45, 0), (.9, .9, .9), uv01=True); b.ao(.6, .5); export('crate', {'crate': b, 'c-convcolonly': cbox((0, .45, 0), (.9, .9, .9))})
@prop
def crates():
    b = B(); o = {'crates': b}
    for i, (x, y, z, s, r) in enumerate(((-.5, 0, 0, .95, .08), (.52, 0, .05, .9, -.1), (-.1, .92, .02, .72, .35), (.2, 0, 1.0, .75, .6))): b.box('crate', (0, s/2, 0), (s, s, s), mt((x, y, z), r), uv01=True); o[f'c{i}-convcolonly'] = cbox((0, s/2, 0), (s, s, s), mt((x, y, z), r))
    b.ao(.6, .5); export('crates', o)
def drum(b, p, mat='paint_olive', r=.29, h=.88, band='metal', m=None):
    t = B(); t.tube(mat, (0, 0, 0), (0, h, 0), r, r, 12)
    for y in (.02, h*.34, h*.66, h-.02): t.tube(band if y in (.02, h-.02) else mat, (0, y-.02, 0), (0, y+.02, 0), r+.018, None, 12)
    b.merge(t, M.Translation(p)@(m or M()))
def ccyl(p, r, h): b = B(); b.tube('stone', p, V(p)+V((0, h, 0)), r, r, 8); return b
@prop
def fuel_drum(): b = B(); drum(b, (0, 0, 0), 'paint_red'); b.ao(.6, .4); export('fuel_drum', {'fuel_drum': b, 'c-convcolonly': ccyl((0, 0, 0), .3, .88)})
@prop
def barrel():
    b = B(); lv = [(.24, 0), (.29, .25), (.31, .45), (.29, .65), (.24, .9)]
    for (a, y), (c, z) in zip(lv, lv[1:]): b.tube('planks', (0, y, 0), (0, z, 0), a, c, 10, caps=y == 0 or z == .9)
    for y, r in ((.12, .275), (.3, .305), (.6, .305), (.78, .275)): b.tube('metal', (0, y-.025, 0), (0, y+.025, 0), r, None, 10)
    b.ao(.6, .4); export('barrel', {'barrel': b, 'c-convcolonly': ccyl((0, 0, 0), .3, .9)})
@prop
def fuel_stack():
    b = B(); cols = ['paint_red', 'paint_olive', 'paint_olive', 'paint_red', 'paint_olive', 'rust', 'paint_olive']
    for i, (x, z) in enumerate(((-.95, -.32), (-.32, -.32), (.32, -.3), (.95, -.34), (-.65, .32), (0, .3), (.65, .3))): drum(b, (x, .1, z), cols[i])
    L = M.Rotation(pi/2, 4, 'Z'); drum(b, (.1, 1.28, -.05), 'paint_olive', m=L); 
    for x in (-1, -.3, .4, 1.05): b.box('planks', (x, .04, 0), (.2, .1, 1.5))
    b.ao(.6, .5); export('fuel_stack', {'fuel_stack': b, 'c-convcolonly': cbox((0, .5, 0), (2.5, 1.0, 1.25)), 'd-convcolonly': cbox((-.35, 1.25, -.05), (.9, .5, .56))})
@prop
def hay_bale():
    r = random.Random(4); b = B()
    for x, y, z, l in ((-.72, .28, -.27, 1.35), (.7, .28, -.25, 1.35), (-.7, .28, .3, 1.35), (.72, .28, .32, 1.35), (-.35, .82, 0, 1.35), (.95, .8, .05, .9)):
        m = mt((x, y, z), r.uniform(-.06, .06)); b.box('straw', (0, 0, 0), (l, .52, .54), m)
        for q in (-.3, .3): b.box('wood', (q*l*.9, 0, 0), (.025, .545, .565), m)
    b.ao(.6, .5); export('hay_bale', {'hay_bale': b, 'c-convcolonly': cbox((0, .54, .02), (2.75, 1.08, 1.1))})
@prop
def fence():
    b = B(); 
    for x in (-1.5, 0): b.box('wood', (x, .55, 0), (.13, 1.2, .13), skip='y')
    for y in (.45, .9): b.box('planks', (0, y, .08), (3, .13, .05), mt((0, 0, 0), 0, 0, .012))
    b.ao(.6, .4); export('fence', {'fence': b, 'c-convcolonly': cbox((0, .5, .05), (3, 1.0, .12))})
@prop
def hedgehog():
    b = B()
    for m in (mt((0, .62, 0), 0, .62, .78), mt((0, .62, 0), 2.09, .62, .78), mt((0, .62, 0), 4.19, .62, .78)):
        b.box('rust', (0, 0, .05), (.14, 1.9, .025), m); b.box('rust', (0, 0, -.05), (.14, 1.9, .025), m); b.box('rust', (0, 0, 0), (.025, 1.9, .1), m)
    b.ao(.6, .4); export('hedgehog', {'hedgehog': b, 'c-convcolonly': cbox((0, .5, 0), (1.0, 1.0, 1.0))})
@prop
def well():
    b = B(); n = 10
    for i in range(n): a = 2*pi*i/n; m = mt((0, 0, 0), a); b.box('stone', (0, .42, -.95), (.62, .84, .3), m, skip='y'); b.box('trim', (0, .88, -.95), (.62, .12, .42), m)
    b.tube('dark', (0, .3, 0), (0, .32, 0), .85, seg=n)
    for s in (-1, 1): b.box('wood', (s*.95, 1.3, 0), (.14, 1.9, .14))
    b.tube('wood', (-1, 1.75, 0), (1, 1.75, 0), .09, seg=6)
    for s in (-1, 1): q = [(-1.3, 2.05, s*.85), (1.3, 2.05, s*.85), (1.3, 2.7, 0), (-1.3, 2.7, 0)]; b.poly('slate', q if s > 0 else q[::-1]); b.poly('planks', q[::-1] if s > 0 else q)
    b.ao(.55, .6); export('well', {'well': b, 'c-convcolonly': ccyl((0, 0, 0), 1.15, .95)})
@prop
def pole():
    b = B(); b.tube('bark', (0, -.3, 0), (0, 7.2, 0), .13, .09, 7); 
    for y in (6.3, 6.85): b.box('wood', (0, y, -.1), (1.7, .11, .1)); [b.tube('cream', (x, y+.05, -.1), (x, y+.2, -.1), .035, seg=5) for x in (-.75, -.35, .35, .75)]
    export('pole', {'pole': b, 'c-convcolonly': ccyl((0, 0, 0), .14, 7)})
@prop
def flagpole(): b = B(); b.box('trim', (0, .15, 0), (.8, .3, .8), skip='y'); b.tube('cream', (0, .3, 0), (0, 8, 0), .055, .04, 8); b.tube('metal', (0, 8, 0), (0, 8.14, 0), .08, .05, 8); export('flagpole', {'flagpole': b, 'c-convcolonly': ccyl((0, 0, 0), .1, 8)})
@prop
def crater():
    r = random.Random(3); b = B(); n = 14; lv = [(0, .03), (.9, .05), (1.5, .14), (1.9, .2), (2.5, .0)]; jit = [r.uniform(.9, 1.1) for _ in range(n)]
    R = [[V((math.cos(2*pi*i/n)*q*jit[i % n], y, -math.sin(2*pi*i/n)*q*jit[i % n])) for i in range(n+1)] for q, y in lv]; cl = [.45, .5, .75, 1, .9]
    for k in range(len(lv)-1):
        for i in range(n): q = [R[k][i], R[k+1][i], R[k+1][i+1], R[k][i+1]]; b.poly('mud', [q[0], q[1], q[2]] if k == 0 else q, [(p.x/3, p.z/3) for p in (q[:3] if k == 0 else q)], [cl[k], cl[k+1], cl[k+1], cl[k]][:3 if k == 0 else 4])
    export('crater', {'crater': b})
# --------------------------------------------------------------- base things
def tent_(name, mat, band, L=6.4, W=4.6, H=2.9):
    b = B(); w, h = W/2, 1.1; z = L/2; sag = .1
    sec = lambda zz, k: [(-w, h, zz), (-w*.5, h+(H-h)*.5-k*.06, zz), (0, H-k*sag, zz), (w*.5, h+(H-h)*.5-k*.06, zz), (w, h, zz)]; S = [sec(-z, 0), sec(-z/3, 1), sec(z/3, 1), sec(z, 0)]
    for a, q in zip(S, S[1:]):
        for i in range(4): f = [a[i+1], a[i], q[i], q[i+1]]; f = f[::-1]; b.poly(mat, f); b.poly(mat, [V(p)-V((0, .03, 0)) for p in f[::-1]])
    for s in (-1, 1):
        q = [(s*w, .0, z), (s*w, .0, -z), (s*w, h, -z), (s*w, h, z)]; b.poly(mat, q if s > 0 else q[::-1]); b.poly(mat, [V(p)-V((s*.03, 0, 0)) for p in (q[::-1] if s > 0 else q)])
        q = [(-w, 0, s*z), (-w*.35, 0, s*z), (-w*.12, H-.25, s*z), (0, H, s*z), (-w, h, s*z)]; q2 = [(-x, y, zz) for x, y, zz in q][::-1]
        for f in (q, q2): b.poly(mat, f if s > 0 else f[::-1]); b.poly(mat, [V(p)-V((0, 0, s*.03)) for p in (f[::-1] if s > 0 else f)])
        for zz in (-z, -z/3, z/3, z): b.tube('cream', (s*w, h, zz), (s*(w+1.3), 0, zz), .012, seg=3, caps=False); b.box('wood', (s*(w+1.3), .1, zz), (.05, .25, .05))
        for zz in (-z, z): b.box('wood', (0, H/2, zz*.985), (.09, H, .09), skip='yY')
        q = [(s*w*1.005, h+.02, .45), (s*w*1.005, h+.02, -.45), (0, H-sag+.03, -.45), (0, H-sag+.03, .45)]; b.poly(band, q if s > 0 else q[::-1])
    b.ao(.6, .8); export(name, {name: b, 'c-convcolonly': (lambda c: (c.prism('stone', [(-w, 0), (w, 0), (w, h), (0, H), (-w, h)], -z, z), c)[1])(B())})
@prop
def tent_us(): tent_('tent_us', 'canvas_us', 'paint_blue')
@prop
def tent_de(): tent_('tent_de', 'canvas_de', 'paint_orange')
@prop
def radio_mast():
    b = B(); H = 14; r0, r1 = .55, .16; q = [(math.cos(a), math.sin(a)) for a in (.5, .5+2*pi/3, .5+4*pi/3)]; at = lambda i, t: V((q[i][0]*(r0+(r1-r0)*t), t*H, q[i][1]*(r0+(r1-r0)*t)))
    for i in range(3):
        b.tube('metal', at(i, 0), at(i, 1), .035, .025, 5)
        for k in range(12): t0, t1 = k/12, (k+1)/12; b.tube('metal', at(i, t0), at((i+1) % 3, t1), .014, seg=3, caps=False); b.tube('metal', at(i, t1), at((i+1) % 3, t1), .014, seg=3, caps=False)
        for h in (.6, .95): p = V((q[i][0]*5, 0, q[i][1]*5)); b.tube('metal', at(i, h), p, .01, seg=3, caps=False)
    b.tube('metal', (0, H, 0), (0, H+3, 0), .03, .01, 5); b.box('trim', (0, .1, 0), (1.5, .25, 1.5), skip='y'); b.tube('paint_red', (0, H-.1, 0), (0, H+.25, 0), .09, seg=6)
    export('radio_mast', {'radio_mast': b, 'c-convcolonly': ccyl((0, 0, 0), .6, 12)})
@prop
def bunker():
    b, c = B(), B(); w, d, h = 9, 7, 2.7; W, D = w/2, d/2
    for i, (a, q) in enumerate([((W, -D), (-W, -D)), ((-W, -D), (-W, D)), ((-W, D), (W, D)), ((W, D), (W, -D))]):
        L = math.dist(a, q); holes = {0: [(1.0, 3.2, 1.15, 1.65), (5.8, 8.0, 1.15, 1.65)], 2: [(L/2-.8, L/2+.8, 0, 2.15)]}.get(i, [(L/2-1, L/2+1, 1.15, 1.65)]); wall(b, c, a, q, h, .7, holes, 'concrete', 'concrete')
    for B_ in (b, c): B_.box('concrete', (0, h+.3, 0), (w+.9, .6, d+.9)); B_.poly('concrete', [(-W, .05, D), (W, .05, D), (W, .05, -D), (-W, .05, -D)])
    r = B(); 
    for k in range(3): bags(r, lambda t, k=k: (t, 0, 0), [(-W, W-.3*k)], k, .45); 
    b.merge(r, mt((0, h+.6, -D-.1))); r = B(); bags(r, lambda t: (t, 0, 0), [(-W, W), (-W+.2, W-.3), (-W+.4, W-.5)], 9, .5); b.merge(r, mt((0, 0, -D-.45))); c.box('stone', (0, .3, -D-.45), (w, .6, .5))
    b.ao(.6); export('bunker', {'bunker': b, 'col-colonly': c})
# --------------------------------------------------------------- vehicles, -z forward, wheels as nodes Wheel_*
def wheel(hub):
    b = B(); w = .13; b.tube('rubber', (-w, 0, 0), (w, 0, 0), .46, seg=14); 
    for s in (-1, 1): b.tube(hub, (s*w, 0, 0), (s*(w+.012), 0, 0), .27, .25, 12); b.tube(hub, (s*w, 0, 0), (s*(w+.06), 0, 0), .1, .08, 8)
    for i in range(14): a = 2*pi*i/14; b.box('rubber', (0, 0, 0), (w*2+.02, .05, .09), M.Rotation(a, 4, 'X')@M.Translation((0, .455, 0)))
    return b
def truck(name, body, canv, acc, us, wreck=False):
    r = random.Random(5); b = B(); fr = -2.35; dark = 'metal' if not wreck else 'rust'
    for s in (-1, 1): b.box(dark, (s*.42, .72, .25), (.12, .18, 5.7))
    # bonnet, grille, wings
    if us: b.prism(body, [(-.55, 0), (.55, 0), (.55, .55), (.35, .68), (-.35, .68), (-.55, .55)], 0, 1.35, mt((0, .85, -3.0)))
    else: b.prism(body, [(-.58, 0), (.58, 0), (.56, .45), (.4, .66), (.12, .74), (-.12, .74), (-.4, .66), (-.56, .45)], 0, 1.35, mt((0, .85, -3.0)))
    for i in range(7): b.box('metal', (-.42+i*.14, 1.15, -3.03), (.05, .55, .05))
    b.box(body, (0, .72, -3.12), (2.0, .16, .1)); 
    for s in (-1, 1):
        b.tube('cream', (s*.78, 1.12, -3.0), (s*.78, 1.12, -3.1), .13, seg=10); b.tube(body, (s*.78, 1.12, -2.8), (s*.78, 1.12, -3.0), .08, .14, 10)
        m = mt((s*.82, 0, fr)); b.prism(body, [(.62, .75), (.6, .98), (.35, 1.1), (-.35, 1.1), (-.72, .85), (-.72, .78), (-.33, 1.03), (.33, 1.03), (.54, .93), (.56, .75)][::-1], -.24, .24, m@M.Rotation(pi/2, 4, 'Y')); b.box(body, (s*.88, .62, -1.35), (.34, .06, 1.1)); b.box(dark, (s*.5, .72, -1.3), (.5, .36, .6))
    # cab
    cz = -1.05; b.box(body, (0, 1.2, cz), (1.86, .8, 1.25)); b.box(body, (0, 2.32, cz+.05), (1.8, .1, 1.3))
    for s in (-1, 1):
        for z in (-.58, .58): b.box(body, (s*.87, 1.95, cz+z), (.09, .72, .09))
        b.box(acc, (s*.94, 1.24, cz), (.03, .3, 1.1)); b.box('dark', (s*.86, 1.95, cz), (.02, .66, 1.08), uv01=True)
    b.box('dark', (0, 1.95, cz-.56), (1.66, .66, .02), uv01=True); b.box(body, (0, 1.95, cz-.58), (.06, .7, .06)); b.box(body, (0, 1.95, cz+.58), (1.8, .75, .06)); b.box(acc, (0, 2.39, cz+.05), (1.2, .05, .8)); b.box(acc, (0, 1.545, -2.4), (.5, .02, .8))
    if us: 
        for k in range(5):      # white star on the bonnet side and door
            a = [2*pi*k/5+q for q in (-.628, 0, .628)]
            for s in (-1, 1): P_ = lambda t, rr: V((s*.975, 1.24+math.cos(t)*rr, cz-math.sin(t)*rr)); q = [V((s*.975, 1.24, cz)), P_(a[0], .09), P_(a[1], .23), P_(a[2], .09)]; b.poly('cream', q if s < 0 else q[::-1])
    else:
        for s in (-1, 1):       # plain cross
            for sz in ((.02, .4, .13), (.02, .13, .4)): b.box('cream', (s*.965, 1.24, cz), sz)
            for sz in ((.03, .34, .07), (.03, .07, .34)): b.box('rubber', (s*.967, 1.24, cz), sz)
    # bed and canvas hood
    bz, bl = 1.45, 3.5; b.box('planks', (0, 1.0, bz), (2.15, .12, bl)); 
    for s in (-1, 1):
        b.box(body, (s*1.05, 1.32, bz), (.07, .55, bl)); [b.box(body, (s*1.1, 1.3, bz-bl/2+.2+i*.78), (.06, .6, .09)) for i in range(5)]
        b.box(dark, (s*.75, .78, bz+bl/2-.1), (.3, .14, .12)); b.box(body, (s*.9, .55, bz+bl/2+.02), (.4, .3, .03))
    b.box(body, (0, 1.32, bz-bl/2), (2.15, .55, .07)); b.box(body, (0, 1.32, bz+bl/2), (2.15, .55, .07)); hoop = [(-1.08, 1.5), (-1.08, 2.25), (-.8, 2.62), (0, 2.78), (.8, 2.62), (1.08, 2.25), (1.08, 1.5)]
    if not wreck:
        n = 5; zs = [bz-bl/2+i*bl/(n-1) for i in range(n)]; zz = []
        for i in range(n-1): zz += [(zs[i], 0), ((zs[i]+zs[i+1])/2, 1)]
        zz += [(zs[-1], 0)]; sec = [[V((x*(1-.03*k), y-(.06*k if y > 2 else 0), z)) for x, y in hoop] for z, k in zz]
        for A, Q in zip(sec, sec[1:]):
            for i in range(6): b.poly(canv, [A[i], Q[i], Q[i+1], A[i+1]])
        b.poly(canv, sec[0]); b.poly('dark', [p-V((0, 0, .25)) for p in sec[-1]][::-1]); [b.poly(canv, q) for q in ([sec[-1][0], sec[-1][1], sec[-1][2], V((-.72, 1.5, zz[-1][0]))][::-1], [sec[-1][6], sec[-1][5], sec[-1][4], V((.72, 1.5, zz[-1][0]))])]
        q = [(x*1.012, y+.02) for x, y in hoop]
        for i in range(6): b.poly(acc, [V((*q[i], bz-.35)), V((*q[i], bz+.35)), V((*q[i+1], bz+.35)), V((*q[i+1], bz-.35))])
    else:
        for k in range(4): z = bz-bl/2+k*bl/3; [b.tube('rust', (*hoop[i], z), (*hoop[i+1], z), .03, seg=5) for i in range(6)]
        for _ in range(12): s = r.uniform(.15, .4); b.box('charred', (0, 0, 0), (s, s*.6, s), mt((r.uniform(-.8, .8), 1.15, bz+r.uniform(-1.4, 1.4)), r.uniform(0, 6), r.uniform(-.3, .3)))
    b.ao(.65, 1.0); W = [(s*.86, .46, z) for z in (fr, .95, 2.05) for s in (-1, 1)] if us else [(s*.86, .46, z) for z in (fr, 1.55) for s in (-1, 1)]
    if wreck:
        o = B(); o.merge(b, mt((0, -.18, 0), 0, 0, .07)); [o.merge(wheel('rust'), mt(p, 0, 0, (0, .15)[i % 2])) for i, p in enumerate(W) if i not in (1, 4)]; o.merge(wheel('rust'), mt((1.9, .14, -1.8), 0, 0, pi/2)); export(name, {name: o, 'c-convcolonly': cbox((0, .9, .2), (2.1, 1.7, 6.2)), 'd-convcolonly': cbox((0, 2.1, -1.0), (1.8, .7, 1.3))}); return
    o = {'Body': b, 'c-convcolonly': cbox((0, 1.45, .55), (2.2, 2.3, 5.2)), 'd-convcolonly': cbox((0, .95, -2.5), (1.9, 1.2, 1.3))}
    for i, p in enumerate(W): o[f'Wheel{i}'] = (wheel(body), p)
    export(name, o)
@prop
def truck_us(): truck('truck_us', 'paint_olive', 'canvas_us', 'paint_blue', True)
@prop
def truck_de(): truck('truck_de', 'paint_grey', 'canvas_de', 'paint_orange', False)
@prop
def truck_wreck(): truck('truck_wreck', 'rust', 'charred', 'rust', True, True)
# --------------------------------------------------------------- foliage, one atlas material
AT = {'broad': (0, .5), 'hedge': (.5, .5), 'light': (0, 0)}
def card(b, kind, p, n, s, r, centre, dark=1., asp=1.):
    n = V(n).normalized(); u = n.orthogonal().normalized(); a = r.uniform(0, 2*pi); w = n.cross(u); u, w = u*math.cos(a)+w*math.sin(a), w*math.cos(a)-u*math.sin(a); U0, V0 = AT[kind]; e = .012
    q = [V(p)-u*s-w*s*asp, V(p)+u*s-w*s*asp, V(p)+u*s+w*s*asp, V(p)-u*s+w*s*asp]; uv = [(U0+e, V0+e), (U0+.5-e, V0+e), (U0+.5-e, V0+.5-e), (U0+e, V0+.5-e)]
    b.poly('foliage', q, uv, [dark]*4, [((x-centre).normalized()+n*.35+V((0, .25, 0))).normalized() for x in q])
def trunk(b, pts):
    for (a, r0), (c, r1) in zip(pts, pts[1:]):
        L = (V(c)-V(a)).length; b.tube('foliage', a, c, r0, r1, 6, caps=False, uvrect=(.51, .02, .48, min(.47, L*.16)))
def tree(name, kind, H, crown, seed, cards, size, r0, conv_h=3.5):
    """crown: list of (x,y,z,radius)"""
    objs = {}
    for lod in (0, 1):
        r = random.Random(seed); b = B(); top = H*.55
        trunk(b, [((0, -.4, 0), r0*1.25), ((0, .5, 0), r0), ((.08, top, .05), r0*.6)])
        if lod == 0:
            for x, y, z, q in crown[1:5]: trunk(b, [((.05, top*.75, .02), r0*.5), ((x*.7, y-.3, z*.7), r0*.16)])
        ys = [y-q for _, y, _, q in crown]; y0, y1 = min(ys), max(y+q for _, y, _, q in crown); C = V((0, (y0+y1)/2-.6, 0))
        for x, y, z, q in crown:
            n = round(cards*q*q/2) if lod == 0 else max(3, round(cards*q*q/2*.42)); s = size if lod == 0 else size*1.35
            for i in range(n):       # fibonacci sphere, denser on top
                t = (i+.5)/n; py = 1-2*t*.86; a = i*2.39996+r.uniform(-.3, .3); h = math.sqrt(max(0, 1-py*py)); d = V((h*math.cos(a), py, h*math.sin(a))); p = V((x, y, z))+d*q*r.uniform(.72, 1.0)
                k = min(1, max(0, (p.y-y0)/(y1-y0))); up = (d.y+1)/2; card(b, kind, p, d+V((r.gauss(0, .3), r.gauss(0, .3)+.25, r.gauss(0, .3))), s*r.uniform(.8, 1.2)*(q/1.6)**.4, r, C*.5+V((x, y, z))*.5-V((0, .4, 0)), (.58+.42*k)*(.76+.24*up)*r.uniform(.9, 1.12))
        objs['LOD%d' % lod] = b
    if conv_h: objs['c-convcolonly'] = ccyl((0, 0, 0), r0*1.05, conv_h)
    export(name, objs)
@prop
def tree_a(): tree('tree_a', 'broad', 9.5, [(0, 7.4, 0, 2.3), (1.9, 5.7, .7, 1.8), (-1.8, 5.9, 1.0, 1.8), (.3, 5.5, -2.0, 1.75), (-.3, 5.3, 2.0, 1.6), (-1.4, 7.0, -1.1, 1.6), (1.2, 7.2, 1.2, 1.5)], 1, 13, .92, .3)
@prop
def tree_b(): tree('tree_b', 'hedge', 11, [(0, 9.4, 0, 1.7), (.7, 7.6, .5, 1.9), (-.8, 7.3, -.5, 1.8), (.2, 5.5, -1.1, 1.8), (-.5, 5.3, 1.1, 1.8), (1.2, 5.0, -.2, 1.4)], 2, 13, .92, .26)
@prop
def tree_c(): tree('tree_c', 'light', 4.6, [(0, 3.7, 0, 1.35), (1.0, 2.9, .4, 1.1), (-.9, 3.0, .5, 1.1), (.1, 2.8, -1.0, 1.1)], 3, 17, .62, .15, 2.2)
def bush(name, kind, blobs, seed, cards, size):
    objs = {}
    for lod in (0, 1):
        r = random.Random(seed); b = B()
        for x, y, z, q in blobs:
            n = round(cards*q*q) if lod == 0 else max(4, round(cards*q*q*.28)); s = size if lod == 0 else size*1.6
            for i in range(n): t = (i+.5)/n; py = 1-t*1.15; a = i*2.4; h = math.sqrt(max(0, 1-py*py)); d = V((h*math.cos(a), py, h*math.sin(a))); p = V((x, y, z))+d*q*r.uniform(.7, 1); card(b, kind, p, d+V((r.gauss(0, .3), .2, r.gauss(0, .3))), s*r.uniform(.8, 1.2), r, V((0, -.3, 0)), (.6+.4*min(1, p.y/1.3))*r.uniform(.88, 1.1))
        objs['LOD%d' % lod] = b
    export(name, objs)
@prop
def bush_a(): bush('bush_a', 'hedge', [(0, .55, 0, .95), (.75, .4, .3, .7), (-.6, .4, -.35, .7)], 4, 17, .52)
@prop
def bush_b(): bush('bush_b', 'light', [(0, .6, 0, .85), (-.5, .35, .4, .65)], 5, 19, .5)
@prop
def hedge_a():
    objs = {}; L, H, T = 2.9, 2.35, .72
    for lod in (0, 1):
        r = random.Random(9); b = B(); u = AT['hedge']; core = [(-T, -.5), (T, -.5), (T*.92, 1.3), (T*.45, 2.0), (-T*.45, 2.0), (-T*.92, 1.3)]; k = [.4, .4, .6, .8, .8, .6]
        for i in range(6):       # opaque dark core so hedges never look see-through
            a, q = core[i], core[(i+1) % 6]
            if i == 0: continue
            nn = [V((0, x[1]-.6, x[0]*1.6)).normalized() for x in (a, a, q, q)]; b.poly('foliage', [(-L/2, a[1], a[0]), (L/2, a[1], a[0]), (L/2, q[1], q[0]), (-L/2, q[1], q[0])], [(u[0]+.17, u[1]+.17), (u[0]+.34, u[1]+.17), (u[0]+.34, u[1]+.34), (u[0]+.17, u[1]+.34)], [k[i], k[i], k[(i+1) % 6], k[(i+1) % 6]], nn)
        for s in (-1, 1):       # closed ends
            q = [(s*L/2, y, z) for z, y in core]; b.poly('foliage', q[::-1] if s > 0 else q, [(u[0]+.25+z*.12, u[1]+.17+(y+.5)*.07) for z, y in core][::-1 if s > 0 else 1], [.6]*6, [(s, .25, 0)]*6)
            for _ in range(9 if lod == 0 else 3): y = r.uniform(.3, 1.8); card(b, 'hedge', (s*(L/2-.02), y, r.uniform(-.4, .4)), (s, r.gauss(.2, .25), r.gauss(0, .3)), .45 if lod == 0 else .7, r, V((0, .7, 0)), .55+.4*y/2)
        n = 58 if lod == 0 else 26
        for i in range(n):
            t = r.uniform(-.25*pi, 1.25*pi) if lod == 0 else r.uniform(-.1*pi, 1.1*pi); x = (i+.5)/n*L*1.04-L*.52; d = V((0, math.sin(t), math.cos(t))); p = V((x+r.uniform(-.1, .1), 1.1+d.y*1.0, d.z*T)); s = r.uniform(.42, .6) if lod == 0 else r.uniform(.6, .8)
            card(b, 'hedge', p, d+V((r.gauss(0, .3), 0, r.gauss(0, .2)+(.5 if d.z > 0 else -.5)*max(0, d.y))), s, r, V((x, .7, 0)), (.58+.44*min(1, max(0, p.y)/2.1))*r.uniform(.88, 1.12))
        objs['LOD%d' % lod] = b
    objs['c-convcolonly'] = cbox((0, .85, 0), (2.75, 2.1, 1.05)); export('hedge_a', objs)
def tube5(b, mat, a, c, r): b.part(); b.tube(mat, a, c, r, None, 6)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import buildings; buildings.register(globals()); import foliage; foliage.register(globals())
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in (sys.argv[1:] or P): P[n]()
