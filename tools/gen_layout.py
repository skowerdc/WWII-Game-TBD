"""Map layout generator. Reads lanes, cross paths, points and bases from core/defs.gd, writes:
  /tmp/bnb/heights.f32, /tmp/bnb/layout.json  (packed into world/map_data.res by tools/bake_map.gd)
  assets/textures/splat0.png splat1.png       (road distance, mud, plough | cobble, wheat, grass density)
Run: python3 tools/gen_layout.py"""
import re, json, math, os
import numpy as np, cv2
from scipy.spatial import cKDTree, Voronoi
from scipy.ndimage import gaussian_filter, map_coordinates
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = '/tmp/bnb'; os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1944)
src = open(ROOT + '/core/defs.gd').read()
v3 = lambda s: [(float(a), float(b)) for a, b in re.findall(r'Vector3\(([-\d.]+),\s*[-\d.]+,\s*([-\d.]+)\)', s)]
block = lambda n: src.split('const ' + n + ' :=')[1].split('\nconst ')[0].split('\n## ')[0]
LANES = [v3(l) for l in block('LANES').splitlines() if 'Vector3' in l]
CROSS = [v3(l) for l in block('CROSS').splitlines() if 'Vector3' in l]
POINTS = v3(block('POINTS')); BASES = v3(block('BASE_POS'))
assert len(LANES) == 3 and len(CROSS) == 4 and len(POINTS) == 5 and len(BASES) == 2
VILLAGE, BRIDGE, MILL, FUEL, FARM = POINTS[2], POINTS[4], POINTS[3], POINTS[1], POINTS[0]
N = 501; HALF = 250.0
ROADS = LANES + CROSS
STREAM = [(-30,-260), (-24,-215), (-26,-172), (-8,-128), (26,-88), (58,-54), (88,-8), (112,42), BRIDGE, (186,122), (222,140), (262,150)]

def chaikin(p, it=3):
    p = np.array(p, float)
    for _ in range(it):
        a, b = p[:-1], p[1:]
        p = np.vstack([p[:1], np.stack([a*.75+b*.25, a*.25+b*.75], 1).reshape(-1, 2), p[-1:]])
    return p
def seg_dist(X, Y, pl):
    D = np.full(X.shape, 1e9)
    for (a, b), (c, d) in zip(pl[:-1], pl[1:]):
        t = np.clip(((X-a)*(c-a)+(Y-b)*(d-b))/((c-a)**2+(d-b)**2+1e-9), 0, 1)
        D = np.minimum(D, np.hypot(X-a-t*(c-a), Y-b-t*(d-b)))
    return D
SP = [tuple(p) for p in chaikin(STREAM, 2)]
def road_dist(x, z): return np.min([seg_dist(np.asarray(x, float), np.asarray(z, float), r) for r in ROADS], axis=0)
def stream_dist(x, z): return seg_dist(np.asarray(x, float), np.asarray(z, float), SP)
def noise(n, sigma, seed):
    r = np.random.default_rng(seed).standard_normal((n, n))
    r = gaussian_filter(r, sigma, mode='reflect'); return r/r.std()
ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
def yaw_front(dx, dz): return math.atan2(-dx, -dz)       # local -Z points along (dx,dz)
def yaw_x(dx, dz): return math.atan2(-dz, dx)            # local +X points along (dx,dz)

# ---- props. name: (length x, depth z)
SIZE = {'house_a':(10,7.6),'house_b':(8.6,7),'house_c':(13,7),'ruin_a':(9.4,7.4),'ruin_b':(8.2,6.6),'church':(26,9.4),'barn':(14,8.6),'mill':(8.4,8.4),'farmhouse':(14,8)}
props = {}; pads = []; taken = []; BL = []   # taken: x,z,r
def put(name, x, z, yaw=0., s=1., dy=0.):
    props.setdefault(name, []).append([float(x), float(z), float(yaw), float(s), float(dy)])
def building(name, x, z, yaw):
    w, d = SIZE[name]; put(name, x, z, yaw); BL.append((name, x, z, yaw, w, d)); pads.append((x, z, yaw, w/2+.8, d/2+.8)); 
    n = max(1, round(w/d*1.4)); 
    for i in range(n):
        o = (i-(n-1)/2)*w/n; taken.append((x+math.cos(yaw)*o, z-math.sin(yaw)*o, d/2+1))
    rd = float(road_dist(x, z)); 
    if rd < d/2+2.2: print('WARN building on road', name, x, z, round(rd, 1))
U = np.array([.70711, -.70711]); V = np.array([.70711, .70711]); C = np.array(VILLAGE)
def uv(u, v): return C+U*u+V*v
def vb(name, u, v, face, j=None):
    p = uv(u, v); f = V*face if face else U
    building(name, *p, yaw_front(*f)+math.radians(rng.uniform(-4, 4) if j is None else j))
