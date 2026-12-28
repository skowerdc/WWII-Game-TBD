"""Clean building kit used by build_props.py: walls with real openings, reveals, framed windows, panelled doors, plinths, roofs with
rafters and gutters. All parts are placed in the local frame of their wall: x along it, y up, z outward, z = 0 is the outer face.
check() proves for every building that no part floats and no two faces of the same direction lie on top of each other."""
import math, random
from mathutils import Vector as V, Matrix as M
FLOOR = .12; BASE = -.9; PLINTH = .38; RV = .2      # floor level, foundation depth, plinth top, depth of the window frame in the wall
class Side:
    """one wall. holes: dict(s, w, y0, y1, kind=win|open|door|gap, arch, sh)"""
    def __init__(k, a, c, h, th, holes): k.a, k.c, k.h, k.th, k.holes = a, c, h, th, holes; k.L = math.dist(a, c); d = V((c[0]-a[0], 0, c[1]-a[1]))/k.L; o = d.cross(V((0, 1, 0))); k.m = M(((d.x, 0, o.x, a[0]), (0, 1, 0, 0), (d.z, 0, o.z, a[1]), (0, 0, 0, 1)))
def grime(y, s=0, h=5):
    """damp and dirt near the ground, soot below the eaves; returns a warm dark tint"""
    k = min(1, max(0, (y+.05)/1.15)); n = .06*math.sin(s*2.3+y)+.04*math.sin(s*5.1+1); k = min(1, max(0, k+n)); e = 1-.16*max(0, 1-(h-y)/.8) if y < h+.01 else .97
    return ((.56+.44*k)*e, (.55+.45*k)*e, (.47+.53*k)*e)
