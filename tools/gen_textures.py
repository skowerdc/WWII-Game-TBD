"""Procedural tileable textures. python3 tools/gen_textures.py [names...]  -> assets/textures/*.png
Every surface: <name>.png albedo, <name>_n.png normal (OpenGL, y up). Terrain layers also go into terrain_a.png / terrain_n.png arrays."""
import numpy as np, cv2, sys, os
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
S = 1024; OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets/textures')
Y, X = np.mgrid[0:S, 0:S].astype(np.float32)/S
def fbm(beta, seed, lo=1, hi=400, ax=1., ay=1.):
    """periodic noise, spectrum 1/f^beta, normalised to std 1; ax/ay stretch"""
    r = np.random.default_rng(seed); f = np.fft.fft2(r.standard_normal((S, S)))
    ky = np.fft.fftfreq(S)[:, None]*S*ay; kx = np.fft.fftfreq(S)[None]*S*ax; k = np.hypot(kx, ky); k[0, 0] = 1
    f *= k**-beta*(k >= lo)*(k <= hi); f[0, 0] = 0; n = np.fft.ifft2(f).real.astype(np.float32); return n/n.std()
def blur(a, s): return gaussian_filter(a, s, mode='wrap')
def ss(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def n01(a): return np.clip(a*.22+.5, 0, 1)
def voro(pts, wx=0, wy=0):
    """periodic voronoi: id, distance to edge (in uv), offset from site"""
    p = np.stack([(X+wx).ravel() % 1, (Y+wy).ravel() % 1], 1); d, i = cKDTree(pts % 1, boxsize=1).query(p, k=2)
    a, b = (pts % 1)[i[:, 0]], (pts % 1)[i[:, 1]]; w = lambda v: (v+.5) % 1-.5
    e = w(b-a); m = w(p-a); L = np.hypot(*e.T)+1e-9; edge = L/2-(m*e).sum(1)/L
    return i[:, 0].reshape(S, S), edge.reshape(S, S).astype(np.float32), m.reshape(S, S, 2).astype(np.float32)
def ramp(t, cols):
    """t 0..1 -> interpolate list of rgb 0..255"""
    c = np.array(cols, np.float32); x = np.clip(t, 0, 1)*(len(c)-1); i = np.minimum(x.astype(int), len(c)-2); f = (x-i)[..., None]; return c[i]*(1-f)+c[i+1]*f
def normal(h, k):
    """h in uv units * k"""
    gx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*S/2*k; gy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))*S/2*k
    n = np.stack([-gx, gy, np.ones_like(h)], -1); return n/np.linalg.norm(n, axis=-1, keepdims=True)
LIT = .55
def lit(h, k, amt=.5):
    """baked painterly edge light from the upper left, keeps textures readable from far above"""
    n = normal(h, k); return 1+LIT*amt*np.clip(-n[..., 0]*.5+n[..., 1]*.8, -1, 1)
def cavity(h, s, k): return np.clip(1+(h-blur(h, s))*k, .45, 1.35)
def save(name, c, h=None, k=1., nrm=None, alpha=None):
    c = np.clip(c, 0, 255).astype(np.uint8)
    im = cv2.cvtColor(c, cv2.COLOR_RGB2BGR)
    if alpha is not None: im = np.dstack([im, np.clip(alpha*255, 0, 255).astype(np.uint8)])
    cv2.imwrite(f'{OUT}/{name}.png', im)
    if h is not None: nrm = normal(h, k)
    if nrm is not None: cv2.imwrite(f'{OUT}/{name}_n.png', ((nrm[..., ::-1]*.5+.5)*255+.5).astype(np.uint8))
def strokes(n, seed, L, W, col, ang=None, bend=.3, hgt=None, base=None, hbase=None):
    """wrapped blade strokes painted back to front. col(t)->rgb"""
    r = np.random.default_rng(seed); im = base.copy(); hh = hbase.copy()
    a = r.uniform(0, 6.283, n) if ang is None else r.normal(ang[0], ang[1], n)+(r.random(n) < .5)*np.pi*ang[2]
    P = r.uniform(0, S, (n, 2)); l = r.uniform(*L, n); w = r.uniform(*W, n); t = np.linspace(0, 1, n)**1.0; v = np.clip(t*.75+r.normal(0, .16, n)+.05, 0, 1)
    for i in range(n):
        d = np.array([np.cos(a[i]), np.sin(a[i])]); q = np.array([-d[1], d[0]]); b = r.normal(0, bend)*l[i]
        p0 = P[i]; p1 = p0+d*l[i]*.55+q*b*.35; p2 = p0+d*l[i]+q*b; o = q*w[i]*.5
        poly = np.array([p0-o, p1-o*.9, p2, p1+o*.9, p0+o]); c = col(v[i], r); half = np.array([p0, p1+o*.0, p2, p1+o*.9, p0+o])
        for ox in (0, S, -S):
            if poly[:, 0].max()+ox < 0 or poly[:, 0].min()+ox > S: continue
            for oy in (0, S, -S):
                if poly[:, 1].max()+oy < 0 or poly[:, 1].min()+oy > S: continue
                pp = ((poly+(ox, oy))*16).astype(np.int32); cv2.fillPoly(im, [pp], c, cv2.LINE_AA, 4)
                cv2.fillPoly(im, [((half+(ox, oy))*16).astype(np.int32)], tuple(x*1.14 for x in c), cv2.LINE_AA, 4); cv2.fillPoly(hh, [pp], float(t[i]), cv2.LINE_8, 4)
    return im, hh