building('church', *uv(15, -21), yaw_front(*V))
for n, u, v, f in [('house_a',-23,-10.5,1),('house_b',-36.5,-10,1),('ruin_b',-50,-10,1),('house_c',40,-10,1),('ruin_a',55,-10.5,1),
                   ('house_b',-33,-27,1),('house_a',44,-27,1),('house_c',-25,12.5,-1),('house_b',-41,13.5,-1),('house_a',22,11.5,-1),
                   ('house_b',36,13,-1),('ruin_b',50,14.5,-1),('house_a',-17,29,-1),('ruin_a',-34,30,-1),('house_c',24,29,-1),('house_b',41,30,-1)]:
    vb(n, u, v, f)
# farm, mill, fuel dump, bridge and lone farmsteads
D45 = math.radians(45)
F = np.array(FARM); building('barn', *(F+(-25,-14)), D45+math.pi/2+.2); building('house_a', *(F+(-20,14)), yaw_front(.96,.28)); building('house_b', *(F+(24,-14)), yaw_front(-.7,.7))
M_ = np.array(MILL); building('mill', *(M_+(4,21)), yaw_front(0,-1)+.6); building('house_c', *(M_+(-28,17)), yaw_front(.2,-1)); building('barn', *(M_+(33,14)), yaw_front(-.4,-1)-.2)
G = np.array(FUEL); building('barn', *(G+(-8,-23)), yaw_front(.15,1)); building('ruin_b', *(G+(26,-17)), yaw_front(-.5,1))
B = np.array(BRIDGE); building('house_b', *(B+(30,-14)), yaw_front(-.8,-.4)); building('ruin_a', *(B+(-32,9)), yaw_front(.6,.8)); 
for n, x, z, y in [('house_a',-22,112,D45+math.pi),('barn',-44,122,-D45),('house_b',-118,-6,yaw_front(.7,.7)),('ruin_a',-128,22,yaw_front(.7,-.7)),
                   ('house_a',118,-28,yaw_front(-.7,-.7)),('barn',136,-10,D45),('ruin_b',-8,-88,D45),('house_b',30,-128,yaw_front(.7,.7)),('house_c',96,120,yaw_front(.75,.66)),
                   ('ruin_b',-150,130,D45),('ruin_a',162,-124,-D45)]:
    building(n, x, z, y)
# bridge aligned with the bisector of the road
for r in LANES:
    if BRIDGE in r:
        i = r.index(BRIDGE); a = np.array(r[i])-r[i-1]; b = np.array(r[i+1])-r[i]
        bd = a/np.hypot(*a)+b/np.hypot(*b); bd /= np.hypot(*bd)
put('bridge', *BRIDGE, yaw_front(*bd)); bridge = dict(x=BRIDGE[0], z=BRIDGE[1], dx=bd[0], dz=bd[1], half_len=8.0, half_w=3.1)
taken.append((*BRIDGE, 9))
def free(x, z, r, road=2.7):
    if max(abs(x), abs(z)) > 232 or road_dist(x, z) < road+r: return False
    if stream_dist(x, z) < 5.8+r: return False
    return all(math.hypot(x-a, z-b) > r+c for a, b, c in taken)
def add(name, x, z, yaw, r, s=1., road=2.7, dy=0.):
    if not free(x, z, r, road): return False
    put(name, x, z, yaw, s, dy); taken.append((x, z, r)); return True
base_d = lambda x, z: np.min([np.hypot(x-a, z-b) for a, b in BASES], axis=0)
pt_d = lambda x, z: np.min([np.hypot(x-a, z-b) for a, b in POINTS], axis=0)

# ---- point dressing
def wall_run(a, b, gates=(), mat='wall_seg', yaw_by=0.):
    """walls end to end from a to b, open only at the gates (metres along the run)"""
    a, b = np.array(a, float), np.array(b, float); L = np.hypot(*(b-a)); d = (b-a)/L; k = int(L/3+.15); o = (L-k*3)/2
    for i in range(k):
        t = o+i*3+1.5
        if any(abs(t-g) < 2.4 for g in gates): continue
        p = a+d*t
        if road_dist(*p) < 3.1 or stream_dist(*p) < 6 or max(abs(p)) > 230 or any(math.hypot(p[0]-x, p[1]-z) < c+.2 for x, z, c in taken if c != 1.31): continue
        put(mat if mat == 'fence' or (i*7+int(abs(a[0]))) % 11 else 'wall_broken', *p, yaw_x(*d)); taken.append((*p, 1.31))
def lean(i, side, t, prop, r=.8, yaw=0.):
    """prop standing against a wall of building i. side: l r b f, t: metres along that wall from its middle"""
    n, x, z, y, w, d = BL[i]; lx, lz = {'l': (-w/2-r, t), 'r': (w/2+r, t), 'b': (t, d/2+r), 'f': (t, -d/2-r)}[side]; q = (x+math.cos(y)*lx+math.sin(y)*lz, z-math.sin(y)*lx+math.cos(y)*lz)
    if road_dist(*q) < 2.9+r or stream_dist(*q) < 6 or any(math.hypot(q[0]-a, q[1]-b) < r+c-.1 for a, b, c in taken if c in (1.31, .61)): return
    put(prop, *q, y+yaw+(math.pi/2 if side in 'lr' else 0)); taken.append((*q, .61))
