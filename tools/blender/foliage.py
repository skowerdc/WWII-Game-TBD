"""Trees, bushes and hedges for build_props.py. Leaf cards point every way, their shading normals come from the crown shape, so crowns
read as soft volumes. Atlas: broad (top left), hedge (top right), light (bottom left), bark and closed leaf wall (bottom right)."""
import math, random
from mathutils import Vector as V, Matrix as M
def register(G):
    B, mt, export, P, cbox, ccyl = G['B'], G['mt'], G['export'], G['P'], G['cbox'], G['ccyl']; AT = {'broad': (0, .5), 'hedge': (.5, .5), 'light': (0, 0)}; pi = math.pi
    def rnd(r): return V((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized()
    def card(b, kind, p, n, s, r, sn, tone):
        n = n.normalized(); u = n.orthogonal().normalized(); a = r.uniform(0, 2*pi); w = n.cross(u); u, w = u*math.cos(a)+w*math.sin(a), w*math.cos(a)-u*math.sin(a); U0, V0 = AT[kind]; e = .006; f = r.random() < .5
        q = [p-u*s-w*s, p+u*s-w*s, p+u*s+w*s, p-u*s+w*s]; uv = [(U0+e, V0+e), (U0+.5-e, V0+e), (U0+.5-e, V0+.5-e), (U0+e, V0+.5-e)]; uv = [uv[1], uv[0], uv[3], uv[2]] if f else uv
        b.poly('foliage', q, uv, [tone]*4, [sn(x) for x in q])
    def wood(b, pts, seg=7):
        L = 0
        for (a, r0), (c, r1) in zip(pts, pts[1:]):
            l = (V(c)-V(a)).length; b.tube('foliage', a, c, r0, r1, seg, caps=False, uvrect=(.505, .02+(L*.13) % .2, .24, min(.25, l*.13))); L += l
    def tree(name, kind, crown, seed, cards, size, r0, fork, conv_h):
        objs = {}; ys = [c[1]-c[3] for c in crown]; y0, y1 = min(ys), max(c[1]+c[3] for c in crown); C = V((sum(c[0]*c[3] for c in crown)/sum(c[3] for c in crown), y0*.65+y1*.35, sum(c[2]*c[3] for c in crown)/sum(c[3] for c in crown))); A = sum(c[3]**2 for c in crown)
        for lod in (0, 1):
            r = random.Random(seed); b = B(); lean = V((.12, 0, .07)); f = V((0, fork, 0))+lean
            for k in range(5 if lod == 0 else 0): a = k*2*pi/5+.4; wood(b, [((math.cos(a)*r0*2.1, -.35, math.sin(a)*r0*2.1), r0*.35), ((math.cos(a)*r0*.55, .35, math.sin(a)*r0*.55), r0*.45)], 4)
            wood(b, [((0, -.4, 0), r0*1.35), ((.01, .35, 0), r0), ((lean.x*.5, fork*.55, lean.z*.4), r0*.82), (f, r0*.68)], 8 if lod == 0 else 5)
            for i, (x, y, z, q) in enumerate(crown if lod == 0 else crown[:3]): wood(b, [(f-V((0, .15+.12*(i % 3), 0)), r0*.5), ((x*.45, (fork+y-q*.3)/2+.2, z*.45), r0*.32), ((x*.85, y, z*.85), r0*.08)], 5)
            n = cards if lod == 0 else round(cards*.36); s0 = size if lod == 0 else size*1.42
            for x, y, z, q in crown:
                c = V((x, y, z)); m = max(4, round(n*q*q/A)); sn = lambda p, c=c, q=q: ((p-C).normalized()*.65+(p-c)/q*.55+V((0, .12, 0))).normalized()
                for i in range(m):
                    t = (i+.5)/m; py = 1-2*t*.92; a = i*2.39996+r.uniform(-.5, .5); h = math.sqrt(max(0, 1-py*py)); d = V((h*math.cos(a), py*.9, h*math.sin(a))); core = i % 6 == 5; p = c+d*q*(r.uniform(.15, .4) if core else r.uniform(.62, .98)); hh = min(1, max(0, (p.y-y0)/(y1-y0))); out = min(1, (p-C).length/((y1-y0)*.55))
                    card(b, kind, p, d*.55+rnd(r)*.75, s0*r.uniform(.72, 1.22)*(1.15 if core else 1), r, sn, (.56+.44*hh)*(.62+.38*out)*r.uniform(.88, 1.12)*(.7 if core else 1))
            objs['LOD%d' % lod] = b
        objs['c-convcolonly'] = ccyl((0, 0, 0), r0*1.05, conv_h); export(name, objs)
    P['tree_a'] = lambda: tree('tree_a', 'broad', [(0.2, 7.6, 0, 2.1), (2.0, 5.9, .8, 1.75), (-1.9, 6.2, 1.1, 1.7), (.5, 5.7, -2.0, 1.7), (-.4, 5.3, 2.1, 1.45), (-1.5, 7.2, -1.2, 1.45), (1.4, 7.5, 1.3, 1.3), (-2.6, 4.9, -.6, 1.05)], 1, 215, .82, .27, 3.2, 3.5)
    P['tree_b'] = lambda: tree('tree_b', 'hedge', [(.1, 9.6, 0, 1.35), (.6, 8.0, .5, 1.6), (-.7, 7.5, -.5, 1.6), (.3, 5.8, -1.1, 1.65), (-.6, 5.5, 1.1, 1.65), (1.3, 5.2, .1, 1.25), (-1.3, 4.5, -.4, 1.05)], 2, 210, .78, .23, 2.8, 3.5)
    P['tree_c'] = lambda: tree('tree_c', 'light', [(.1, 3.7, 0, 1.15), (1.0, 3.0, .4, .95), (-.9, 3.1, .5, .95), (.1, 2.9, -1.0, .95), (-.4, 2.6, .9, .7)], 3, 95, .56, .13, 1.7, 2.2)
    def bush(name, kind, blobs, seed, cards, size):
        objs = {}; A = sum(q*q for *_, q in blobs)
        for lod in (0, 1):
            r = random.Random(seed); b = B(); n = cards if lod == 0 else round(cards*.4); s0 = size*(1 if lod == 0 else 1.4)
            for k in range(6 if lod == 0 else 2): a = k*1.05; wood(b, [((math.cos(a)*.12, -.2, math.sin(a)*.12), .028), ((math.cos(a)*.5, .75, math.sin(a)*.5), .012)], 3)
            for x, y, z, q in blobs:
                c = V((x, y, z)); m = max(3, round(n*q*q/A)); sn = lambda p: ((p-V((0, .0, 0))).normalized()+V((0, .2, 0))).normalized()
                for i in range(m): t = (i+.5)/m; py = 1-t*1.35; a = i*2.4+r.uniform(-.4, .4); h = math.sqrt(max(0, 1-py*py)); d = V((h*math.cos(a), py, h*math.sin(a))); p = c+d*q*r.uniform(.35, .95); p.y = max(p.y, .12); card(b, kind, p, d*.6+rnd(r)*.7, s0*r.uniform(.75, 1.2), r, sn, (.55+.45*min(1, p.y/1.2))*r.uniform(.88, 1.1))
            objs['LOD%d' % lod] = b
        export(name, objs)
    P['bush_a'] = lambda: bush('bush_a', 'hedge', [(0, .6, 0, .85), (.75, .45, .3, .6), (-.6, .45, -.35, .65)], 4, 44, .46)
    P['bush_b'] = lambda: bush('bush_b', 'light', [(0, .65, 0, .75), (-.5, .42, .4, .55)], 5, 36, .44)
    def hedge():
        """2.6 m pieces that overlap; the body is closed and rounded at both ends, narrow at the foot so stems and bank show"""
        objs = {}; pr = [(-.34, -.22), (-.50, .22), (-.66, .75), (-.62, 1.30), (-.36, 1.74), (.04, 1.88), (.42, 1.70), (.66, 1.22), (.64, .70), (.48, .22), (.34, -.22)]; rx = [(-1.78, .12), (-1.66, .55), (-1.32, .88), (-.55, 1.03), (.5, .97), (1.32, .90), (1.66, .55), (1.78, .12)]
        for lod in (0, 1):
            r = random.Random(9); b = B(); cy = .75; b.part(); R = [[V((x, cy+(y-cy)*(k if y > cy else .55+.45*k), z*k+.05*math.sin(x*2.1+y))) for z, y in pr] for x, k in rx]; N = lambda p: V((max(0, abs(p.x)-1.0)*2.2*(1 if p.x > 0 else -1), (p.y-.75)*.9+.15, p.z*1.4)).normalized(); tn = lambda p: .36+.46*min(1, max(0, (p.y+.1)/1.8)); T = lambda p, q: (.757+.236*((p.x*.42+q*.03) % 1), .01+.48*min(1, max(0, (p.y+.3)/2.4)))
            for i in range(len(rx)-1):
                u0, u1 = [.757+.236*((R[j][0].x+1.8)/3.6) for j in (i, i+1)]
                for j in range(len(pr)-1):
                    f = [R[i][j], R[i][j+1], R[i+1][j+1], R[i+1][j]]; v0, v1 = [.01+.475*k/(len(pr)-1) for k in (j, j+1)]; f = f[::-1]; b.poly('foliage', f, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)][::-1], [tn(p) for p in f], [N(p) for p in f])
            for e, s in ((0, 1), (-1, -1)): f = R[e][::-1] if s > 0 else R[e]; b.poly('foliage', f, [(.80+p.z*.2, .1+p.y*.1) for p in f], [.5]*len(f), [N(p) for p in f])
            if lod == 0:
                for k in range(9): x = -1.5+k*.375+r.uniform(-.1, .1); z = r.uniform(-.3, .3); wood(b, [((x, -.3, z*1.5), .035), ((x+r.uniform(-.15, .15), .45, z*1.7), .02)], 4)
            n = 64 if lod == 0 else 20
            for i in range(n):
                x = -1.62+3.24*(i+.5)/n+r.uniform(-.12, .12); k = 1 if abs(x) < 1.2 else max(.35, 1-(abs(x)-1.2)*1.35); t = r.uniform(-.12*pi, 1.12*pi); d = V((max(0, abs(x)-1.1)*1.3*(1 if x > 0 else -1), math.sin(t), math.cos(t))); p = V((x, .82+math.sin(t)*(1.02 if math.sin(t) > 0 else .7)*k, math.cos(t)*.62*k)); s = r.uniform(.34, .52) if lod == 0 else r.uniform(.6, .72)
                card(b, 'hedge', p, d*.7+rnd(r)*.6, s, r, N, (.55+.45*min(1, max(0, p.y)/1.9))*r.uniform(.86, 1.12))
            objs['LOD%d' % lod] = b
        objs['c-convcolonly'] = cbox((0, .85, 0), (2.75, 2.1, 1.05)); export('hedge_a', objs)
    P['hedge_a'] = hedge