def pebbles(n, seed, smin, smax):
    """sparse stones: mask-height field and per-stone random"""
    r = np.random.default_rng(seed); h = np.zeros((S, S), np.float32); idm = np.zeros((S, S), np.float32)
    for _ in range(n):
        x, y = r.uniform(0, S, 2); s = smin+(smax-smin)*r.random()**3; a = r.uniform(0, 180); e = r.uniform(.6, .95); k = int(s*1.5)+2
        yy, xx = np.mgrid[-k:k+1, -k:k+1].astype(np.float32); c, q = np.cos(a), np.sin(a); u = (xx*c+yy*q)/s; v = (-xx*q+yy*c)/(s*e)
        d = np.abs(u)**2.6+np.abs(v)**2.6; m = np.sqrt(np.clip(1-d, 0, 1))*s/smax
        iy = (int(y)+np.arange(-k, k+1)) % S; ix = (int(x)+np.arange(-k, k+1)) % S; g = np.ix_(iy, ix); up = m > h[g]; h[g] = np.where(up, m, h[g]); idm[g] = np.where(up & (m > 0), r.random(), idm[g])
    return h, idm
T = {}
LAYER = {}      # terrain layer -> (albedo, height01, normal, rough)
def tex(f): T[f.__name__] = f; return f
def terra(i, name, c, h, k, rough):
    c = np.clip(c, 0, 255); save(name, c, h, k); hh = (h-h.min())/(h.max()-h.min()); LAYER[i] = (c, hh, normal(h, k), np.broadcast_to(np.asarray(rough, np.float32), (S, S)))
@tex
def grass():
    b = ramp(n01(fbm(1.2, 1)), [(46, 58, 22), (70, 82, 32)]).astype(np.float32); pal = np.array([(44, 54, 28), (66, 79, 39), (87, 100, 50), (110, 119, 63), (146, 142, 90)], np.float32)
    def col(v, r):
        c = pal[min(int(v*4), 3)]*(1-(v*4) % 1)+pal[min(int(v*4)+1, 4)]*((v*4) % 1)
        if r.random() < .09: c = np.array((158, 144, 98.))
        return tuple(float(x) for x in c*r.uniform(.92, 1.08))
    im, h = strokes(30000, 2, (26, 62), (4, 7.5), col, base=np.ascontiguousarray(b), hbase=np.zeros((S, S), np.float32))
    h = blur(h, .8); big = fbm(1.8, 3, 1, 8); im = im*(1+.05*big[..., None])
    im = im*.86+blur(im, (5, 5, 0))*.14; terra(0, 'grass', im, h*.02, 1.0, .95)
@tex
def dirt():
    a = fbm(1.4, 10); f = fbm(.7, 11, 20); peb, pid = pebbles(900, 12, 2, 11); peb2, p2 = pebbles(16, 13, 14, 30)
    h = a*.10+f*.045+peb*.55+peb2*.9; c = ramp(n01(a*.8+f*.35), [(132, 108, 77), (154, 129, 94), (172, 148, 112)])
    st = ramp(pid, [(136, 120, 98), (172, 158, 132), (154, 136, 112)]); m = ss(.02, .1, peb)[..., None]; c = c*(1-m)+st*m; st = ramp(p2, [(150, 138, 118), (190, 176, 150)]); m = ss(.02, .12, peb2)[..., None]; c = c*(1-m)+st*m
    c = c*(lit(h*.012, 1, .55)*cavity(h, 6, .35))[..., None]; terra(1, 'dirt', c, h*.012, 1, .95)