for i, (n, *_) in enumerate(BL):      # stores against the walls, never out in the open
    if n in ('ruin_a', 'ruin_b', 'church', 'mill'): continue
    k = i % 4; w, d = SIZE[n]; far = d/2-1.3; side = 'lr'[i % 2]
    if n == 'barn': lean(i, side, far-.3, 'hay_bale', .75); lean(i, 'b', w/2-1.6, 'crates', 1.1); lean(i, 'f', -w/2+1.2, 'barrel', .45); continue
    lean(i, side, far, ['crates', 'barrel', 'crates', 'fuel_drum'][k], [1.15, .42, 1.15, .42][k])
    if k in (1, 3): lean(i, side, far-.75, 'barrel', .42); lean(i, side, far-.4, 'crate', 1.2)
    if k in (0, 2): lean(i, 'lr'[1-i % 2], -far, 'barrel', .42)
    lean(i, 'b', w/2-1.4, ['barrel', 'crate', 'hay_bale', 'crates'][k], [.42, .6, .75, 1.1][k])
for i in range(4): add('fuel_stack', G[0]-13+i*4.2, G[1]-11.5, .05*i, 1.3); add('fuel_stack', G[0]-11+i*4.2, G[1]-14.6, 0, 1.2) if i < 3 else None
for i in range(3): add('crates', G[0]+7+i*3.2, G[1]+12+i*.3, .1, 1.3)
add('sandbag_arc', G[0]-17, G[1]+4.5, yaw_front(-1, .3), 1.6); add('sandbag_arc', G[0]+17, G[1]+6.5, yaw_front(1, -.1), 1.6)
# village square: sandbag posts look down the street, a burnt out truck and the well give cover in the middle
for u, v, f in [(-13.5, -4.7, -U), (13.5, 5.2, U)]: p = uv(u, v); add('sandbag_arc', *p, yaw_front(*f), 1.6, road=1.5); q = uv(u*.80, v*1.45); add('crates', *q, .3, 1.1, road=1.5)
add('truck_wreck', *uv(9.5, -7.6), yaw_front(*U)+.35, 2.4, road=1.2); add('well', *uv(-8.5, 9), .4, 1.2, road=1.4); add('sandbag_wall', *uv(2.5, 9.6), yaw_x(*U), 1.3, road=1.2)
for s_ in (-1, 1): add('hedgehog', *uv(s_*59, 1.4-3.9), .5, .9, road=.7); add('hedgehog', *uv(s_*59, 1.4+5.6), 1.5, .9, road=.7); add('sandbag_wall', *uv(s_*56, -3.4+1.5), yaw_x(*V), 1.3, road=1.3)
# yards: fences, fruit trees, bushes and stores behind the houses
GARDENS = [(-30,-18.5,5,2.2),(40,-18,6,2.2),(-36,21,5,2.5),(24,20.5,5,2.6),(38,22,4,2.5),(-18,38,5,3),(42,38,5,3),(-33,-35,5,3)]
for u, v, n in [(-44,-16,'bush_b'),(-20,-17,'tree_c'),(-26,-22,'bush_a'),(33,-23,'tree_c'),(52,-23,'tree_c'),(12,16,'bush_a'),(28.5,18,'bush_b'),(-30,24,'tree_c'),(-12,16,'tree_c'),(31,37,'tree_c'),(17,37,'tree_c'),(-26,36,'tree_c'),(47,24,'bush_b'),(-44,-26,'tree_c'),(-22,-32,'tree_a'),(35,-33,'tree_a'),(4,-28,'tree_b'),(28,-17,'tree_b'),(4,-16,'bush_a')]:
    add(n, *uv(u, v), u*.7, 1.0, road=1.5)
# plot walls: churchyard, street front between the houses, gardens behind
W_ = lambda u0, v0, u1, v1, *g: wall_run(uv(u0, v0), uv(u1, v1), g)
W_(3, -12.5, 30, -12.5, 12.3); W_(1.2, -14, -1.5, -31, 8); W_(30.6, -13.5, 30.6, -31); W_(0, -32, 30, -32, 19)
W_(-45.6, -7, -41.2, -7); W_(-54, -18.6, -17.5, -18.6, 5, 21); W_(-28.5, -20, -28.5, -34); W_(-46, -20, -46, -34, 9); W_(33.5, -18.4, 60, -18.4, 10.5); W_(52, -20, 52, -34)
W_(-36.4, 8, -31.8, 8); W_(40.6, 9, 45.6, 9); W_(-17.6, 9.2, -8, 9.2); W_(-6.2, 10.5, -2.6, 40, 13); W_(8.2, 10.5, 11.6, 40, 16); W_(9, 9.4, 16.4, 9.4)
W_(-47, 21.2, -9, 21.2, 13, 30); W_(12, 20.6, 55, 20.6, 12, 29); W_(-26.5, 23, -26.5, 38); W_(32.5, 23, 32.5, 38); W_(-47.5, 23, -47.5, 40, 8)
# orchard east of the farm
orch = F+(47,-20); rows = []
for i in range(-4, 5):
    for j in range(-4, 5):
        p = orch+U*i*8+V*j*8+rng.uniform(-.7, .7, 2)
        if math.hypot(i, j) < 4.4 and add('tree_c', *p, rng.uniform(0, 6), 1.6, rng.uniform(.8, 1.05), road=3.5): rows.append(p)