def register(G):
    B, mt, export, P = G['B'], G['mt'], G['export'], G['P']
    def slab(b, m, mat, x0, x1, y0, y1, z0, z1, skip='', col=None): b.part(); b.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0), m, skip=skip, col=col)
    def quad(b, m, mat, pts, col=None, T=None):
        t = G['TILE'].get(mat, 2); b.poly(mat, [m@V(p) for p in pts], [(p[0]/t, p[1]/t) for p in pts] if T is None else T, col)
    # ------------------------------------------------------------ walls
    def wall(b, c, sd, mo, mi, tops=None, base=BASE, zo=0., cap=False, dress='dress', cols=None, ground=True, inner=True):
        m = sd.m@M.Translation((0, 0, zo)); L, h, th = sd.L, sd.h, sd.th; H_ = [(q['s']-q['w']/2, q['s']+q['w']/2, q['y0'], q['y1'], q) for q in sd.holes]
        S = {0, L}; [S.update(q[:2]) for q in H_]; Y = {base, h}; [Y.update(q[2:4]) for q in H_]
        if ground: Y |= {0., .55, 1.15, min(h-.7, 2.4)}
        if tops: S |= set(cols)
        else: S |= {L*i/max(1, round(L/2.2)) for i in range(1, round(L/2.2))} if ground else set()
        cl = lambda z: [q for i, q in enumerate(z) if i == 0 or q-z[i-1] > .03]; S = cl(sorted(s for s in S if 0 <= s <= L)); S[-1] = L; Y = cl(sorted(y for y in Y if base <= y <= h)); b.part(); hh = []
        for s0, s1 in zip(S, S[1:]):
            sm = (s0+s1)/2; top = min(h, tops(sm)) if tops else h
            for q in H_:
                if tops and q[0] < sm < q[1] and top < q[3]+.25: top = min(top, q[2]) if q[2] > .2 else FLOOR
            hh.append(top); ys = [y for y in Y if y < top-.05]+[top]
            for y0, y1 in zip(ys, ys[1:]):
                ym = (y0+y1)/2; ins = [q for q in H_ if q[0] < sm < q[1] and q[2] < ym < q[3]]
                if ins: continue
                under = any(q[0]-.01 < sm < q[1]+.01 and abs(q[2]-y1) < .02 and q[4]['kind'] in ('win', 'open') for q in H_)
                f = lambda s, y, u=0: tuple(x*(.80 if u else 1) for x in grime(y, s, h if not tops else 99)) if ground else (1, 1, 1)
                quad(b, m, mo, [(s0, y0, 0), (s1, y0, 0), (s1, y1, 0), (s0, y1, 0)], [f(s0, y0), f(s1, y0), f(s1, y1, under), f(s0, y1, under)]); quad(c, m, 'stone', [(s0, y0, 0), (s1, y0, 0), (s1, y1, 0), (s0, y1, 0)])
                if y1 > FLOOR+.02 and inner:
                    g = lambda y: .72+.28*min(1, max(0, (y-FLOOR)/.8)); yy = max(y0, FLOOR-.05); quad(b, m, mi, [(s1, yy, -th), (s0, yy, -th), (s0, y1, -th), (s1, y1, -th)], [g(yy), g(yy), g(y1), g(y1)]); quad(c, m, 'stone', [(s1, y0, -th), (s0, y0, -th), (s0, y1, -th), (s1, y1, -th)])
        if tops or cap:
            for i, (s0, s1) in enumerate(zip(S, S[1:])):
                y = hh[i]
                if y <= FLOOR+.001 and tops: continue
                if any(q[0] < (s0+s1)/2 < q[1] and q[3] >= y-.01 and q[2] <= .2 for q in H_): continue
                for q_, mat in ((b, mo), (c, 'stone')): yy = y+(.005 if abs(sd.a[0]-sd.c[0]) < .01 else 0); quad(q_, m, mat, [(s0, yy, 0), (s1, yy, 0), (s1, yy, -th), (s0, yy, -th)], [(.82, .80, .74)]*4, [(s0/2.5, 0), (s1/2.5, 0), (s1/2.5, .18), (s0/2.5, .18)])
            for i in range(len(S)):
                lo, hi = (hh[i-1] if i else BASE, hh[i] if i < len(hh) else BASE); s = S[i]
                if abs(lo-hi) < .02 or (not tops): continue
                a, z = sorted((lo, hi)); q = [(s, a, -th), (s, a, 0), (s, z, 0), (s, z, -th)]; q = q if hi > lo else q[::-1]; T = [(p[2]/2.5, p[1]/2.5) for p in q]
                if i in (0, len(S)-1): continue
                quad(b, m, mo, q, [.85]*4, T); quad(c, m, 'stone', q)
        for s0, s1, y0, y1, q in H_:
            if q.get('norv'): continue
            if tops and (min(tops(s0-.1), tops(s1+.1)) < y1+.25 or y1 > h): continue
            yb = max(y0, FLOOR) if q['kind'] in ('door', 'gap') else y0; k = [.78, .78, .92, .92]; n = 8 if q.get('arch') else 0; r = (s1-s0)/2; ya = y1-r if n else y1; sm = (s0+s1)/2
            rv = [([(s0, yb, 0), (s0, yb, -th), (s0, ya, -th), (s0, ya, 0)], k), ([(s1, yb, -th), (s1, yb, 0), (s1, ya, 0), (s1, ya, -th)], k)]
            if not n and y1 < h-.01: rv.append(([(s0, y1, 0), (s0, y1, -th), (s1, y1, -th), (s1, y1, 0)], [.62]*4))
            if y0 > base+.05 and q['kind'] not in ('door', 'gap'): rv.append(([(s0, y0, -th), (s0, y0, 0), (s1, y0, 0), (s1, y0, -th)], [.8]*4))
            for i in range(n):
                p0, p1 = [(sm-r*math.cos(math.pi*j/n), ya+r*math.sin(math.pi*j/n)) for j in (i, i+1)]; rv.append(([(p0[0], p0[1], 0), (p0[0], p0[1], -th), (p1[0], p1[1], -th), (p1[0], p1[1], 0)], [.7]*4))
                fc = [(p0[0], p0[1], 0), (p1[0], p1[1], 0), (p1[0], y1, 0), (p0[0], y1, 0)]
                fc = [p for j, p in enumerate(fc) if j == 0 or (V(p)-V(fc[j-1])).length > .001]
                if (V(fc[0])-V(fc[-1])).length < .001: fc.pop()
                if len(fc) > 2: quad(b, m, mo, fc, [grime(p[1], p[0], h) for p in fc]); quad(b, m, mi, [(p[0], p[1], -th) for p in fc][::-1])
            for pts, cc in rv:
                T = [(p[2]/2.2, p[1]/2.2) if pts[0][0] == pts[1][0] == pts[2][0] else (p[0]/2.2, p[2]/2.2) for p in pts]; quad(b, m, dress, pts, cc, T); quad(c, m, 'stone', pts)
    # ------------------------------------------------------------ parts of an opening
    def surround(b, m, q, dress='dress'):
        """dressed stones 2 cm proud of the wall: jamb blocks, lintel or arch ring, sill"""
        s, w, y0, y1 = q['s'], q['w'], q['y0'], q['y1']; r = w/2; ar = q.get('arch'); ya = y1-r if ar else y1; y = max(y0, FLOOR) if q['kind'] in ('door', 'gap') else y0; n = max(2, round((ya-y)/.36)); hgt = (ya-y)/n; g = .012
        for sg in (-1, 1):
            for i in range(n):
                l = .17 if i % 2 else .27; x0, x1 = sorted((s+sg*r, s+sg*(r+l))); t = .86+.09*((i*7+int(s*10)) % 3)/2; slab(b, m, dress, x0, x1, y+i*hgt+g, y+(i+1)*hgt-g, 0, .02, 'z', (t, t*.985, t*.95))
        if ar:
            k = 9; b.part()
            for i in range(k):
                a0, a1 = [math.pi*(i+e)/k for e in (.05, .95)]; R = r+.24; pt = lambda a, q_, z: m@V((s-q_*math.cos(a), ya+q_*math.sin(a), z)); f = [(a0, r), (a1, r), (a1, R), (a0, R)]; t = .88+.08*(i % 2)
                b.poly(dress, [pt(a, q_, .02) for a, q_ in f][::-1] if False else [pt(a, q_, .02) for a, q_ in f], [(q_*math.cos(a)/2, q_*math.sin(a)/2) for a, q_ in f], [t]*4)
                for (a, q_), (a_, r_) in zip(f, f[1:]+f[:1]): b.poly(dress, [pt(a_, r_, .02), pt(a, q_, .02), pt(a, q_, 0), pt(a_, r_, 0)], None, [t*.8]*4)
        else:
            k = 3 if w > 1.3 else 1; e = .22; 
            for i in range(k): slab(b, m, dress, s-r-e+(w+2*e)*i/k+(g if i else 0), s-r-e+(w+2*e)*(i+1)/k-(g if i < k-1 else 0), y1+.004, y1+.24, 0, .025, 'z', (.93-.05*(i % 2),)*3)
        if q['kind'] in ('win', 'open'):
            slab(b, m, dress, s-r-.12, s+r+.12, y0-.11, y0+.02, 0, .085, 'z', (.92, .90, .85)); b.poly(dress, [m@V(p) for p in ((s-r, y0+.02, 0), (s+r, y0+.02, 0), (s+r, y0+.02, -RV-.02), (s-r, y0+.02, -RV-.02))], [(0, 0), (w/2, 0), (w/2, .1), (0, .1)], [.88]*4)
    def sash(b, m, x0, x1, y0, y1, z, t=.055, d=.05, mat='frame', skip=True, bars=0, glass=False):
        """rectangular frame of four mitre-free bars; outer faces that touch the reveal are left out"""
        slab(b, m, mat, x0, x0+t, y0, y1, z-d, z, 'xyY' if skip else ''); slab(b, m, mat, x1-t, x1, y0, y1, z-d, z, 'XyY' if skip else ''); slab(b, m, mat, x0+t, x1-t, y0, y0+t, z-d, z, 'xXy' if skip else 'xX'); slab(b, m, mat, x0+t, x1-t, y1-t, y1, z-d, z, 'xXY' if skip else 'xX')
        for i in range(bars): y = y0+(y1-y0)*(i+1)/(bars+1); slab(b, m, mat, x0+t, x1-t, y-.014, y+.014, z-d*.75, z-d*.2, 'xX')
        if glass:
            b.part(); q = [(x0+t, y0+t, z-d*.55), (x1-t, y0+t, z-d*.55), (x1-t, y1-t, z-d*.55), (x0+t, y1-t, z-d*.55)]; quad(b, m, 'dark', q, None, [(0, 0), (1, 0), (1, 1), (0, 1)]); quad(b, m, 'dark', q[::-1], [.6]*4, [(0, 0), (1, 0), (1, 1), (0, 1)])
    def window(b, m, q, dress='dress'):
        s, w, y0, y1 = q['s'], q['w'], q['y0']+.02, q['y1']; r = w/2; th = q['th']; surround(b, m, q, dress)
        if q.get('arch'):          # church window: leaded glass behind stone mullions
            ya = q['y1']-r; k = 8; b.part(); arc = [(s-r*math.cos(math.pi*i/k), ya+r*math.sin(math.pi*i/k)) for i in range(k+1)]; f = [(s-r, y0)]+arc+[(s+r, y0)]; T = lambda f: [((x-s)/1.1, y/1.1) for x, y, z in f]
            f1 = [(x, y, -RV-.06) for x, y in f][::-1]; f2 = [(x, y, -RV-.10) for x, y in f]; quad(b, m, 'glass', f1, None, T(f1)); quad(b, m, 'glass', f2, [.8]*len(f2), T(f2))
            slab(b, m, dress, s-.05, s+.05, y0, ya+r*.98, -RV-.09, -RV+.02, 'yY'); slab(b, m, dress, s-r, s-.05, ya-.05, ya+.05, -RV-.09, -RV+.02, 'xX'); slab(b, m, dress, s+.05, s+r, ya-.05, ya+.05, -RV-.09, -RV+.02, 'xX'); return
        sash(b, m, s-r, s+r, y0, y1, -RV, .05, .07, 'frame')
        if q['kind'] == 'win':
            sash(b, m, s-r+.05, s, y0+.05, y1-.05, -RV-.012, .045, .045, 'frame', False, 2, True); sash(b, m, s, s+r-.05, y0+.05, y1-.05, -RV-.012, .045, .045, 'frame', False, 2, True)
        else:                     # casements swung open into the room
            for sg in (-1, 1):
                hx = s+sg*(r-.05); l = r-.06; mm = m@M.Translation((hx, 0, -RV-.05))@M.Rotation(-sg*math.radians(78 if sg > 0 else 84), 4, 'Y'); x0, x1 = sorted((0, -sg*l)); sash(b, mm, x0, x1, y0+.05, y1-.05, 0, .045, .04, 'frame', False, 2)
            slab(b, m, 'wood', s-r-.06, s+r+.06, q['y0']-.03, q['y0']+.025, -th-.05, -RV-.02, '')
        if q.get('sh'):
            l = r*.98
            for sg in (-1, 1):
                x0, x1 = sorted((s+sg*(r+.01), s+sg*(r+.01+l))); slab(b, m, q['sh'], x0, x1, q['y0']+.03, y1-.005, .026, .058, 'z', (.92, .92, .92)); b.part()
                for y in (.16, .84): yy = q['y0']+(y1-q['y0'])*y; slab(b, m, q['sh'], x0+.02, x1-.02, yy-.05, yy+.05, .055, .078, 'z')
                yy = (q['y0']+y1)/2; slab(b, m, 'iron', sorted((s+sg*(r-.02), s+sg*(r+.12)))[0], sorted((s+sg*(r-.02), s+sg*(r+.12)))[1], y1-.22, y1-.19, .054, .083, 'z')
                slab(b, m, q['sh'], x0, x1, q['y0']+.03, y1-.005, .018, .026, 'zZ')
    def leaf(b, m, x0, x1, y0, y1, z, mat='door', d=.05, rows=((.06, .40), (.46, .94))):
        """panelled door leaf, both faces"""
        w = x1-x0; h = y1-y0; st = .1; ys = [y0]+[y0+h*v for r in rows for v in r]+[y1]; cols = [(x0+st, x1-st)] if w < .75 else [(x0+st, (x0+x1)/2-st/2), ((x0+x1)/2+st/2, x1-st)]
        slab(b, m, mat, x0, x1, y0, y1, z-d+.012, z-.012, '', (.72, .72, .72)); xs = [x0]+[v for c_ in cols for v in c_]+[x1]
        for a, e, sk in ((z-.012, z, 'z'), (z-d, z-d+.012, 'Z')):
            for i in range(0, len(xs), 2): slab(b, m, mat, xs[i], xs[i+1], y0, y1, a, e, sk)
            for i in range(0, len(ys), 2):
                for x_0, x_1 in cols: slab(b, m, mat, x_0, x_1, ys[i], ys[i+1], a, e, sk+'xX')
    def door(b, c, m, q, dress='dress'):
        s, w, y1, th = q['s'], q['w'], q['y1'], q['th']; r = w/2; surround(b, m, q, dress); y0 = FLOOR
        slab(b, m, dress, s-r-.3, s+r+.3, BASE*.6, FLOOR+.004, -.02, .45, 'yz', (.8, .78, .72)); b.part(); b.poly(dress, [m@V(p) for p in ((s-r, FLOOR+.004, -.02), (s+r, FLOOR+.004, -.02), (s+r, FLOOR+.004, -th-.02), (s-r, FLOOR+.004, -th-.02))], [(0, 0), (w/2, 0), (w/2, .2), (0, .2)], [.7]*4); c.box('stone', (s, (FLOOR+BASE)/2, .2), (w+.6, FLOOR-BASE, .5), m)
        # jambs and head of the frame, no threshold
        z = -RV; slab(b, m, 'frame', s-r, s-r+.07, y0, y1, z-.08, z, 'xyY'); slab(b, m, 'frame', s+r-.07, s+r, y0, y1, z-.08, z, 'XyY'); slab(b, m, 'frame', s-r+.07, s+r-.07, y1-.07, y1, z-.08, z, 'xXY')
        if q['open']:
            for sg in (-1, 1):
                l = r-.08; mm = m@M.Translation((s+sg*(r-.07), 0, z-.075))@M.Rotation(-sg*math.radians(97), 4, 'Y'); x0, x1 = sorted((0, -sg*l)); leaf(b, mm, x0, x1, y0+.02, y1-.09, 0, q.get('mat', 'door'))
        else:
            leaf(b, m, s-r+.07, s+r-.07, y0+.01, y1-.42, z-.015, q.get('mat', 'door')); slab(b, m, 'frame', s-r+.07, s+r-.07, y1-.42, y1-.36, z-.08, z, 'xX'); sash(b, m, s-r+.07, s+r-.07, y1-.36, y1-.07, z-.01, .035, .05, 'frame', True, 0, True)
            slab(b, m, 'iron', s+r-.2, s+r-.17, 1.05, 1.17, z-.02, z+.03, 'z'); c.poly('stone', [m@V(p) for p in ((s-r, 0, z), (s+r, 0, z), (s+r, y1, z), (s-r, y1, z))])
    def plinth(b, sd, mat='stone', zo=0., top=PLINTH):
        """foundation course, 4 cm proud, reaches far below ground so slopes never show a gap"""
        odd = abs(sd.a[0]-sd.c[0]) < .01; e_ = 0 if odd else .04      # corners belong to the long sides
        gaps = sorted((q['s']-q['w']/2-.28, q['s']+q['w']/2+.28) for q in sd.holes if q['kind'] in ('door', 'gap')); x = -e_; E = sd.L+e_
        for g0, g1 in gaps+[(E, E)]:
            if g0-x > .05: slab(b, sd.m, mat, x, g0, BASE, top, 0, .04, 'yz', None)
            x = g1
    def quoins(b, w, d, h, y0=PLINTH+.012, mat='dress'):
        n = round((h-y0-.1)/.36); k = (h-y0-.1)/n
        for sx in (-1, 1):
            for sz in (-1, 1):
                for i in range(n):
                    l, e = (.5, .27) if i % 2 else (.27, .5); t = .84+.08*((i*5+sx+2*sz) % 3)/2; y = y0+(i+.5)*k; X, Z = sx*(w/2+.02), sz*(d/2+.02); b.part()
                    b.box(mat, (X-sx*l/2, y, Z-sz*e/2), (l, k-.024, e), skip=('x' if sx > 0 else 'X')+('z' if sz > 0 else 'Z'), col=(t, t*.985, t*.95))
    def roof(b, c, w, d, h, rise, mat, over=.38, side=.28, th=.13, pipes=True, ox=0., gut=True, xs=None):
        """two slabs, boarded underside, rafter tails, barge boards, ridge caps, gutters and downpipes"""
        D = d/2; sl = rise/D; e = D+over; y0 = h-sl*over; x0, x1 = (ox-w/2-side, ox+w/2+side) if xs is None else xs; hy = math.hypot(1, sl); T = G['TILE'][mat]; up = th*hy; L = x1-x0
        for s in (-1, 1):
            b.part(); o = [(x0, y0, s*e), (x1, y0, s*e), (x1, h+rise, 0), (x0, h+rise, 0)]; u = [(p[0], p[1]+up, p[2]) for p in o]; uv = [(x0/T*s, 0), (x1/T*s, 0), (x1/T*s, e*hy/T), (x0/T*s, e*hy/T)]; cc = [(.80, .80, .78)]*2+[(1, 1, 1)]*2
            f = (lambda q: q) if s > 0 else (lambda q: q[::-1]); b.poly(mat, f(u), f(uv), f(cc)); b.poly('planks', f(o)[::-1], None, [.55]*4)
            q = [(x0, y0, s*e), (x1, y0, s*e), (x1, y0+up, s*e), (x0, y0+up, s*e)]; b.poly(mat, f(q), f([(x0/T, 0), (x1/T, 0), (x1/T, .05), (x0/T, .05)]), [.5]*4)
            for X, sg in ((x0, -1), (x1, 1)):
                q = [(X, y0, s*e), (X, h+rise, 0), (X, h+rise+up, 0), (X, y0+up, s*e)]; b.poly('wood', q if s*sg < 0 else q[::-1], None, [.8]*4)
                b.part(); X2 = X-sg*.012; q = [(X+sg*.022, y0-.10, s*(e+.01)), (X+sg*.022, h+rise-.10, 0), (X+sg*.022, h+rise+up*.55, 0), (X+sg*.022, y0+up*.55, s*(e+.01))]; b.poly('wood', q if s*sg < 0 else q[::-1], None, [.95]*4); q2 = [(X-sg*.03, *p[1:]) for p in q]; b.poly('wood', q2[::-1] if s*sg < 0 else q2, None, [.6]*4)
                a, z = V(q[0]), V(q[1]); a2, z2 = V(q2[0]), V(q2[1]); b.poly('wood', [a, a2, z2, z] if s*sg > 0 else [z, z2, a2, a], None, [.5]*4); a, z, a2, z2 = V(q[3]), V(q[2]), V(q2[3]), V(q2[2]); b.poly('wood', [z, z2, a2, a] if s*sg > 0 else [a, a2, z2, z], None, [.9]*4); a, z, a2, z2 = V(q[0]), V(q[3]), V(q2[0]), V(q2[3]); b.poly('wood', [a, z, z2, a2] if s*sg > 0 else [a2, z2, z, a], None, [.7]*4)
            if c is not None: c.poly('stone', f(u)); c.poly('stone', f(o)[::-1])
            n = round((L-.5)/.95)
            for i in range(n+1):
                X = x0+.25+(L-.5)*i/n; za, zb = s*(D-.05), s*(e-.05); ya, yb = h+sl*.05, h-sl*(over-.05); b.part(); P4 = [(za, ya), (zb, yb), (zb, yb-.11), (za, ya-.11)]
                for sx in (-1, 1): q = [(X+sx*.035, y, z) for z, y in P4]; b.poly('wood', q if sx*s < 0 else q[::-1], None, [.7]*4)
                for j in (1, 2): (z_0, y_0), (z_1, y_1) = P4[j], P4[(j+1) % 4]; q = [(X-.035, y_0, z_0), (X+.035, y_0, z_0), (X+.035, y_1, z_1), (X-.035, y_1, z_1)]; b.poly('wood', q[::-1] if s > 0 else q, None, [.55]*4)
            if gut:
                b.part(); r = .065; zc, yc = s*(e+r*.8), y0+up*.45; seg = [math.pi+math.pi*i/4 for i in range(5)]; pr = [(zc+math.cos(a)*r, yc+math.sin(a)*r) for a in seg]
                for (z_0, y_0), (z_1, y_1) in zip(pr, pr[1:]):
                    q = [(x0, y_0, z_0), (x1, y_0, z_0), (x1, y_1, z_1), (x0, y_1, z_1)]; b.poly('zinc', q[::-1], None, [.9]*4); b.poly('zinc', q, None, [.6]*4)
                if pipes:
                    X = x1-side-.42 if s > 0 else x0+side+.42; b.part(); G['tube5'](b, 'zinc', (X, yc-r*.8, zc), (X, h-.42, s*(D+.075)), .04); G['tube5'](b, 'zinc', (X, h-.4, s*(D+.075)), (X, -.3, s*(D+.075)), .04)
                    for y in (.9, 2.3): b.box('zinc', (X, y, s*(D+.045)), (.12, .035, .1))
        b.part(); n = round(L/.42)
        for i in range(n):
            a, z = x0+L*i/n, x0+L*(i+1)/n-.012; y = h+rise+up; t = .82+.12*(i % 3)/2; pr = [(.17, y-.17*sl+.035), (.06, y+.045), (-.06, y+.045), (-.17, y-.17*sl+.035)]
            for (z_0, y_0), (z_1, y_1) in zip(pr, pr[1:]): b.poly(mat, [(a, y_0, z_0), (z, y_0, z_0), (z, y_1, z_1), (a, y_1, z_1)], [(a/T, .012), (z/T, .012), (z/T, .06), (a/T, .06)], [t]*4)
            for X, sg in ((a, -1), (z, 1)): q = [(X, y_, z_) for z_, y_ in pr]; b.poly(mat, q if sg < 0 else q[::-1], [(0, 0), (.05, 0), (.05, .02), (0, .02)], [t*.6]*4)
    def gable(b, c, W, D, h, rise, sg, mat, hole=True, ox=0., dress='dress', attic=None):
        """triangle above the wall with a small framed attic window"""
        m = M(((0, 0, sg, ox+sg*W), (0, 1, 0, 0), (-sg, 0, 0, 0), (0, 0, 0, 1))); sl = rise/D; hw = .32; y0, y1 = h+.55, h+1.3; b.part(); up = lambda x: h+rise-abs(x)*sl; Q = lambda pts: quad(b, m, mat, [(x, y, 0) for x, y in pts], [tuple(q*(.84+.12*min(1, (y-h)/1.2)) for q in (1, 1, .99)) for x, y in pts])
        c.poly('stone', [m@V((-D, h, 0)), m@V((D, h, 0)), m@V((0, h+rise, 0))])
        if not hole: Q([(-D, h), (D, h), (0, h+rise)]); return
        Q([(-D, h), (-hw, h), (-hw, up(hw))]); Q([(hw, h), (D, h), (hw, up(hw))]); Q([(-hw, h), (hw, h), (hw, y0), (-hw, y0)]); Q([(-hw, y1), (hw, y1), (hw, up(hw)), (0, h+rise), (-hw, up(hw))])
        th = .3
        for q in ([(-hw, y0, 0), (-hw, y0, -th), (-hw, y1, -th), (-hw, y1, 0)], [(hw, y0, -th), (hw, y0, 0), (hw, y1, 0), (hw, y1, -th)], [(-hw, y1, 0), (-hw, y1, -th), (hw, y1, -th), (hw, y1, 0)], [(-hw, y0, -th), (-hw, y0, 0), (hw, y0, 0), (hw, y0, -th)]): quad(b, m, dress, q, [.75]*4, [(p[2]/2, p[1]/2) for p in q])
        q = dict(s=0, w=hw*2, y0=y0, y1=y1, kind='win', th=th); window(b, m, q, dress)
    def chimney(b, c, x, y0, y1, z=0, mat='brick', w=.75, d=.62):
        b.part(); b.box(mat, (x, (y0+y1)/2, z), (w, y1-y0, d), skip='yY'); b.box(mat, (x, y1+.05, z), (w+.1, .12, d+.1), col=(.85, .85, .85)); b.box('dress', (x, y1+.14, z), (w+.02, .06, d+.02), skip='y', col=(.7, .7, .68)); c.box('stone', (x, (y0+y1)/2, z), (w, y1-y0, d))
        for q in (-.17, .17): b.part(); b.tube('tile', (x+q, y1+.13, z), (x+q, y1+.46, z), .10, .085, 8)
    # ------------------------------------------------------------ rooms
    def interior(b, c, w, d, th, hearth):
        W, D = w/2-th, d/2-th; b.part(); fl = [(-W-.1, FLOOR, D+.1), (W+.1, FLOOR, D+.1), (W+.1, FLOOR, -D-.1), (-W-.1, FLOOR, -D-.1)]; b.poly('planks', fl, None, [.72]*4); c.poly('stone', fl); y = 2.7
        q = [(-W-.05, y, D+.05), (W+.05, y, D+.05), (W+.05, y, -D-.05), (-W-.05, y, -D-.05)]; b.poly('planks', q[::-1], None, [.8]*4); c.box('stone', (0, y+.1, 0), (w-.5, .2, d-.5)); n = round(2*W/1.5)
        for i in range(n): b.part(); b.box('wood', (-W+(i+.5)*2*W/n, y-.11, 0), (.16, .22, 2*D+.2), skip='YzZ', col=(.8, .8, .8))
        for sz in (-1, 1): b.part(); b.box('wood', (0, y-.20, sz*(D-.06)), (2*W+.1, .1, .13), skip='xX'+('Z' if sz > 0 else 'z'), col=(.7, .7, .7))
        # hearth on the gable wall under the chimney
        X = hearth*W; s = -hearth
        for z in (-.75, .75): b.part(); b.box('stone', (X+s*.2, .75, z), (.44, 1.28, .3), skip='y', col=(.8, .8, .78))
        b.part(); b.box('wood', (X+s*.22, 1.45, 0), (.5, .16, 1.9)); b.part(); b.box('stone', (X+s*.12, 2.1, 0), (.28, 1.2, 1.5), skip='yY'); b.part(); b.poly('charred', [V((X+s*.03, FLOOR, -.6*s)), V((X+s*.03, FLOOR, .6*s)), V((X+s*.03, 1.37, .6*s)), V((X+s*.03, 1.37, -.6*s))][::-1]); c.box('stone', (X+s*.2, .8, 0), (.44, 1.5, 1.8))
        # table and bench in the back corner
        tx, tz = -hearth*(W-1.3), D-.85; b.part(); b.box('planks', (tx, .86, tz), (1.7, .06, .8)); [b.box('wood', (tx+x, (FLOOR+.83)/2, tz+z), (.08, .83-FLOOR, .08), skip='yY') for x in (-.72, .72) for z in (-.3, .3)]; b.part(); b.box('planks', (tx, .5, tz-.72), (1.6, .05, .28)); [b.box('wood', (tx+x, (FLOOR+.48)/2, tz-.72), (.06, .48-FLOOR, .24), skip='yY') for x in (-.6, .6)]; c.box('stone', (tx, .5, tz), (1.7, .8, .8))
    def house(w, d, h, rise, mo, rf, sh, open_, floors, doors, nwin, gdoor=None, chim=(-1, 1), quo=True, chm='brick', dmat='door', dress='dress'):
        b, c = B(), B(); th = .42; W, D = w/2, d/2; dw = 1.9 if open_ else 1.15; SD = []
        for si, (a, q) in enumerate([((W, -D), (-W, -D)), ((-W, -D), (-W, D)), ((-W, D), (W, D)), ((W, D), (W, -D))]):
            L = math.dist(a, q); H = []; up = 3.45
            if si in (0, 2):
                dp = [x for x, s in doors if (s < 0) == (si == 0)]
                for i in range(nwin):
                    s = (i+.5)/nwin*L; xp = (W-s) if si == 0 else (-W+s)
                    if any(abs(xp-p*w) < w/nwin*.5 for p in dp): H.append(dict(s=s, w=dw, y0=BASE, y1=2.32, kind='door', open=open_, mat=dmat))
                    else: H.append(dict(s=s, w=.95, y0=1.0, y1=2.25, kind='open' if open_ else 'win', sh=sh))
                    if floors > 1: H.append(dict(s=s, w=.9, y0=up, y1=up+1.2, kind='win', sh=sh))
            else:
                hs = (-1 if si == 1 else 1)
                if gdoor == si: H.append(dict(s=L/2, w=1.9, y0=BASE, y1=2.32, kind='door', open=True, mat=dmat))
                elif hs != chim[0] or not open_:
                    H.append(dict(s=L/2, w=.95, y0=1.0, y1=2.25, kind='open' if open_ else 'win', sh=sh))
                if floors > 1: H.append(dict(s=L/2, w=.9, y0=up, y1=up+1.2, kind='win', sh=sh))
            for q_ in H: q_['th'] = th
            sd = Side(a, q, h, th, H); SD.append(sd); wall(b, c, sd, mo, 'plaster_in', dress=dress, inner=open_); plinth(b, sd)
            for q_ in H: door(b, c, sd.m, q_, dress) if q_['kind'] == 'door' else window(b, sd.m, q_, dress)
        for s in (-1, 1): gable(b, c, W, D, h, rise, s, mo, dress=dress, hole=s not in chim)
        if open_: interior(b, c, w, d, th, chim[0])
        else: c.box('stone', (0, h/2, 0), (w-.3, h, d-.3))
        roof(b, c, w, d, h, rise, rf); [chimney(b, c, s*(W-.47), h+.2, h+rise+.95, mat=chm) for s in chim]
        if quo: quoins(b, w, d, h)
        return b, c
    def bld(name, *a, **k): b, c = house(*a, **k); check(name, b); export(name, {name: b, 'col-colonly': c})
    P['house_a'] = lambda: bld('house_a', 10, 7.6, 5.3, 3.3, 'stone', 'slate', 'shutter', False, 2, ((0, -1),), 3, chm='stone')
    P['house_b'] = lambda: bld('house_b', 8.6, 7, 3.2, 3.5, 'plaster', 'tile', 'shutter', True, 1, ((0, -1), (0, 1)), 3, chim=(1,), quo=False)
    P['house_c'] = lambda: bld('house_c', 13, 7, 5.2, 3.1, 'brick', 'slate', 'shutter_b', True, 2, ((-.2, -1), (.2, 1)), 5, gdoor=3, chim=(-1,), dmat='door_b')
    P['farmhouse'] = lambda: bld('farmhouse', 14, 8, 5.3, 3.5, 'stone', 'tile', 'shutter_b', True, 2, ((0, -1), (0, 1)), 5, chim=(-1,), chm='stone', dmat='door_b')
    # ------------------------------------------------------------ ruins
    def ruin(name, w, d, h, seed, mo):
        r = random.Random(seed); b, c = B(), B(); W, D = w/2, d/2; th = .42; f = [lambda t: 1.02-.70*t, lambda t: .30+.92*t, lambda t: 1.2-.62*t*t, lambda t: .58-.33*math.sin(t*math.pi)+.42*t]
        for i, (a, q) in enumerate([((W, -D), (-W, -D)), ((-W, -D), (-W, D)), ((-W, D), (W, D)), ((W, D), (W, -D))]):
            L = math.dist(a, q); H = [[dict(s=L*.24, w=.95, y0=1., y1=2.2, kind='open'), dict(s=L*.68, w=2.1, y0=BASE, y1=2.3, kind='gap')], [dict(s=L*.66, w=.95, y0=1., y1=2.2, kind='open')], [dict(s=L*.22, w=.95, y0=1., y1=2.2, kind='open'), dict(s=L*.68, w=2.0, y0=BASE, y1=2.3, kind='gap')], [dict(s=L*.45, w=2.2, y0=BASE, y1=2.3, kind='gap')]][i]
            cols = [0]; 
            while cols[-1] < L-.75: cols.append(cols[-1]+r.uniform(.32, .62))
            R = [r.uniform(-.10, .07) for _ in range(99)]; idx = lambda s, C=cols: sum(1 for x in C if x <= s); tops = lambda s, F=f[i], L=L, R=R: max(.62, round(h*(F(min(1, max(0, s/L)))+R[idx(s)])/.12)*.12)
            sd = Side(a, q, h*1.35, th, H); wall(b, c, sd, mo, 'plaster_in', tops=tops, cols=cols); plinth(b, sd)
            for q_ in H:
                q_['th'] = th
                if min(tops(q_['s']-q_['w']/2-.1), tops(q_['s']+q_['w']/2+.1), tops(q_['s'])) > q_['y1']+.3: surround(b, sd.m, q_); 
        b.part(); fl = [(-W+.3, FLOOR, D-.3), (W-.3, FLOOR, D-.3), (W-.3, FLOOR, -D+.3), (-W+.3, FLOOR, -D+.3)]; b.poly('cobble', fl, None, [(.62, .58, .52)]*4); c.poly('stone', fl)
        for z, s in ((-D, 1), (D, -1)): pass
        for (cx, cz, n, R0) in ((W*.55, -D*.55, 26, 1.3), (-W*.45, D*.42, 22, 1.2), (W+.5, D*.2, 14, .9)):
            b.part(); k = 9; top = FLOOR+.42 if abs(cx) < W else .34; ring = [V((cx+math.cos(2*math.pi*i/k)*R0*r.uniform(.85, 1.15), (FLOOR-.03 if abs(cx) < W else -.12), cz-math.sin(2*math.pi*i/k)*R0*r.uniform(.85, 1.15))) for i in range(k)]; ap = V((cx+.1, top, cz))
            for i in range(k): b.poly('dirt', [ring[i], ring[(i+1) % k], ap], None, [(.62, .58, .54)]*2+[(.8, .76, .72)])
            for i in range(n):
                a = r.uniform(0, 6.28); q = r.random()*R0; s = r.uniform(.12, .42); y = (FLOOR if abs(cx) < W else 0)+max(0, (top-FLOOR)*(1-q/R0)); t = r.uniform(.7, 1); b.box(mo if i % 5 else 'dress', (0, 0, 0), (s, s*.55, s*.7), mt((cx+math.cos(a)*q, y+s*.12, cz+math.sin(a)*q), r.uniform(0, 6), r.uniform(-.35, .35), r.uniform(-.35, .35)), col=(t, t*.98, t*.94))
            if abs(cx) < W: c.box('stone', (cx, FLOOR+.12, cz), (1.5, .24, 1.5))
        # charred joists: each rests in a wall pocket and on the floor or the far wall
        for p0, p1 in (((-W+.2, h*.86, D*.35), (W*.30, FLOOR+.05, D*.05)), ((-W+.2, h*.72, -D*.1), (W*.1, FLOOR+.05, -D*.45)), ((-W*.55, h*.9, D-.2), (-W*.1, FLOOR+.05, -D*.05)), ((W*.05, h*.74, D-.2), (W*.42, FLOOR+.05, D*.05))):
            a, q = V(p0), V(p1); m = (q-a).to_track_quat('Z', 'Y').to_matrix().to_4x4(); m.translation = (a+q)/2; b.part(); b.box('charred', (0, 0, 0), (.17, .2, (q-a).length), m)
        check(name, b); export(name, {name: b, 'col-colonly': c})
    P['ruin_a'] = lambda: ruin('ruin_a', 9.4, 7.4, 4.6, 4, 'stone'); P['ruin_b'] = lambda: ruin('ruin_b', 8.2, 6.6, 4.1, 11, 'brick')
    # ------------------------------------------------------------ church
    def church():
        b, c = B(), B(); w, d, h, rise, th = 18.6, 9.4, 6.2, 4.7, .6; W, D = w/2, d/2; ox = 3.4
        for i, (a, q) in enumerate([((W+ox, -D), (-W+ox, -D)), ((-W+ox, -D), (-W+ox, D)), ((-W+ox, D), (W+ox, D)), ((W+ox, D), (W+ox, -D))]):
            L = math.dist(a, q); H = []
            if i in (0, 2):
                for k in range(5):
                    s = (k+.5)/5*L; dr = k == (3 if i == 0 else 1); H.append(dict(s=s, w=2.1, y0=BASE, y1=3.0, kind='door', open=True, mat='door_b', arch=False) if dr else dict(s=s, w=1.15, y0=1.9, y1=5.0, kind='win', arch=True))
            if i == 3: H = [dict(s=L/2, w=1.9, y0=2.0, y1=5.7, kind='win', arch=True)]
            for q_ in H: q_['th'] = th
            sd = Side(a, q, h, th, H); wall(b, c, sd, 'stone', 'plaster_in'); plinth(b, sd, top=.5)
            for q_ in H: door(b, c, sd.m, q_) if q_['kind'] == 'door' else window(b, sd.m, q_)
            if i in (0, 2):
                for k in range(6):
                    s = min(L-.55, max(.55, k/5*L)); m = sd.m; b.part()
                    for y0, y1, z in ((BASE, 2.6, .85), (2.6, 4.5, .55)):
                        b.box('stone', (s, (y0+y1)/2, z/2-.02), (.62, y1-y0, z+.04), m, skip='yYz', col=(.82, .81, .77)); q_ = [(s-.35, y1, z+.05), (s+.35, y1, z+.05), (s+.35, y1+.42, -.02), (s-.35, y1+.42, -.02)]
                        b.poly('dress', [m@V(p) for p in q_], None, [.85]*4); b.poly('dress', [m@V(p) for p in ((s-.35, y1, -.02), (s-.35, y1, z+.05), (s-.35, y1+.42, -.02))], None, [.7]*3); b.poly('dress', [m@V(p) for p in ((s+.35, y1, z+.05), (s+.35, y1, -.02), (s+.35, y1+.42, -.02))], None, [.7]*3); b.poly('dress', [m@V(p) for p in ((s-.35, y1, -.02), (s+.35, y1, -.02), (s+.35, y1, z+.05), (s-.35, y1, z+.05))], None, [.5]*4)
                    c.box('stone', (s, 1.8, .4), (.62, 5.4, .84), m)
        gable(b, c, W, D, h, rise, 1, 'stone', ox=ox, hole=False); b.part(); xi = ox+W-th; b.poly('plaster_in', [V((xi, h, -D+.1)), V((xi, h, D-.1)), V((xi, h+rise-.05, 0))]); b.part(); xi = ox-W+.45; b.poly('plaster_in', [V((xi, h, D-.1)), V((xi, h, -D+.1)), V((xi, h+rise-.05, 0))]); b.part(); quad(b, M(), 'plaster_in', [(0, 0, 0)]*3) if False else None; fl = [(ox-W+.4, FLOOR, D-.4), (ox+W-.4, FLOOR, D-.4), (ox+W-.4, FLOOR, -D+.4), (ox-W+.4, FLOOR, -D+.4)]; b.part(); b.poly('cobble', fl, None, [.75]*4); c.poly('stone', fl)
        roof(b, c, w, d, h, rise, 'slate', xs=(ox-W+.4, ox+W+.3), pipes=False)
        for k in range(5):       # open roof trusses
            X = ox-W+2.6+k*3.6; b.part(); b.box('wood', (X, h-.12, 0), (.22, .26, d-.9), skip='zZ'); b.part(); b.box('wood', (X, h+rise*.45, 0), (.2, rise*.98, .2), skip='yY')
        for k in range(4):
            for s in (-1, 1): X = ox+.6+k*1.7; b.part(); b.box('wood', (X, FLOOR+.24, s*2.35), (.42, .06, 2.7)); b.box('wood', (X+.2, FLOOR+.5, s*2.35), (.05, .92, 2.66), skip='y'); [b.box('wood', (X-.01, FLOOR+.1, s*2.35+z), (.36, .2, .06), skip='yY') for z in (-1.27, 1.27)]; c.box('stone', (X+.05, .55, s*2.35), (.5, .86, 2.7))
        b.part(); b.box('dress', (ox+W-1.6, FLOOR+.45, 0), (.9, .95, 2.2), skip='y'); c.box('stone', (ox+W-1.6, FLOOR+.45, 0), (.9, .95, 2.2))
        t = 3.1; X = ox-W-t+.35; H = 14.2; T_ = [((X+t, -t), (X-t, -t)), ((X-t, -t), (X-t, t)), ((X-t, t), (X+t, t)), ((X+t, t), (X+t, -t))]
        for i, (a, q) in enumerate(T_):
            bf = [dict(s=t+e, w=.95, y0=10.9, y1=13.3, kind='gap2', arch=True, th=.5) for e in (-.95, .95)]; H_ = bf+([dict(s=t, w=.8, y0=6.4, y1=8.0, kind='win', arch=True, th=.5)] if i != 3 else []); sd = Side(a, q, H, .5, H_)
            wall(b, c, sd, 'stone', 'stone', inner=False); plinth(b, sd, top=.5)
            for q_ in H_:
                if q_['kind'] == 'win': window(b, sd.m, q_); continue
                surround(b, sd.m, q_); s, r = q_['s'], q_['w']/2; slab(b, sd.m, 'dress', s-r-.12, s+r+.12, 10.78, 10.92, 0, .085, 'z')
                for k in range(7): b.part(); y = 11.0+k*.29; b.box('wood', (0, 0, 0), (r*2*(.99 if y < 12.75 else .8 if y < 13 else .5), .03, .2), sd.m@M.Translation((s, y, -.2))@M.Rotation(.6, 4, 'X'))
                b.part(); quad(b, sd.m, 'charred', [(s-r, 10.9, -.42), (s+r, 10.9, -.42), (s+r, 13.3, -.42), (s-r, 13.3, -.42)])
            for y in (5.4, 9.9): e_ = .07*(1-i % 2); slab(b, sd.m, 'dress', -e_, 2*t+e_, y, y+.2, 0, .07, 'z', (.9, .89, .85))
            slab(b, sd.m, 'dress', -2*e_, 2*t+2*e_, H-.05, H+.215, 0, .14, 'z', (.9, .89, .85))
        qb = B(); quoins(qb, 2*t, 2*t, H-.1, .52); b.absorb(qb, mt((X, 0, 0))); qb = B(); quoins(qb, w, d, h, .52); b.absorb(qb, mt((ox, 0, 0)))
        b.part(); e = t+.32; ap = V((X, H+8.6, 0)); y = H+.2
        for i in range(4):
            m = mt((X, 0, 0), i*math.pi/2); lo = [V((-e, y, e)), V((e, y, e))]; mid = [V((-e*.62, y+1.7, e*.62)), V((e*.62, y+1.7, e*.62))]; b.poly('slate', [m@lo[0], m@lo[1], m@mid[1], m@mid[0]], [(-1.1, 0), (1.1, 0), (.68, .75), (-.68, .75)], [(.8, .8, .8)]*2+[(1, 1, 1)]*2); b.poly('slate', [m@mid[0], m@mid[1], ap], [(-.68, .75), (.68, .75), (0, 3.2)]); b.poly('planks', [m@V((-e, y, e)), m@V((-t, y, t)), m@V((t, y, t)), m@V((e, y, e))], None, [.5]*4); c.poly('stone', [m@lo[0], m@lo[1], ap])
        b.part(); b.box('iron', (X, H+9.1, 0), (.07, 1.5, .07)); b.box('iron', (X, H+9.35, 0), (.055, .06, .7)); check('church', b); export('church', {'church': b, 'col-colonly': c})
    P['church'] = church
    # ------------------------------------------------------------ barn
    def barn():
        b, c = B(), B(); w, d, h, rise = 14, 8.6, 4.1, 3.5; W, D = w/2, d/2; SB = 1.0
        for i, (a, q) in enumerate([((W, -D), (-W, -D)), ((-W, -D), (-W, D)), ((-W, D), (W, D)), ((W, D), (W, -D))]):
            L = math.dist(a, q); big = [dict(s=L/2, w=3.4, y0=BASE, y1=SB, kind='gap', th=.4)] if i in (0, 2) else []; sd = Side(a, q, SB, .4, big); wall(b, c, sd, 'stone', 'stone', cap=True); plinth(b, sd, top=.3)
            top = [dict(s=L/2, w=3.4, y0=SB-.5, y1=3.4, kind='gap', th=.12, norv=True)] if big else [dict(s=L*.5, w=.9, y0=2.0, y1=2.9, kind='open', th=.12, norv=True)]; sd2 = Side(a, q, h, .12, top); wall(b, c, sd2, 'planks', 'planks', base=SB, zo=-.14, dress='wood', ground=False); m = sd.m
            for q_ in ((0, L/2-1.7), (L/2+1.7, L)) if big else ((0, L),):
                slab(b, m, 'wood', q_[0]+.005+(0 if big else .32), q_[1]-.005-(0 if big else .32), SB-.02, SB+.16, -.3, -.07, 'yz', (.9,)*3)
                k = 3 if big else 4
                for j in range(k):
                    x = q_[0]+.11+(q_[1]-q_[0]-.22)*j/(k-1); slab(b, m, 'wood', x-.1, x+.1, SB+.16, h-.2, -.16, -.06, 'yYz', (.85,)*3)
                slab(b, m, 'wood', q_[0]+.005+(0 if big else .2), q_[1]-.005-(0 if big else .2), h-.2, h, -.16, -.05, 'z', (.9,)*3)
            if big:
                slab(b, m, 'wood', L/2-1.95, L/2+1.95, 3.4, 3.66, -.3, -.02, '', (.9,)*3); slab(b, m, 'iron', L/2-3.9, L/2+3.9, 3.70, 3.76, -.06, .03, '')
                for s in (-1, 1): slab(b, m, 'wood', *sorted((L/2+s*1.68, L/2+s*1.9)), .1, 3.4, -.3, -.02, 'yY', (.9,)*3)
                for s in (-1, 1):      # sliding doors, ledged and braced, hung from the rail
                    x0, x1 = sorted((L/2+s*1.98, L/2+s*3.78)); y0, y1 = .16, 3.62; slab(b, m, 'door_b', x0, x1, y0, y1, .05, .09, '')
                    for X in (x0+.004, x1-.144): slab(b, m, 'door_b', X, X+.14, y0+.004, y1-.004, .088, .115, 'z', (.86,)*3)
                    for y in (y0+.004, 1.8, y1-.164): slab(b, m, 'door_b', x0+.14, x1-.14, y, y+.16, .088, .115, 'zxX', (.86,)*3)
                    for y0_, y1_ in ((y0+.16, 1.8), (1.96, y1-.16)):
                        q_ = [(x0+.14, y0_, .11), (x0+.30, y0_, .11), (x1-.14, y1_, .11), (x1-.30, y1_, .11)]; q_ = q_ if s > 0 else [(x0+x1-p[0], p[1], p[2]) for p in q_][::-1]; b.part(); quad(b, m, 'door_b', q_, [.8]*4)
                    for X in (x0+.3, x1-.3): slab(b, m, 'iron', X-.03, X+.03, y1-.02, 3.74, .02, .07, '')
            else: window_b = top[0]; sash(b, m@M.Translation((0, 0, -.14)), window_b['s']-.45, window_b['s']+.45, 2.0, 2.9, -.02, .06, .08, 'wood', True, 0); slab(b, m, 'wood', window_b['s']-.55, window_b['s']+.55, 2.905, 3.02, -.15, -.07, 'z'); slab(b, m, 'wood', window_b['s']-.55, window_b['s']+.55, 1.9, 2.0, -.15, -.05, 'z')
        for s in (-1, 1):
            m = M(((0, 0, s, s*(W-.14)), (0, 1, 0, 0), (-s, 0, 0, 0), (0, 0, 0, 1))); b.part(); g = [(-D+.14, h-.0, 0), (D-.14, h, 0), (0, h+rise*(1-.14/D)-.02, 0)]; quad(b, m, 'planks', g); quad(b, m, 'planks', [(x, y, -.08) for x, y, z in g][::-1], [.7]*3); c.poly('stone', [m@V(p) for p in g]); slab(b, m, 'wood', -D+.2, D-.2, h, h+.18, 0, .07, 'z', (.85,)*3)
            for x in (-1.6, 1.6): slab(b, m, 'wood', x-.08, x+.08, h+.18, h+rise-abs(x)*rise/D-.2, 0, .06, 'zy', (.85,)*3)
        fl = [(-W+.3, .08, D-.3), (W-.3, .08, D-.3), (W-.3, .08, -D+.3), (-W+.3, .08, -D+.3)]; b.part(); b.poly('dirt', fl, None, [.7]*4); c.poly('stone', fl)
        for z in (-1, 1): b.part(); f2 = [(-1.7, .079, z*(D-.3)), (1.7, .079, z*(D-.3)), (1.7, -.2, z*(D+1.2)), (-1.7, -.2, z*(D+1.2))]; f2 = f2[::-1] if z > 0 else f2; b.poly('dirt', f2, None, [.8]*4); c.poly('stone', f2)
        for k in range(4): X = -W+1.9+k*3.4; b.part(); b.box('wood', (X, h-.12, 0), (.2, .24, d-.45), skip='zZ'); b.part(); b.box('wood', (X, h+rise*.47, 0), (.18, rise*.98, .18), skip='yY')
        for x, y, z in ((-5.5, .5, 2.7), (-5.5, .5, 1.5), (-5.45, 1.36, 2.1), (5.5, .5, -2.6), (4.1, .5, -2.65), (5.2, .5, 2.6)): b.part(); b.box('straw', (x, y, z), (1.3, .86, 1.05)); [b.box('wood', (x+q, y, z), (.025, .88, 1.07)) for q in (-.35, .35)]; c.box('stone', (x, y, z), (1.3, .86, 1.05))
        roof(b, c, w, d, h, rise, 'tile', over=.5, side=.4); check('barn', b, grounded=('straw',)); export('barn', {'barn': b, 'col-colonly': c})
    P['barn'] = barn
    # ------------------------------------------------------------ mill
    def mill():
        b, c = B(), B(); n = 12; ring = lambda r, y: [V((math.cos(2*math.pi*(i+.5)/n)*r, y, -math.sin(2*math.pi*(i+.5)/n)*r)) for i in range(n+1)]; R = lambda y: 3.75-.088*y; lv = [BASE, 0, .55, 1.3, 4.5, 9.3]; b.part(); U = 2*math.pi*3.3/n/2.5; ap = R(0)*math.cos(math.pi/n)
        for y0, y1 in zip(lv, lv[1:]):
            a, q = ring(R(y0), y0), ring(R(y1), y1)
            for i in range(n):
                nn = [V((p.x, .35, p.z)).normalized() for p in (a[i], a[i+1], q[i+1], q[i])]; f = [a[i], a[i+1], q[i+1], q[i]]; b.poly('stone', f, [(i*U, y0/2.5), ((i+1)*U, y0/2.5), ((i+1)*U, y1/2.5), (i*U, y1/2.5)], [grime(p.y, i) for p in f], nn); c.poly('stone', f)
        def facet(k, y):       # frame on the plane of facet k: x along, y up the slope, z out
            an = k*2*math.pi/n; o = V((math.cos(an), 0, -math.sin(an))); x = V((0, 1, 0)).cross(o); tilt = .088*math.cos(math.pi/n); yv = (V((0, 1, 0))-o*tilt).normalized(); z = x.cross(yv); p = o*(R(y)*math.cos(math.pi/n))+V((0, y, 0)); return M(((x.x, yv.x, z.x, p.x), (x.y, yv.y, z.y, p.y), (x.z, yv.z, z.z, p.z), (0, 0, 0, 1)))
        for y0, y1, ex, mat in ((9.28, 9.55, .16, 'dress'),):
            b.part(); r0 = R(9.3)+ex; a, q, a0 = ring(r0, y0), ring(r0, y1), ring(R(9.3)-.1, y0)
            for i in range(n): b.poly(mat, [a[i], a[i+1], q[i+1], q[i]], None, [.9]*4); b.poly(mat, [a0[i], a0[i+1], a[i+1], a[i]], None, [.6]*4)
        b.part(); q, t = ring(R(9.3)+.34, 9.5), V((0, 13.0, 0)); q0 = ring(R(9.3), 9.5); lip = ring(R(9.3)+.34, 9.6)
        for i in range(n): b.poly('slate', [lip[i], lip[i+1], t], [(i*.62, 0), (i*.62+.62, 0), (i*.62+.31, 1.6)], [.82, .82, 1]); b.poly('slate', [q[i], q[i+1], lip[i+1], lip[i]], None, [.6]*4); b.poly('planks', [q0[i], q0[i+1], q[i+1], q[i]], None, [.5]*4); c.poly('stone', [q[i], q[i+1], t])
        G['tube5'](b, 'iron', (0, 12.85, 0), (0, 13.6, 0), .05)
        def framed(k, y, w, h, isdoor=False):
            m = facet(k, y); b.part(); g = .16; pr = .12
            for x0, x1, y0, y1 in ((-w/2-g, -w/2, 0, h), (w/2, w/2+g, 0, h), (-w/2-g-.05, w/2+g+.05, h, h+.22))+(((-w/2-g-.08, w/2+g+.08, -.13, 0),) if not isdoor else ()): slab(b, m, 'dress', x0, x1, y0, y1, -.15, pr if y0 >= 0 else pr+.07, 'z', (.92, .91, .87))
            if isdoor: leaf(b, m, -w/2, w/2, .0, h, .055, 'door'); slab(b, m, 'dress', -w/2-.4, w/2+.4, -1.2, .0, -.2, .7, 'zy', (.8, .79, .75))
            else: slab(b, m, 'dress', -w/2, w/2, 0, .03, -.05, .1, 'xXzy', (.8,)*3); sash(b, m, -w/2, w/2, .03, h, .07, .05, .05, 'frame', True, 0); sash(b, m, -w/2+.05, 0, .08, h-.05, .06, .035, .035, 'frame', False, 1, True); sash(b, m, 0, w/2-.05, .08, h-.05, .06, .035, .035, 'frame', False, 1, True)
        framed(3, .14, 1.15, 2.15, True); framed(3, 5.0, .75, 1.05); framed(0, 3.2, .75, 1.05); framed(6, 4.4, .75, 1.05); framed(9, 6.4, .75, 1.05); framed(1, 7.0, .7, .95); framed(8, 1.6, .75, 1.05)
        b.part(); b.tube('wood', (0, 10.15, -1.2), (0, 10.15, -4.55), .2, .18, 10); b.part(); b.box('wood', (0, 10.15, -3.05), (.8, .8, .5))      # windshaft through the cap
        for i in range(4):
            m = M.Translation((0, 10.15, -4.35+.03*(i % 2)))@M.Rotation(i*math.pi/2+.42, 4, 'Z'); b.part(); b.box('wood', (0, 3.4, 0), (.16, 6.8, .14), m); 
            for k in range(12): b.box('wood', (.58, 1.3+k*.46, -.02), (1.18, .045, .04), m)
            for x in (.62, 1.16): b.box('wood', (x, 3.83, .015), (.045, 5.2, .035), m)
            f = [(.08, 1.3, .036), (1.13, 1.3, .036), (1.13, 4.52, .036), (.08, 4.52, .036)]; b.part(); quad(b, m, 'canvas', f, [.85]*4); quad(b, m, 'canvas', [(x, y, .034) for x, y, z in f][::-1], [.85]*4)
        check('mill', b); export('mill', {'mill': b, 'col-colonly': c})
    P['mill'] = mill
    # ------------------------------------------------------------ proof
    def check(name, b, grounded=()):
        """no floating parts, no coplanar overlaps of same-facing polygons"""
        import numpy as np
        n = len(b.f); tri = []; pl = {}
        for i, f in enumerate(b.f):
            p = [b.v[k] for k in f]; nn = V((0, 0, 0))
            for j in range(1, len(p)-1): nn += (p[j]-p[0]).cross(p[j+1]-p[0])
            if nn.length < 1e-7: continue
            ar = nn.length/2; nn.normalize(); dist = nn.dot(p[0]); pl.setdefault((round(nn.x, 2), round(nn.y, 2), round(nn.z, 2)), []).append((dist, i, nn, p, ar))
        def clip(P_, Q_, nn):
            out = [V(p) for p in P_]
            for j in range(len(Q_)):
                a, e = Q_[j], Q_[(j+1) % len(Q_)]; o = nn.cross(e-a); inp = out; out = []
                for k in range(len(inp)):
                    s, t = inp[k-1], inp[k]; ds, dt = o.dot(s-a), o.dot(t-a)
                    if (ds >= 0) != (dt >= 0): out.append(s+(t-s)*(ds/(ds-dt)))
                    if dt >= 0: out.append(t)
                if len(out) < 3: return 0
            return sum((out[j]-out[0]).cross(out[j+1]-out[0]).length for j in range(1, len(out)-1))/2
        bad = {}
        for L in pl.values():
            L.sort(key=lambda x: x[0])
            for i in range(len(L)):
                for j in range(i+1, len(L)):
                    if L[j][0]-L[i][0] > .003: break
                    A, Q = L[i][3], L[j][3]
                    if any(max(p[k] for p in A) < min(p[k] for p in Q)+.001 or max(p[k] for p in Q) < min(p[k] for p in A)+.001 for k in range(3) if abs(L[i][2][k]) < .9): continue
                    ov = clip(A, Q, L[i][2])
                    if ov > .0008: key = (b.mats[b.m[L[i][1]]], b.mats[b.m[L[j][1]]], tuple(round(x, 1) for x in L[i][2])); e = bad.setdefault(key, [0, 0, None]); e[0] += 1; e[1] += ov; e[2] = tuple(round(x, 2) for x in sum(A, V((0, 0, 0)))/len(A))
        lo, hi = {}, {}
        for i, f in enumerate(b.f):
            p = b.pid[i]
            for k in f:
                v = b.v[k]
                if p not in lo: lo[p], hi[p] = list(v), list(v)
                else: lo[p] = [min(a, e) for a, e in zip(lo[p], v)]; hi[p] = [max(a, e) for a, e in zip(hi[p], v)]
        ids = list(lo); A = np.array([lo[i] for i in ids])-.004; Z = np.array([hi[i] for i in ids])+.004; seen = np.zeros(len(ids), bool); st = [int(np.argmax((Z-A).prod(1)))]; st += [i for i in range(len(ids)) if A[i][1] < .13]; seen[st] = True
        while st: i = st.pop(); t = ((A <= Z[i]) & (Z >= A[i])).all(1) & ~seen; seen |= t; st += list(np.nonzero(t)[0])
        fl = [(tuple(np.round(A[i], 2)), tuple(np.round(Z[i], 2))) for i in np.nonzero(~seen)[0]]
        print('CHECK', name, 'parts', len(ids), 'floating', len(fl), fl[:4], 'overlaps', sum(e[0] for e in bad.values()))
        for k, e in sorted(bad.items(), key=lambda x: -x[1][1])[:12]: print('   overlap', k, e[0], 'area', round(e[1], 3), 'at', e[2])