@tex
def mud():
    a = fbm(1.9, 20); f = fbm(1.1, 21, 10); peb, pid = pebbles(260, 22, 3, 13); h = a*.3+f*.07+peb*.35
    r = np.random.default_rng(23)      # boot prints
    for _ in range(26):
        x, y, g = r.uniform(0, 1), r.uniform(0, 1), r.uniform(0, 6.28); w = lambda v: (v+.5) % 1-.5
        u = w(X-x)*np.cos(g)+w(Y-y)*np.sin(g); v = -w(X-x)*np.sin(g)+w(Y-y)*np.cos(g); hw = .017+.004*np.cos(u*60)
        d = np.maximum(np.abs(u)-.055, 0)**2+np.maximum(np.abs(v)-hw*.5, 0)**2; m = ss(.013, .007, np.sqrt(d)); h = h-m*(.5+.13*np.sign(np.sin(u*420)))+.25*np.exp(-((np.sqrt(d)-.016)/.005)**2)
    wet = ss(.1, -.9, a+.4*f); c = ramp(n01(a*.7+f*.4), [(84, 62, 40), (112, 84, 55), (136, 106, 72)])*(1-.22*wet[..., None]); c = c*(lit(h*.014, 1, .6)*cavity(h, 8, .3))[..., None]
    terra(2, 'mud', c, blur(h, .7)*.014, 1, .92-.45*wet)
@tex
def plough():
    a = fbm(1.3, 30); f = fbm(.8, 31, 12); cl, cid = pebbles(1700, 32, 4, 24); rows = 5; ph = (Y+.006*fbm(1.8, 33, 1, 10))*rows*2*np.pi; r = np.sin(ph); fur = np.sign(r)*np.abs(r)**.8
    h = fur*1.5+a*.16+f*.1+cl*.9*(.5+.5*r); c = ramp(n01(fur*.9+a*.5+f*.3), [(82, 56, 36), (118, 84, 54), (150, 112, 74)]); m = ss(.03, .2, cl)[..., None]*.55; c = c*(1-m)+ramp(cid, [(110, 78, 50), (162, 124, 84)])*m
    straw = np.ascontiguousarray(np.zeros((S, S, 3), np.float32)); im, hh = strokes(420, 34, (14, 40), (2, 3.5), lambda v, r: (196., 172., 112.), base=straw, hbase=np.zeros((S, S), np.float32)); m = (im.sum(-1) > 30)[..., None]*.7; c = c*(1-m)+im*m
    c = c*(lit(h*.016, 1, .5)*cavity(h, 10, .12))[..., None]; terra(3, 'plough', c, h*.016, 1, .96)
@tex
def straw():
    b = ramp(n01(fbm(1.3, 40)), [(120, 94, 54), (150, 120, 70)]).astype(np.float32); pal = np.array([(138, 108, 56), (178, 144, 76), (208, 176, 98), (228, 202, 128)], np.float32)
    def col(v, r): x = v*3; i = min(int(x), 2); return tuple(float(q) for q in (pal[i]*(1-x+i)+pal[i+1]*(x-i))*r.uniform(.93, 1.07))
    im, h = strokes(15000, 41, (34, 110), (3, 6), col, bend=.12, base=np.ascontiguousarray(b), hbase=np.zeros((S, S), np.float32)); terra(4, 'straw', im, blur(h, .8)*.012, 1, .95)
def coursed(rows, per, seed, jx, jy):
    r = np.random.default_rng(seed); p = []
    for j in range(rows):
        k = per+int(r.integers(-1, 2)); o = r.random()
        for i in range(k): p.append(((i+o+r.uniform(-jx, jx))/k, (j+.5+r.uniform(-jy, jy))/rows))
    return np.array(p)
@tex
def cobble():
    ids, e, m = voro(coursed(17, 15, 50, .2, .2), .003*fbm(1.5, 51, 2, 40), .003*fbm(1.5, 52, 2, 40)); r = np.random.default_rng(53); k = r.random(400)[ids]
    dome = ss(.002, .02, e); g = fbm(1, 54, 8); h = blur(dome*.9+np.sqrt(np.clip(e*30, 0, 1))*.6, 4)+k*.35+g*.04
    c = ramp(k, [(104, 99, 90), (126, 119, 105), (114, 109, 99), (136, 128, 112)])*(1+.05*g[..., None]); gap = ramp(n01(g), [(92, 82, 62), (112, 99, 75)]); m = ss(.003, .008, e)[..., None]; c = gap*(1-m)+c*m
    c = c*(lit(h*.011, 1, .5)*cavity(h, 7, .2))[..., None]; terra(5, 'cobble', c, h*.011, 1, .85)
@tex
def stone():       # coursed rubble, 2.5 m
    ids, e, m = voro(coursed(14, 8, 60, .2, .16), .006*fbm(1.7, 61, 2, 60), .005*fbm(1.7, 62, 2, 60)); r = np.random.default_rng(63); k = r.random(400)[ids]; k2 = r.random(400)[ids]
    g = fbm(1.5, 64, 4, 160); f = fbm(.8, 65, 60, 260); face = ss(.003, .013, e); h = face*.75+ss(.006, .03, e)*.25+k2*.25+g*.12*face+f*.02
    c = ramp(k, [(150, 136, 110), (172, 158, 130), (160, 150, 130), (184, 170, 142), (140, 130, 112)])*(1+(.055*g+.03*f)[..., None]); mort = np.array((158, 148, 126.))*(1+.05*f[..., None]); m = ss(.0035, .009, e)[..., None]; c = mort*(1-m)+c*m
    c = c*(lit(h*.013, 1, .55)*cavity(h, 7, .12))[..., None]; save('stone', c, h*.013, 1)