# ---- fields: voronoi patchwork, sites mirrored over the roads
sites = []
for r in ROADS:
    for (a, b), (c, d) in zip(r[:-1], r[1:]):
        L = math.hypot(c-a, d-b); k = max(1, int(L/58)); nx, nz = -(d-b)/L, (c-a)/L
        for i in range(k):
            t = (i+.5)/k
            for s in (-1, 1): sites.append((a+(c-a)*t+nx*s*27, b+(d-b)*t+nz*s*27))
for _ in range(4000):
    p = rng.uniform(-250, 250, 2)
    if min(math.hypot(p[0]-a, p[1]-b) for a, b in sites) > 50: sites.append(tuple(p))
keep = []
for p in sites:
    if all(math.hypot(p[0]-a, p[1]-b) > 33 for a, b in keep): keep.append(p)
sites = np.array(keep); kind = rng.choice([0,0,0,1,1,2,2], len(sites))   # 0 meadow 1 plough 2 wheat
kind[np.hypot(*(sites-orch).T) < 30] = 0
hedges = []       # x,z,yaw,scale
def hedge_run(pts, off_ok=5.0):
    for x, z, y in pts:
        if max(abs(x), abs(z)) > 231 or road_dist(x, z) < off_ok or stream_dist(x, z) < 7.5 or base_d(x, z) < 38 or pt_d(x, z) < 19: continue
        if any(math.hypot(x-a, z-b) < 2.0+c for a, b, c in taken): continue
        hedges.append((x, z, y))
STEP = 2.6
def walk(a, b, gap_every=26., gap=4.2, phase=None):
    a, b = np.array(a, float), np.array(b, float); L = np.hypot(*(b-a)); 
    if L < 6: return []
    d = (b-a)/L; out = []; s = STEP/2; nxt = rng.uniform(10, gap_every) if phase is None else phase
    while s < L-STEP/2:
        if s > nxt: s += gap; nxt = s+rng.uniform(.7, 1.3)*gap_every; continue
        out.append((*(a+d*s), yaw_x(*d))); s += STEP
    return out
vor = Voronoi(sites)
for (i, j), rv in zip(vor.ridge_points, vor.ridge_vertices):
    if -1 in rv or rng.random() < .22: continue
    a, b = np.clip(vor.vertices[rv], -300, 300); mid = (a+b)/2
    if np.hypot(*(mid-C)) < 60: continue
    hedge_run(walk(a, b), 9)
for r in ROADS:
    for a, b in zip(r[:-1], r[1:]):
        a, b = np.array(a, float), np.array(b, float); L = np.hypot(*(b-a)); d = (b-a)/L; n = np.array([-d[1], d[0]])
        for s in (-1, 1):
            t = rng.uniform(4, 15)
            while t < L-8:
                run = rng.uniform(14, 30); off = rng.uniform(7.2, 9.5)*s
                if np.hypot(*(a+d*t-C)) > 62: hedge_run(walk(a+d*t+n*off, a+d*min(t+run, L-4)+n*off, 99), 6.4)
                t += run+rng.uniform(5, 16)
for b in BASES:    # hedge ring round the base, roads cut the openings
    k = int(2*math.pi*41/STEP)
    hedge_run([(b[0]+math.cos(2*math.pi*i/k)*41, b[1]+math.sin(2*math.pi*i/k)*41, yaw_x(-math.sin(2*math.pi*i/k), math.cos(2*math.pi*i/k))) for i in range(k)], 6.5)
# thin overlaps
hh = []; 
for h in hedges:
    if all(math.hypot(h[0]-q[0], h[1]-q[1]) > 1.9 for q in hh[-400:]): hh.append(h)
hedges = hh; HT = cKDTree(np.array(hedges)[:, :2])
hd = lambda x, z: HT.query((x, z))[0]

# ---- cover along the lanes, every ~12 m, alternating sides, road kept open for trucks
craters = []; k = 0
def crater(x, z, R):
    if free(x, z, R*.7, .6) and hd(x, z) > 3.6: craters.append((x, z, R)); taken.append((x, z, R*.8)); return 1
    return 0
def scene(kind, o, d, n, s, t):
    """one group of cover beside the road at distance t; returns how many metres it uses, 0 if it did not fit"""
    c = len(taken); at = lambda a, b: o+d*(t+a)+n*s*b; ok = lambda p, m=2.3: base_d(*p) > 34 and abs(p[0]) < 229 and hd(*p) > m and pt_d(*p) > 8.5
    if kind == 'walls':           # plot corner: a run along the road and a return into the field
        m = int(rng.integers(3, 6)); ret = at(-.05, 6.55)
        if ok(ret) and free(*ret, 1.3): put('wall_seg', *ret, yaw_x(*n)); taken.append((*ret, 1.31))
        for i in range(m):
            p = at(1.6+i*3, 4.95)
            if ok(p) and free(*p, .5): put('wall_broken' if i == m-1 else 'wall_seg', *p, yaw_x(*d)+(0 if i < m-1 else 0)); taken.append((*p, 1.31))
        return m*3+2 if len(taken) > c+1 else 0
    if kind == 'post':            # sandbag post with its stores behind
        f = d*(1 if rng.random() < .5 else -1); p = at(2, 5.1)
        if not (ok(p) and add('sandbag_arc', *p, yaw_front(*f), 1.6)): return 0
        q = p-f*2.6+n*s*.5; (ok(q) and add(str(rng.choice(['crates', 'crates', 'fuel_stack'])), *q, yaw_x(*d)+rng.uniform(-.2, .2), 1.1)); return 6
    if kind == 'fence':
        m = int(rng.integers(5, 9))
        for i in range(m):
            p = at(i*3, 4.7)
            if ok(p, 1.6) and free(*p, .4): put('fence', *p, yaw_x(*d)); taken.append((*p, 1.31))
        return m*3 if len(taken) > c+2 else 0
    if kind == 'shells':
        got = sum(crater(*at(rng.uniform(-3, 7), rng.uniform(3.8, 9)), rng.uniform(1.5, 2.9)) for _ in range(5)); return 9 if got else 0
    if kind == 'block':           # road block: hedgehogs on both verges, sandbags across one side
        a, b = at(0, 3.7), at(0, -3.7); g = [add('hedgehog', *q, rng.uniform(0, 3), .9, road=2.1) for q in (a, b) if ok(q, 1.6)]; q = at(-3.2, 4.5); (ok(q) and add('sandbag_wall', *q, yaw_x(*n), 1.4, road=2.5)); return 5 if g else 0
    q = at(0, 4.35); return 4 if hd(*q) > 1.7 and base_d(*q) > 34 and pt_d(*q) > 8.5 and add('sandbag_wall', *q, yaw_x(*n), 1.3, road=2.45) else 0
ORDER = ['walls', 'post', 'fence', 'shells', 'walls', 'block', 'post', 'shells', 'walls', 'fence', 'post']
for li, r in enumerate(ROADS):
    for a, b in zip(r[:-1], r[1:]):
        a, b = np.array(a, float), np.array(b, float); L = np.hypot(*(b-a)); d = (b-a)/L; n = np.array([-d[1], d[0]]); t = 6.
        while t < L-6:
            if np.hypot(*(a+d*t-C)) < 58: t += 4; continue
            s_ = 1 if k % 2 else -1; used = scene(ORDER[k % len(ORDER)], a+0, d, n, s_, t) or scene('post', a+0, d, n, -s_, t) or scene('bags', a+0, d, n, s_, t); k += 1; t += max(used*.55, 4)+rng.uniform(4, 8)
for x, z, y in [(-196,20,.4),(88,-88,2.2),(20,176,1.2),(196,-20,.2)]:   # wrecks beside the lanes
    q = np.array((x, z), float)
    for t in range(40):
        p = q+rng.uniform(-7, 7, 2)
        if hd(*p) > 4 and add('truck_wreck', *p, y+rng.uniform(-.4, .4), 3.0, road=1.6): break
for _ in range(26):        # shelling comes in groups, never one lonely hole
    p = rng.uniform(-215, 215, 2)
    if base_d(*p) > 60 and np.hypot(*p) > 62:
        for _ in range(int(rng.integers(3, 6))): crater(*(p+rng.normal(0, 5.5, 2)), rng.uniform(1.4, 3.1))
done = 0
for c_, kd in zip(sites, kind):     # hay set out in rows on mown meadows
    if kd == 0 and done < 9 and base_d(*c_) > 60 and np.hypot(*c_) > 75 and np.hypot(*(c_-orch)) > 45 and road_dist(*c_) > 14:
        done += 1; a_ = rng.uniform(0, 3); e1 = np.array([math.cos(a_), math.sin(a_)]); e2 = np.array([-e1[1], e1[0]])
        for i in range(4):
            for j in range(2): q = c_+e1*(i-1.5)*7+e2*(j-.5)*9; (hd(*q) > 3.5 and add('hay_bale', *q, yaw_x(*e1), 1.5, road=6))