def bond(rows, per, gap, seed, warp=.0012):
    r = np.random.default_rng(seed); yy = (Y+warp*fbm(1.6, seed+1, 2, 60))*rows; j = np.floor(yy).astype(int) % rows; xx = (X+warp*fbm(1.6, seed+2, 2, 60))*per+(j % 2)*.5; i = np.floor(xx).astype(int) % per
    fx, fy = xx % 1, yy % 1; ex = np.minimum(fx, 1-fx)/per; ey = np.minimum(fy, 1-fy)/rows; e = np.minimum(ex, ey)-gap; idn = j*per+i; return r, idn, e, fx, fy
@tex
def brick():       # 2.4 m: 32 rows, 10 per row
    r, idn, e, fx, fy = bond(32, 10, .0022, 70); k = r.random(400)[idn]; g = fbm(1, 73, 6); f = fbm(.4, 74, 80); face = ss(0, .0035, e+.0006*g); h = face*1.1+r.random(400)[idn]*.3+g*.07*face+f*.05
    c = ramp(k, [(128, 72, 54), (148, 84, 62), (160, 96, 72), (138, 78, 60), (168, 108, 82), (118, 70, 56)])*(1+(.06*g+.04*f)[..., None]); m = face[..., None]; c = np.array((186, 172, 146.))*(1+.05*f[..., None])*(1-m)+c*m
    c = c*(lit(h*.008, 1, .5)*cavity(h, 5, .15))[..., None]; save('brick', c, h*.008, 1)
@tex
def plaster():     # 3 m, cream with weather stains and a few bare patches
    g = fbm(1.6, 80); f = fbm(.7, 81, 20); dr = fbm(1.4, 82, 2, 200, ay=7); h = g*.12+f*.05; crack = np.abs(fbm(1.5, 83, 3, 90)); cr = .6*ss(.02, .0, crack)*ss(1.2, 1.9, fbm(1.8, 84, 1, 8)); bare = ss(2.25, 2.35, fbm(1.9, 85, 2, 30)+.1*f)
    c = ramp(n01(g*.6+f*.25+dr*.5), [(172, 162, 138), (192, 182, 157), (206, 197, 174)]); c = c*(1-.35*cr[..., None]); ids, e, m = voro(coursed(13, 8, 86, .2, .2)); sc = ramp(np.random.default_rng(87).random(300)[ids], [(158, 140, 108), (190, 172, 136)])*(.6+.4*ss(.002, .01, e))[..., None]; b = bare[..., None]; c = c*(1-b)+sc*b
    h = h-bare*.9-cr*.4+bare*ss(.002, .01, e)*.5; c = c*lit(h*.008, 1, .45)[..., None]; save('plaster', c, h*.008, 1)
def shingles(name, rows, per, seed, pal, curve, k, wear):
    r, idn, e, fx, fy = bond(rows, per, .0012, seed, .0009); n = rows*per; q = r.random(n)[idn]; g = fbm(1.1, seed+3, 5); f = fbm(.5, seed+4, 60)
    low = fy+(r.normal(0, .03, n)[idn]); edge = ss(.0, .0022, e); h = low*1.0+edge*.35+(1-(2*fx-1)**2)*curve+g*.05+(r.random(n)[idn])*.22
    c = ramp(q, pal)*(1+(.06*g+.03*f)[..., None]); c = c*(.58+.42*edge)[..., None]
    c = c*(1-.30*ss(.20, .0, fy)+.10*ss(.86, .97, fy))[..., None]; moss = ss(1.1, 2.0, fbm(1.6, seed+5, 2, 200))[..., None]*wear; c = c*(1-moss)+np.array((116, 118, 62.))*moss
    save(name, c*(1+.06*fbm(1.8, seed+6, 1, 6))[..., None], h*k, 1)