for _ in range(1500):      # bushes hug hedges, the stream and the wood edge
    p = rng.uniform(-229, 229, 2); h_ = hd(*p); sdd = stream_dist(*p)
    if base_d(*p) > 46 and pt_d(*p) > 13 and np.hypot(*p) > 60 and (2.6 < h_ < 4.6 or 6.5 < sdd < 9 or max(abs(p)) > 224) and rng.random() < .7: add('bush_a' if rng.random() < .5 else 'bush_b', *p, rng.uniform(0, 6), 1.0, rng.uniform(.7, 1.25), road=4.5)
# telephone poles on the centre and north lane
for r in LANES[:2]:
    for a, b in zip(r[:-1], r[1:]):
        a, b = np.array(a, float), np.array(b, float); L = np.hypot(*(b-a)); d = (b-a)/L; n = np.array([-d[1], d[0]])
        for t in np.arange(14, L-6, 32):
            p = a+d*t+n*-3.9
            if base_d(*p) > 40 and math.hypot(*p) > 14: add('pole', *p, yaw_x(*n), .35, road=3.0)
# trees: on hedge banks, in clumps, and a thick belt round the map
hedge_trees = 0
for i, (x, z, y) in enumerate(hedges):
    if rng.random() < .10 and base_d(x, z) > 46: put(str(rng.choice(['tree_a','tree_b'])), x, z, rng.uniform(0, 6), rng.uniform(.75, 1.05)); hedge_trees += 1
for _ in range(500):
    p = rng.uniform(-228, 228, 2)
    if base_d(*p) > 48 and hd(*p) > 3 and pt_d(*p) > 24 and np.hypot(*p) > 52 and rng.random() < .28: add(str(rng.choice(['tree_a','tree_b','tree_c'])), *p, rng.uniform(0, 6), 1.8, rng.uniform(.8, 1.15), road=6)
for p in [(8,-40),(20,-41),(32,-38),(-2,-37),(-48,36),(-55,-22),(62,24),(-24,41),(12,38)]: q = uv(*p); add('tree_b', *q, 1., 1.5, .9)
belt = []
for ring, (off, st, sc) in enumerate([(236, 5.2, 1.0), (241.5, 5.6, 1.15), (248, 6.5, 1.25), (257, 8, 1.35), (270, 11, 1.5)]):
    for side in range(4):
        for t in np.arange(-off, off, st):
            j = rng.uniform(-1.6, 1.6, 2); p = [(t, -off), (off, t), (-t, off), (-off, -t)][side]; p = (p[0]+j[0], p[1]+j[1])
            if stream_dist(*p) < 4 and ring < 3: continue
            belt.append((p[0], p[1], ring)); put(str(rng.choice(['tree_a','tree_b'])), *p, rng.uniform(0, 6), sc*rng.uniform(.85, 1.15))
            if ring == 0: put('bush_a' if rng.random() < .5 else 'bush_b', p[0]+rng.uniform(-3, 3), p[1]+rng.uniform(-3, 3), rng.uniform(0, 6), rng.uniform(1.2, 1.7))

# nothing that needs a neighbour may stand alone
B_P = np.array([(x, z) for _, x, z, *_ in BL])
for n, near in (('wall_seg', 3.6), ('wall_broken', 3.6), ('fence', 3.6)):
    for turn in range(2):
        allp = np.array([q[:2] for m in ('wall_seg', 'wall_broken', 'fence') for q in props.get(m, [])]); T_ = cKDTree(allp); props[n] = [q for q in props.get(n, []) if T_.query(q[:2], k=2)[0][1] < near or min(np.hypot(*(B_P-q[:2]).T)) < 7]
# ---- heights
g = np.arange(N)-HALF; X, Z = np.meshgrid(g, g)
RD = road_dist(X, Z); SD = stream_dist(X, Z)
h = noise(N, 42, 3)*2.6+noise(N, 17, 5)*.75
flat = lambda h, w, val: h*(1-w)+val*w
h = flat(h, ss(45, 12, SD), 0.0)
def disc(h, x, z, r0, r1, val=None):
    d = np.hypot(X-x, Z-z); val = float(h[d < r0].mean()) if val is None else val
    return flat(h, ss(r1, r0, d), val)
h = disc(h, *VILLAGE, 48, 75, .6)
for b in BASES: h = disc(h, *b, 42, 66)
for p in (FARM, MILL, FUEL): h = disc(h, *p, 17, 34)
hs = gaussian_filter(h, 9, mode='nearest'); h = flat(h, ss(13, 3.5, RD), hs)
h = flat(h, ss(16, 7, SD), 0.0)
for x, z, yaw, a, b in pads:
    lx = (X-x)*math.cos(yaw)-(Z-z)*math.sin(yaw); lz = (X-x)*math.sin(yaw)+(Z-z)*math.cos(yaw)
    d = np.hypot(np.maximum(abs(lx)-a, 0), np.maximum(abs(lz)-b, 0)); h = flat(h, ss(4.5, .8, d), float(map_coordinates(hs, [[z+HALF], [x+HALF]], order=1)[0]))