@tex
def slate(): shingles('slate', 14, 12, 90, [(82, 88, 96), (94, 100, 108), (88, 94, 101), (104, 109, 115), (78, 84, 92)], .05, .012, .35)
@tex
def tile(): shingles('tile', 12, 14, 100, [(142, 80, 60), (160, 92, 68), (150, 85, 63), (172, 106, 80), (130, 72, 56)], .45, .014, .25)
@tex
def planks():      # 2 m, 10 vertical boards
    r = np.random.default_rng(110); B = 10; x = X*B; i = np.floor(x).astype(int) % B; fx = x % 1; off = r.random(B)[i]; g = fbm(1.0, 111, 3, 500, ay=22); kn = fbm(1.7, 112, 2, 60, ay=4)
    grain = np.sin((fx*5+kn*.9+off*9)*6.283)*.5+g*.8; e = np.minimum(fx, 1-fx)/B; edge = ss(.0008, .004, e); jy = (Y+off) % 1; ej = np.minimum(jy, 1-jy); joint = ss(.0006, .003, ej); h = edge*joint*1.2+grain*.12+r.random(B)[i]*.3
    c = ramp(r.random(B)[i]*.55+.22+grain*.12, [(98, 80, 58), (136, 112, 82), (164, 140, 106), (180, 160, 128)]); c = c*(.35+.65*edge*joint)[..., None]
    for dy in (.02, -.02):
        d = np.hypot((np.minimum(np.abs(fx-.22), np.abs(fx-.78)))/B, ((jy-dy+.5) % 1)-.5); m = ss(.0035, .0022, d); c = c*(1-m[..., None])+np.array((58, 46, 38.))*m[..., None]; h = h+m*.5
    save('planks', c*lit(h*.008, 1, .4)[..., None], h*.008, 1)
@tex
def crate():       # one face, 0..1, framed boards
    g = fbm(1.0, 121, 3, 500, ax=22); kn = fbm(1.7, 122, 2, 60, ax=4); r = np.random.default_rng(123); B = 5; j = np.floor(Y*B).astype(int); fy = Y*B % 1; grain = np.sin((fy*4+kn*.8+r.random(B)[j]*9)*6.283)*.5+g*.8; edge = ss(.001, .006, np.minimum(fy, 1-fy)/B)
    h = edge*.8+grain*.1; c = ramp(r.random(B)[j]*.4+.3+grain*.12, [(126, 98, 60), (166, 134, 86), (192, 162, 110)])*(.4+.6*edge)[..., None]
    fr = np.minimum(np.minimum(X, 1-X), np.minimum(Y, 1-Y)); vert = np.minimum(X, 1-X) < np.minimum(Y, 1-Y); g2 = np.where(vert, g.T, g); f = ss(.125, .118, fr); c2 = ramp(.55+g2*.12, [(142, 110, 68), (178, 146, 96), (206, 176, 122)])
    c = c*(1-f[..., None])+c2*f[..., None]; c = c*(1-.55*ss(.017, .0, np.abs(fr-.132)))[..., None]; h = h*(1-f)+f*(2+g2*.1); h = h-ss(.012, 0, fr)*1.2
    for x in (.06, .94):
        for y in np.linspace(.06, .94, 6): d = np.minimum(np.hypot(X-x, Y-y), np.hypot(Y-x, X-y)); m = ss(.010, .007, d); c = c*(1-m[..., None])+np.array((72, 64, 58.))*m[..., None]
    st = np.zeros((S, S), np.uint8); cv2.putText(st, 'RATIONS', (255, 500), cv2.FONT_HERSHEY_DUPLEX, 3.6, 255, 14, cv2.LINE_AA); cv2.putText(st, '24 LOT 6', (290, 650), cv2.FONT_HERSHEY_DUPLEX, 3.2, 255, 12, cv2.LINE_AA)
    m = (st/255.*ss(-1.2, -.2, fbm(1, 125, 10)))[..., None]*.75; c = c*(1-m)+np.array((58, 48, 38.))*m; save('crate', c*lit(h*.007, 1, .45)[..., None], h*.007, 1)
@tex
def bark():
    w = .02*fbm(1.6, 131, 2, 60); r = np.random.default_rng(130); p = r.random((150, 2)); p[:, 1] *= 1; q = p*np.array([1, 1]); d = fbm(1.0, 132, 3, 300, ay=5); v = np.abs(fbm(1.3, 133, 7, 90, ay=5)); h = np.clip(v, 0, 1.4)+d*.18; c = ramp(np.clip(h*.62, 0, 1), [(62, 50, 38), (112, 96, 74), (142, 126, 100), (166, 150, 124)])
    ms = ss(.6, 1.6, fbm(1.7, 134, 2, 80))[..., None]*.35; c = c*(1-ms)+np.array((112, 118, 70.))*ms; save('bark', c*lit(h*.014, 1, .4)[..., None], h*.014, 1)
@tex
def canvas():      # neutral light cloth, tinted by material
    wv = np.sin(X*256*np.pi*2)*.5+np.sin(Y*256*np.pi*2)*.5; f = fbm(2.6, 140, 1, 14); f2 = fbm(2.4, 141, 2, 26, ay=2.5); st = fbm(1.5, 142); h = f*.7+f2*.45+wv*.010; seam = ss(.004, .002, np.abs((X*2+.25) % 1-.5)/2); st2 = ss(.002, .001, np.abs(np.abs((X*2+.25) % 1-.5)/2-.008))*(np.sin(Y*300) > 0)
    c = np.array((206, 204, 192.))*(1+.06*st+.03*wv-.28*seam-.2*st2)[..., None]; save('canvas', c*lit(h*.016, 1, .5)[..., None], (h+seam*.3)*.016, 1)
@tex
def sandbag():     # burlap; one bag spans 0..1, folds near both ends
    wv = np.sin(X*160*np.pi*2)*np.sin(Y*110*np.pi*2); f = fbm(1.7, 150, 2, 60); e = np.minimum(X, 1-X); fold = np.sin((Y*14+fbm(1.8, 151, 1, 12)*.2)*6.283)*ss(.2, .03, e); h = f*.35+fold*.5+wv*.10; g = fbm(1.2, 152)
    c = ramp(n01(g*.6+f*.4), [(158, 136, 96), (184, 162, 118), (204, 184, 140)])*(1+.10*wv-.35*ss(.055, .04, e)*ss(.03, .045, e))[..., None]; seam = ss(.006, .003, np.abs(Y-.5)); c = c*(1-.3*seam[..., None]); save('sandbag', c*lit(h*.016, 1, .5)[..., None], h*.016, 1)
@tex
def rust():        # bare rusty steel
    a = fbm(1.4, 160); f = fbm(.8, 161, 12); h = a*.12+f*.09; c = ramp(n01(a*.7+f*.45), [(62, 44, 36), (102, 66, 46), (138, 90, 60), (112, 92, 78)]); save('rust', c*lit(h*.008, 1, .5)[..., None], h*.008, 1)
@tex
def paint():       # neutral painted metal with chips and dust, tinted by material
    a = fbm(1.5, 170); f = fbm(1.0, 171, 10); chip = ss(1.8, 1.95, f*.75+a*.75); dust = ss(-.5, 2, fbm(1.6, 172, 1, 80)); dr = fbm(1.4, 173, 2, 200, ay=7); c = np.array((205, 205, 200.))*(1+.035*a+.03*dr)[..., None]; c = c*(1-.1*dust[..., None])+np.array((186, 166, 128.))*.1*dust[..., None]
    c = c*(1-chip[..., None])+np.array((128, 96, 74.))*chip[..., None]; h = -chip*.5+f*.02; save('paint', c*lit(h*.006, 1, .5)[..., None], h*.006, 1)
@tex
def dark():        # window glass and dark interior
    g = fbm(1.8, 180, 1, 40); c = ramp(n01(g+(Y-.5)*2), [(30, 40, 46), (52, 66, 72), (92, 108, 110)]); save('dark', c, g*.002, 1)
@tex
def ashlar():      # dressed limestone, fine grain, soft stains, tool marks; no joints
    g = fbm(1.6, 190, 1, 60); f = fbm(.7, 191, 30, 300); tl = fbm(1.0, 192, 8, 200, ax=3, ay=.6); h = g*.05+f*.05+tl*.05; pit = ss(2.0, 2.6, fbm(.9, 193, 20, 120))
    c = ramp(n01(g*.7+f*.25), [(158, 146, 122), (178, 167, 142), (190, 180, 156)])*(1+.02*f-.18*pit)[..., None]; save('ashlar', c*lit(h*.010, 1, .5)[..., None], (h-pit*.2)*.010, 1)
@tex
def glass():       # small leaded panes
    n = 9; fx, fy = X*n % 1, Y*n*1.0 % 1; e = np.minimum(np.minimum(fx, 1-fx), np.minimum(fy, 1-fy)); k = np.random.default_rng(195).random((n, n))[np.floor(Y*n).astype(int) % n, np.floor(X*n).astype(int) % n]
    c = ramp(k, [(34, 46, 50), (56, 72, 76), (44, 58, 56), (74, 88, 86)]); m = ss(.05, .09, e)[..., None]; c = np.array((44, 44, 42.))*(1-m)+c*m; save('glass', c, (ss(.03, .1, e)*-.3+k*.2)*.006, 1)