h += noise(N, 3.2, 8)*.05*ss(2.5, 7, RD)
# stream bed, fords where roads cross away from the bridge
bridge_d = np.hypot(X-BRIDGE[0], Z-BRIDGE[1]); ford = ss(9, 3, RD)*ss(16, 22, bridge_d)
bed = -1.35*(1-ford)+-1.02*ford; w1 = 6.2+ford*3.5
h = np.where(SD < w1, bed+(h-bed)*ss(1.6+ford*.5, 1.0*w1, SD), h)
# bridge ramps: road rises to the deck
lx = (X-BRIDGE[0])*bd[0]+(Z-BRIDGE[1])*bd[1]; lz = abs(-(X-BRIDGE[0])*bd[1]+(Z-BRIDGE[1])*bd[0])
DECK = .55
ramp = ss(20, 8.2, abs(lx))*ss(6.5, 3.6, lz)*(abs(lx) > 6.6); h = flat(h, ramp, DECK-.02)
bridge['deck'] = DECK
# banks under the hedges
xs = np.array(hedges); bank = np.zeros_like(h); q = np.stack([X.ravel(), Z.ravel()], 1)
dist = HT.query(q)[0].reshape(X.shape); bank = ss(2.3, .7, dist)*.75; h += bank
for x, z, r in craters:
    d = np.hypot(X-x, Z-z)/r; h += np.where(d < 1.6, -.75*np.clip(1-d*d, 0, 1)*r/2.6+.22*np.exp(-((d-1.12)/.22)**2), 0)
h = h.astype(np.float32); h.tofile(OUT+'/heights.f32')
hat = lambda x, z: float(map_coordinates(h, [[z+HALF], [x+HALF]], order=1, mode='nearest')[0])

# ---- splat maps
S = 1024; gs = (np.arange(S)+.5)/S*500-250; X, Z = np.meshgrid(gs, gs); RD = road_dist(X, Z); SD = stream_dist(X, Z)
q = np.stack([X.ravel(), Z.ravel()], 1); (dd, ii) = cKDTree(sites).query(q, k=2); ID = ii[:, 0].reshape(X.shape)
edge = ((dd[:, 1]**2-dd[:, 0]**2)/(2*np.hypot(*(sites[ii[:, 0]]-sites[ii[:, 1]]).T))).reshape(X.shape)
K = kind[ID]; n1 = noise(S, 3, 11); n2 = noise(S, 12, 12)
BD = base_d(X, Z)[()] if False else np.min([np.hypot(X-a, Z-b) for a, b in BASES], axis=0); PD = np.min([np.hypot(X-a, Z-b) for a, b in POINTS], axis=0); VD = np.hypot(X-C[0], Z-C[1])
fm = ss(3.0, 4.2, edge)*ss(9, 10.5, RD)*ss(10, 12, SD)*ss(44, 47, BD)*ss(18, 21, PD)*ss(58, 62, VD)
UU = (X-C[0])*U[0]+(Z-C[1])*U[1]; VV = (X-C[0])*V[0]+(Z-C[1])*V[1]; garden = np.zeros_like(X)
for u, v, a, b in GARDENS: garden = np.maximum(garden, ss(.6, 0, np.maximum(abs(UU-u)-a, abs(VV-v)-b)+n1*.12))
paths = np.full(X.shape, 9.)          # trodden path from each front door toward the road
for x, z, yaw, a, b in pads:
    f = (-math.sin(yaw), -math.cos(yaw)); L = min(max(float(road_dist(x, z)), b+2), 26); paths = np.minimum(paths, seg_dist(X, Z, [(x, z), (x+f[0]*L, z+f[1]*L)]))
plough = np.maximum(fm*(K == 1), garden); wheat = fm*(K == 2)
clear = np.ones_like(X)
for x, z, yaw, a, b in pads:
    lx = (X-x)*math.cos(yaw)-(Z-z)*math.sin(yaw); lz = (X-x)*math.sin(yaw)+(Z-z)*math.cos(yaw)
    q_ = np.hypot(np.maximum(abs(lx)-a, 0), np.maximum(abs(lz)-b, 0)); clear *= ss(.0, 1.2, q_+n1*.15)*(q_ > .35)
scorch = np.full(X.shape, 9.); clear2 = np.ones_like(X); mud = ss(5.5, 2.5, SD+n1*.4)
for x, z, r in craters:
    d = np.hypot(X-x, Z-z)/r+n1*.06; mud = np.maximum(mud, .95*ss(1.30, .75, d+n1*.05)); scorch = np.minimum(scorch, 2.0+np.maximum(d-1.2, 0)*r*1.5+n1*.12); clear2 *= ss(1.0, 1.8, d)