# ---------------------------------------------------------------- cutouts
def sprig(r, size, nb, ls, pal, twig, spread=.44, per=22, long=2.0):
    """leaves along thin branching twigs, ragged outline, low contrast from leaf to leaf"""
    ss_ = 2; Z = size*ss_; im = np.zeros((Z, Z, 3), np.float32); al = np.zeros((Z, Z), np.float32); ls = ls*ss_; c0 = np.array([Z/2, Z/2]); L = []
    for b in range(nb):
        a = b*2.39996+r.normal(0, .25); n = per; p = c0+r.normal(0, Z*.05, 2); reach = Z*spread*r.uniform(.55, 1.08); bend = r.normal(0, .5); pts = [p]
        for i in range(n): t = i/n; d = np.array([np.cos(a+bend*t), np.sin(a+bend*t)]); p = p+d*reach/n; pts.append(p); sd = 1 if i % 2 else -1; L.append((p+r.normal(0, ls*.35, 2), a+bend*t+sd*r.uniform(.4, 1.3), t))
        for q0, q1 in zip(pts[:-2], pts[1:]): cv2.line(im, q0.astype(int).tolist(), q1.astype(int).tolist(), twig, 4, cv2.LINE_AA); cv2.line(al, q0.astype(int).tolist(), q1.astype(int).tolist(), 1., 4, cv2.LINE_AA)
    r.shuffle(L); L.sort(key=lambda x: x[2]+r.uniform(-.35, .35))
    for i, (p, a, t) in enumerate(L):
        v = np.clip(.22+.42*i/len(L)+r.normal(0, .13), 0, .999)*(len(pal)-1); k = int(v); c = np.array(pal[k])*(1-v+k)+np.array(pal[k+1])*(v-k); s = ls*r.uniform(.7, 1.2); d = np.array([np.cos(a), np.sin(a)]); q = np.array([-d[1], d[0]])*r.uniform(.45, 1); th = np.linspace(0, np.pi, 7)
        U_ = [p+d*s*(1-np.cos(x))*long*.5+q*s*.46*np.sin(x)**1.2 for x in th]; D_ = [p+d*s*(1-np.cos(x))*long*.5-q*s*.46*np.sin(x)**1.2 for x in th]; f = lambda P: [(np.array(P)*16).astype(np.int32)]
        cv2.fillPoly(im, f(U_+D_[::-1]), (c*.94).tolist(), cv2.LINE_AA, 4); cv2.fillPoly(al, f(U_+D_[::-1]), 1., cv2.LINE_AA, 4); cv2.fillPoly(im, f(U_), (c*1.05).tolist(), cv2.LINE_AA, 4)
    return cv2.resize(im, (size, size), interpolation=cv2.INTER_AREA), cv2.resize(al, (size, size), interpolation=cv2.INTER_AREA)
def bleed(im, al):
    """fill transparent pixels with nearby colour so mipmaps stay clean"""
    a = al[..., None]; acc = im*a; w = a.copy(); out = im.copy(); 
    for s in (3, 9, 30, 90): b = cv2.GaussianBlur(acc, (0, 0), s); bw = cv2.GaussianBlur(w[..., 0], (0, 0), s)[..., None]; out = np.where((a < .5) & (bw > .002), b/np.maximum(bw, 1e-4), out) if s == 90 else np.where((a < .5) & (bw > .05), b/np.maximum(bw, 1e-4), out)
    return out