mud = np.maximum(mud, .5*ss(1.1, 2.0, n2)*ss(3.4, 1.6, RD))      # wet stretches in the wheel tracks only
for n in ('ruin_a', 'ruin_b'):
    for x, z, *_ in props[n]: mud = np.maximum(mud, .85*ss(8.5, 5, np.hypot(X-x, Z-z)+n1*.8+n2*1.2))
yard = np.maximum(ss(30, 22, BD+n2*2.5), ss(15, 10, np.hypot(X-FUEL[0], Z-FUEL[1])+n2*1.5))
yard = np.maximum(yard, .9*ss(16, 9, np.minimum(np.hypot(X-FARM[0], Z-FARM[1]), np.hypot(X-MILL[0], Z-MILL[1]))+n2*1.5))
VL = np.min([seg_dist(X, Z, r) for r in ROADS[1:2]], axis=0); cob = np.maximum(ss(17, 14.5, VD+n1*.5), np.maximum(ss(6.4, 5.8, VL+n1*.2), ss(3.9, 3.3, RD+n1*.2))*ss(64, 50, VD+n1*2.5)); verge = gaussian_filter(cob, 2.2)
cob *= 1-.8*ss(.4, .8, mud)
RDs = np.minimum(RD, 8-6.6*yard)        # yards look like trodden road dirt
hdist = HT.query(q)[0].reshape(X.shape)
grass = (.45*ss(2.6, 3.6, RDs+n1*.25)+.55*ss(3.4, 8.0, RDs+n1*.4))*ss(1.9, 3.2, scorch)*clear*clear2*ss(4.0, 5.5, SD)*(1-plough)*(1-wheat)*(1-cob)*(1-.8*mud)
grass *= .75+.25*ss(-1, 1, n2)
grass *= ss(.7, 1.3, paths); under = ss(2.2, .8, hdist)               # leaf litter below hedges
dirtpad = 1-clear
R0 = np.minimum(np.minimum(RDs, 8-6.2*dirtpad*.8), 1.75+np.maximum(paths-.35, 0)*1.6)/8
R0 = np.minimum(R0, np.minimum(scorch, 4.4-3.2*np.clip(verge*2.2, 0, 1))/8)
R0 = np.maximum(R0, ss(27, 20, BD)*1.6/8)      # no ruts across the base yard
to8 = lambda a: np.clip(a*255+.5, 0, 255).astype(np.uint8)
wheat *= clear*clear2; plough *= clear
cv2.imwrite(ROOT+'/assets/textures/splat0.png', cv2.merge([to8(plough), to8(np.maximum(mud, .55*ss(1.7, .9, hdist+n1*.12))), to8(R0)]))   # BGR
cv2.imwrite(ROOT+'/assets/textures/splat1.png', cv2.merge([to8(grass), to8(wheat), to8(cob)]))
# ---- output
inst = {}
for n, l in props.items():
    a = []
    for x, z, y, s, dy in l:
        a += [x, (DECK if n == 'bridge' else hat(x, z))+dy, z, y, s]
    inst[n] = [round(v, 4) for v in a]
hx = []
for i, (x, z, y) in enumerate(hedges): hx += [x, hat(x, z)-.12, z, y+(math.pi if rng.random() < .5 else 0), rng.uniform(.9, 1.15)]
inst['hedge_a'] = [round(v, 4) for v in hx]
json.dump(dict(inst=inst, bridge=bridge, stream=[list(map(float, p)) for p in SP], water=-.88, craters=len(craters)), open(OUT+'/layout.json', 'w'))
print({k: len(v)//5 for k, v in inst.items()}, 'craters', len(craters), 'h', h.min(), h.max())
# debug overview
im = np.zeros((S, S, 3), np.float32)+(60, 95, 80); 
for m, c in ((plough, (70, 100, 130)), (wheat, (90, 180, 200)), (cob, (150, 150, 150)), (mud, (40, 60, 80)), (ss(3, 2.4, RDs), (120, 160, 190)), (ss(3, 2.5, SD), (140, 110, 60))): im = im*(1-m[..., None])+np.array(c)*m[..., None]
P = lambda x, z: (int((x+250)/500*S), int((z+250)/500*S))
for n, l in inst.items():
    for i in range(0, len(l), 5):
        c = {'hedge_a': (20, 60, 20), 'tree_a': (30, 90, 30), 'tree_b': (30, 90, 30), 'tree_c': (40, 140, 60)}.get(n, (60, 60, 220))
        if n in SIZE:
            w, d = SIZE[n]; y = l[i+3]; pts = [P(l[i]+math.cos(y)*a+math.sin(y)*b, l[i+2]-math.sin(y)*a+math.cos(y)*b) for a, b in ((-w/2, -d/2), (w/2, -d/2), (w/2, d/2), (-w/2, d/2))]; cv2.fillPoly(im, [np.array(pts)], (40, 40, 200))
        else: cv2.circle(im, P(l[i], l[i+2]), 3 if 'tree' in n or 'hedge' in n else 2, c, -1)
cv2.imwrite(OUT+'/overview.png', im.astype(np.uint8))