@tex
def foliage():
    """atlas 2x2: broad leaves | small hedge leaves / orchard leaves | bark (left half) and closed leaf wall (right half)"""
    r = np.random.default_rng(200); H = 512; tw = (74, 64, 48.); oak = [(38, 48, 26), (56, 69, 34), (76, 90, 44), (98, 110, 56), (122, 130, 72)]; thorn = [(36, 48, 27), (52, 66, 34), (70, 85, 43), (90, 104, 54), (112, 122, 68)]; apple = [(48, 58, 32), (68, 80, 42), (90, 102, 54), (112, 122, 68), (138, 142, 90)]
    A = sprig(r, H, 58, 19, oak, tw, .43, 22); B = sprig(r, H, 70, 15, thorn, tw, .43, 26, 1.7); C = sprig(r, H, 50, 17, apple, tw, .43, 22, 2.2)
    b = cv2.cvtColor(cv2.imread(OUT+'/bark.png'), cv2.COLOR_BGR2RGB)[:H, :H//2].astype(np.float32); im = np.zeros((S, S, 3), np.float32); al = np.zeros((S, S), np.float32)
    for (i, a), (y, x) in zip((A, B, C), ((0, 0), (0, H), (H, 0))): im[y:y+H, x:x+H] = bleed(i, a); al[y:y+H, x:x+H] = a
    w = np.zeros((H, H//2, 3), np.float32)+(34, 44, 26)        # leaf wall, tiles in both directions
    for i in range(2600):
        v = np.clip(i/2600*.75+r.normal(0, .12), 0, .999)*4; k = int(v); c = np.array(thorn[k])*(1-v+k)+np.array(thorn[k+1])*(v-k); p = r.uniform(0, 1, 2)*(H//2, H); a = r.uniform(0, 6.28); d = np.array([np.cos(a), np.sin(a)])*11; q = np.array([-d[1], d[0]])*.42
        for ox in (0, H//2, -H//2):
            for oy in (0, H, -H): cv2.fillPoly(w, [((np.array([p-d, p+q, p+d, p-q])+(ox, oy))*16).astype(np.int32)], c.tolist(), cv2.LINE_AA, 4)
    im[H:, H:H+H//2] = b; im[H:, H+H//2:] = w; al[H:, H:] = 1; save('foliage', im, alpha=al)
def blades(name, n, seed, pal, hmin, hmax, w, head=False):
    r = np.random.default_rng(seed); im = np.zeros((512, 512, 3), np.float32); al = np.zeros((512, 512), np.float32)
    for i in range(n):
        x0 = r.uniform(70, 442); h = 512*r.uniform(hmin, hmax); bx = r.normal(0, .16)*h; t = np.linspace(0, 1, 9); xs = x0+bx*t**2; ys = 511-h*t; ww = w*r.uniform(.7, 1.2)*(1-t**2.2 if not head else np.full(9, .55)); v = np.clip(i/n*.7+r.uniform(0, .3), 0, .999)*(len(pal)-1); k = int(v); c = np.array(pal[k])*(1-v+k)+np.array(pal[k+1])*(v-k)
        for j in range(8):
            q = np.array([(xs[j]-ww[j], ys[j]), (xs[j]+ww[j], ys[j]), (xs[j+1]+ww[j+1], ys[j+1]), (xs[j+1]-ww[j+1], ys[j+1])]); s = .74+.32*t[j]; f = [(q*16).astype(np.int32)]; cv2.fillPoly(im, f, (c*s).tolist(), cv2.LINE_AA, 4); cv2.fillPoly(al, f, 1., cv2.LINE_AA, 4)
            q[[0, 3]] = (q[[0, 3]]+q[[1, 2]])/2; cv2.fillPoly(im, [(q*16).astype(np.int32)], (c*s*1.15).tolist(), cv2.LINE_AA, 4)
        if head:
            d = np.array([xs[-1]-xs[-2], ys[-1]-ys[-2]]); d /= np.hypot(*d); p = np.array([xs[-1], ys[-1]])
            for g in range(9):
                for sd in (-1, 1): o = p+d*(g*8)+np.array([-d[1], d[0]])*sd*6; cv2.ellipse(im, o.astype(int).tolist(), (9, 5), np.degrees(np.arctan2(d[1], d[0]))+sd*20, 0, 360, (np.array((226, 190, 106))*r.uniform(.8, 1.12)).tolist(), -1, cv2.LINE_AA); cv2.ellipse(al, o.astype(int).tolist(), (9, 5), np.degrees(np.arctan2(d[1], d[0]))+sd*20, 0, 360, 1., -1, cv2.LINE_AA)
            cv2.line(im, p.astype(int).tolist(), (p+d*95).astype(int).tolist(), (232, 206, 130), 2, cv2.LINE_AA); cv2.line(al, p.astype(int).tolist(), (p+d*95).astype(int).tolist(), 1., 2, cv2.LINE_AA)
    save(name, bleed(im, al), alpha=al)
@tex
def blade_grass(): blades('blade_grass', 46, 210, [(54, 66, 34), (72, 86, 42), (90, 104, 51), (112, 120, 64), (160, 150, 98)], .35, .97, 9)
@tex
def blade_wheat(): blades('blade_wheat', 26, 211, [(160, 130, 68), (196, 162, 88), (220, 190, 112)], .55, .78, 7, True)
def smoke():
    h = 256; y, x = np.mgrid[-1:1:h*1j, -1:1:h*1j]; n = cv2.resize(fbm(1.7, 220, 1, 60), (h, h)); d = np.hypot(x, y); a = ss(1.0, .25, d+n*.09)*(.75+.25*n01(n)); c = np.clip(150+n*30-y*40, 0, 255); cv2.imwrite(OUT+'/smoke.png', np.dstack([c, c, c, a*255]).astype(np.uint8))
def noise_map():
    im = np.dstack([n01(fbm(1.5, 230, 1, 60)), n01(fbm(1.2, 231, 4, 120)), n01(fbm(1.8, 232, 1, 12))]); cv2.imwrite(OUT+'/noise.png', cv2.resize((im*255).astype(np.uint8), (512, 512)))
if __name__ == '__main__':
    w = sys.argv[1:]
    for n, f in T.items():
        if not w or n in w or (n in ('grass', 'dirt', 'mud', 'plough', 'straw', 'cobble') and 'terrain' in w): print(n, flush=True); f()
    if len(LAYER) == 6:   # vertical strips for the 2d_array_texture importer: albedo+height, and normal(A,G)+rough(R)
        a = np.vstack([np.dstack([LAYER[i][0][..., ::-1], LAYER[i][1]*255]) for i in range(6)]); cv2.imwrite(OUT+'/terrain_a.png', a.astype(np.uint8))
        a = np.vstack([np.dstack([LAYER[i][3]*255, (LAYER[i][2][..., 1]*.5+.5)*255, LAYER[i][3]*255, (LAYER[i][2][..., 0]*.5+.5)*255]) for i in range(6)]); cv2.imwrite(OUT+'/terrain_n.png', a.astype(np.uint8))
    if not w or 'misc' in w: smoke(); noise_map()
