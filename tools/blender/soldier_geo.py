"""Soldier geometry: every part is a Part with weights. Godot space, soldier's right is +X, front is -Z."""
import math
import numpy as np
from meshkit import *

JOINTS = [('Hips', -1, (0, .95, 0)), ('Spine', 0, (0, 1.08, 0)), ('Chest', 1, (0, 1.25, 0)), ('Neck', 2, (0, 1.5, 0)), ('Head', 3, (0, 1.58, 0)),
	('UpperArm.L', 2, (-.19, 1.44, 0)), ('LowerArm.L', 5, (-.34, 1.21, 0)), ('Hand.L', 6, (-.49, .99, 0)),
	('UpperArm.R', 2, (.19, 1.44, 0)), ('LowerArm.R', 8, (.34, 1.21, 0)), ('Hand.R', 9, (.49, .99, 0)),
	('UpperLeg.L', 0, (-.1, .92, 0)), ('LowerLeg.L', 11, (-.11, .5, -.01)), ('Foot.L', 12, (-.11, .09, .02)),
	('UpperLeg.R', 0, (.1, .92, 0)), ('LowerLeg.R', 14, (.11, .5, -.01)), ('Foot.R', 15, (.11, .09, .02))]
IDX = {j[0]: i for i, j in enumerate(JOINTS)}
POS = {j[0]: np.array(j[2], float) for j in JOINTS}
SH, EL, WR, TIP = POS['UpperArm.R'], POS['LowerArm.R'], POS['Hand.R'], A(.55, .9, 0)
AD = unit(TIP - WR)

NS = 14
# y, half width, front depth, back depth, roundness
TORSO = {
	'us': [(1.515, .07, .06, .075, 2), (1.492, .105, .075, .098, 2), (1.462, .165, .098, .122, 2.2), (1.40, .192, .122, .136, 2.4), (1.30, .194, .136, .138, 2.4), (1.18, .18, .134, .128, 2.3),
		(1.06, .168, .126, .12, 2.2), (1.0, .166, .124, .12, 2.2), (.94, .183, .134, .136, 2.3), (.86, .206, .152, .158, 2.3), (.848, .185, .13, .136, 2.3), (.80, .10, .08, .09, 2)],
	'de': [(1.515, .07, .06, .075, 2), (1.492, .105, .075, .098, 2), (1.462, .167, .098, .12, 2.2), (1.40, .192, .122, .134, 2.4), (1.30, .19, .134, .134, 2.4), (1.18, .172, .128, .122, 2.3),
		(1.06, .158, .12, .114, 2.2), (1.0, .157, .118, .114, 2.2), (.93, .18, .134, .138, 2.3), (.815, .214, .166, .172, 2.3), (.808, .19, .135, .14, 2.3), (.79, .10, .08, .09, 2)]}


def _ring(y, hw, f, b, pw, n=NS):
	t = np.linspace(0, 2 * np.pi, n, endpoint=False); s, c = np.sin(t), np.cos(t)
	s2, c2 = np.sign(s) * abs(s) ** (2 / pw), np.sign(c) * abs(c) ** (2 / pw)
	return np.stack([hw * s2, np.full(n, y), np.where(c2 > 0, -c2 * f, -c2 * b)], 1)


def surf(side, deg, y, off=0.):
	"""Point on the torso surface at angle deg (0 front, 90 soldier's right) and height y, and its outward direction."""
	T = np.array([t for t in TORSO[side]][::-1]); v = [np.interp(y, T[:, 0], T[:, i]) for i in range(1, 5)]
	t = math.radians(deg); s, c = math.sin(t), math.cos(t); pw = v[3]
	s2 = math.copysign(abs(s) ** (2 / pw), s); c2 = math.copysign(abs(c) ** (2 / pw), c)
	d = v[1] if c2 > 0 else v[2]; p = A(v[0] * s2, y, -c2 * d)
	n = unit(A(s2 / v[0], 0, -c2 / d)); return p + n * off, n


def surf_x(side, x, y, front, off=.007):
	"""Torso surface point with a given x on the front or back."""
	lo, hi = 0, 89
	for _ in range(18):
		m = (lo + hi) / 2; q, _n = surf(side, m if front else 180 - m, y); lo, hi = (m, hi) if q[0] < x else (lo, m)
	return surf(side, m if front else 180 - m, y, off)


def face_rot(n, tilt=0.):
	"""Rotation that turns a box front (-Z) toward direction n (horizontal)."""
	return rotm('y', math.atan2(-n[0], -n[2])) @ rotm('x', tilt)


def torso_w(p):
	y = p[1]
	if y < 1.0: return {'Hips': 1}
	if y < 1.10: t = (y - 1.0) / .10; return {'Hips': 1 - t, 'Spine': t}
	if y < 1.26: t = float(smooth(1.10, 1.26, y)); return {'Spine': 1 - t, 'Chest': t}
	return {'Chest': 1}


def neck_w(p):
	t = float(smooth(1.53, 1.575, p[1])); return {'Neck': 1 - t, 'Head': t}


def arm_w(s):
	def f(p):
		d = unit(WR - EL) * .5 + unit(EL - SH) * .5; q = A(abs(p[0]), p[1], p[2]); t = float(smooth(-.05, .05, (q - EL) @ unit(d)))
		return {'UpperArm.' + s: 1 - t, 'LowerArm.' + s: t}
	return f


def leg_w(s):
	return lambda p: (lambda t: {'UpperLeg.' + s: 1 - t, 'LowerLeg.' + s: t})(float(smooth(.555, .445, p[1])))


def skin(p, w):
	J = np.zeros((len(p.V), 4), int); W = np.zeros((len(p.V), 4))
	for i, v in enumerate(p.V):
		d = w(v) if callable(w) else {w: 1}
		for k, (b, x) in enumerate((b, x) for b, x in d.items() if x > 1e-4): J[i, k] = IDX[b]; W[i, k] = x
	p.W = (J, W); return p


def lr(p, wf):
	"""Right part plus its mirrored left twin. wf(side letter) gives the weights."""
	q = p.mirror(); return [skin(p, wf('R')), skin(q, wf('L'))]


def torso(side):
	p = loft('torso', [_ring(*r) for r in TORSO[side]], cap1=True, us=np.linspace(0, 1, NS + 1), mat='tunic', dens=1.12)
	return [skin(p, torso_w)]


def collar(side):
	n = 10; dy = 0 if side == 'us' else -.004
	rs = [_ring(1.527 + dy, .054, .046, .058, 2, n), _ring(1.545 + dy, .079, .074, .081, 2, n), _ring(1.486, .108, .1, .104, 2, n)]
	for r in rs[:2]: r[:, 1] += np.where(r[:, 2] > 0, .020, -.020)
	p = loft('collar', rs, us=np.linspace(0, 1, n + 1), mat='tunic', dens=1.1); return [skin(p, lambda v: {'Chest': .6, 'Neck': .4})]


def arms(side):
	up = (-1, 0, .25); R = []
	d1, d2 = unit(EL - SH), unit(WR - EL)
	pit = A(.150, 1.375, 0); sh = []  # shoulder rings fan out from the armpit
	for a, D in ((98, .103), (72, .109), (50, .123), (33.1, .1365)): a = math.radians(a); sh.append((pit + A(math.cos(a), math.sin(a), 0) * D / 2, D / 2 + (.004 if D < .11 else 0), (math.sin(a), -math.cos(a), 0)))
	for c, r, ax in (*sh, (SH + d1 * .10, .0675, d1), (SH + d1 * .18, .064, d1),
		(EL - d1 * .005, .06, d1 + d2), (EL + d2 * .055, .059, d2), (EL + d2 * .15, .052, d2), (EL + d2 * .245, .043, d2), (EL + d2 * .247, .032, d2)):
		R.append(ring(c, r, 9, ax, up, sy=.95, sx=1.04))
	p = loft('arm', R, us=np.linspace(0, 1, 10), mat='tunic', dens=1.05); return lr(p, arm_w)


def hands():
	pn = unit(A(AD[1], -AD[0], 0)); th = A(0, 0, -1)  # palm normal faces the body, thumb forward
	if pn[0] > 0: pn = -pn
	W = lambda s, a, b: WR + AD * s + th * a + pn * b
	def rr(s, w, t, off=0., z=0.): return np.array([W(s, w * q[0] + z, t * q[1] + off) for q in ((1, 0), (.7, 1), (-.7, 1), (-1, 0), (-.7, -1), (.7, -1))])
	out = [loft('palm', [rr(-.055, .03, .024), rr(-.005, .029, .021), rr(.032, .042, .019), rr(.069, .040, .014, .002)], cap1=True, mat='skin', dens=1.5)]
	def digit(b, dirs, r0, thumb, wide=1., reg='digit'):
		q = np.array(b, float); rs = []; r = r0
		for l, a in dirs:
			d = unit(AD * math.cos(a) * .75 + th * .62 * math.cos(a) + pn * math.sin(a)) if thumb else unit(AD * math.cos(a) + pn * math.sin(a))
			rs.append(ring(q, r, 4, d, pn, start=math.pi / 4, sx=wide)); q = q + d * l; r *= .88
		rs.append(ring(q, r * .8, 4, d, pn, start=math.pi / 4, sx=wide))
		return loft(reg, rs, cap1=True, mat='skin', dens=1.3)
	out.append(digit(W(.062, .029, .002), ((.036, .4), (.032, 1.2)), .0145, False))  # trigger finger
	out.append(digit(W(.062, -.0115, .002), ((.038, .55), (.033, 1.4)), .0145, False, 2.7, 'fingers'))  # three fingers, grooves painted
	out.append(digit(W(.012, .034, .006), ((.036, .25), (.034, .55)), .0145, True))
	r = []
	for p in out: r += lr(p, lambda s: 'Hand.' + s)
	return r


def legs(side):
	us = side == 'us'
	prof = [(.955, .080, .094, 0), (.865, .092, .098, 0), (.70, .088, .106, 0), (.56, .074, .11, -.006), (.50, .072, .11, -.008), (.44, .070, .11, -.002), (.37, .073, .11, .006)]
	prof += [(.325, .073, .11, .01), (.31, .058, .11, .01)] if us else [(.355, .06, .11, .008)]
	R = [ring((x, y, z), r, 9, (0, -1, 0), (-1, 0, .3), sx=1.06, sy=.98) for y, r, x, z in prof]
	p = loft('leg', R, us=np.linspace(0, 1, 10), mat='trousers', dens=1.0); return lr(p, leg_w)


def shins(side):
	us = side == 'us'
	prof = [(.338, .066, .01), (.24, .063, .014), (.14, .052, .02), (.075, .068, .008)] if us else [(.398, .063, .006), (.39, .070, .006), (.28, .068, .014), (.15, .056, .02), (.07, .058, .02)]
	R = [ring((.11, y, z), r, 9, (0, -1, 0), (-1, 0, .3), sx=1.05, sy=.95) for y, r, z in prof]
	p = loft('shin', R, us=np.linspace(0, 1, 10), mat='gaiter' if us else 'boot', dens=1.0); return lr(p, lambda s: 'LowerLeg.' + s)


def feet():
	R = []
	for z, w, h in ((.086, .030, .07), (.03, .038, .115), (-.03, .04, .112), (-.09, .047, .076), (-.16, .047, .056), (-.2, .026, .036)):
		k = .012 if z < -.03 else .006
		R.append(np.array([(.11 + x * w + (.008 if z < -.05 else 0), y, z) for x, y in ((-1, 0), (-1.02, k + .012), (-.92, h * .55), (-.5, h), (.5, h), (.92, h * .55), (1.02, k + .012), (1, 0))]))
	p = loft('foot', R, cap0=True, cap1=True, mat='boot', dens=.95); return lr(p, lambda s: 'Foot.' + s)


HT = np.radians([0, 13, 32, 60, 95, 138, 180, 222, 265, 300, 328, 347])


def head():
	rows = [(1.768, .028, .03, .045), (1.752, .056, .066, .078), (1.72, .0735, .089, .093), (1.694, .0765, .0955, .097), (1.668, .0755, .089, .097), (1.645, .0735, .0915, .091), (1.626, .071, .09, .082),
		(1.606, .067, .0895, .073), (1.578, .056, .0855, .064), (1.558, .05, .062, .06), (1.525, .056, .05, .064), (1.46, .064, .055, .072)]
	R = []
	for y, hw, f, b in rows:
		s, c = np.sin(HT), np.cos(HT); pw = 2.35 if y > 1.6 else 2.1
		s, c = np.sign(s) * abs(s) ** (2 / pw), np.sign(c) * abs(c) ** (2 / pw)
		R.append(np.stack([hw * s, np.full(12, y), np.where(c > 0, -c * f, -c * b) - .004], 1))
	R = np.array(R)
	for (i, j), d in {(5, 0): .027, (4, 0): .010, (6, 0): .012, (3, 0): -.001, (7, 0): .004, (8, 0): .004}.items(): R[i, j, 2] -= d
	for j in (1, 11): R[4, j, 2] += .001; R[4, j, 0] *= .85; R[5, j, 0] *= .95; R[5, j, 2] -= .002
	for j in (2, 10): R[4, j, 2] += .005; R[5, j, 2] -= .003
	p = loft('head', R, cap0=True, us=np.linspace(0, 1, 13), size=(.42, .33), mat='skin', dens=1.45)
	e = box('ear', (.079, 1.658, .008), (.030, .052, .012), rotm('y', math.radians(-66)), taper=(.65, .8), mat='skin', dens=1.3); e.hard = False
	return [skin(p, neck_w), skin(e, 'Head'), skin(e.mirror(), 'Head')]


def helmet_pts(side, th, fr):
	"""Helmet surface point for angle th; fr = (radius fraction, drop fraction, flare)."""
	c = math.cos(th); f, dr, fl = fr
	if side == 'us':
		rim = 1.652 + .042 * max(c, 0) ** 2 - .004 * max(-c, 0); top = 1.812; k = f * (1 + fl * (.045 + .045 * max(c, 0) ** 2 + .02 * max(-c, 0)))
		return A(.121 * k * math.sin(th), top - dr * (top - rim), -.142 * k * c - .004)
	rim = 1.652 + .053 * smooth(.25, .85, c) - .022 * smooth(.1, -.7, c); top = 1.808
	back = float(smooth(.45, -.5, c)); k = f * (1 + fl * (.10 + .11 * back))
	drop = (top - rim) if fl else dr * (top - 1.712)
	return A(.115 * k * math.sin(th), top - drop, -.134 * k * c - .002)


def helmet(side, reg='helmet'):
	n = 16
	pr = [(.004, 0, 0), (.38, .05, 0), (.70, .20, 0), (.91, .45, 0), (.99, .76, 0), (1.0, 1, 1)] if side == 'us' else [(.004, 0, 0), (.38, .075, 0), (.68, .27, 0), (.9, .6, 0), (.985, 1.0, 0), (1., 1, 1)]
	T = np.linspace(0, 2 * np.pi, n, endpoint=False)
	R = [[helmet_pts(side, t, f) for t in T] for f in pr]
	p = loft(reg, R, us=np.linspace(0, 1, n + 1), size=(.86, .24), mat='helmet', dens=1.1)
	rim = np.array(R[-1]); up = np.array(R[-2]) * [.93, 1, .93] + [0, .004, 0]
	i = loft('helmin', [rim, up], cap1=(0, .03, 0), size=(.2, .05), mat='dark', dens=.5)
	if np.mean([np.cross(i.V[t[1]] - i.V[t[0]], i.V[t[2]] - i.V[t[0]])[1] for t in i.F]) > 0: i.F = i.F[:, ::-1]
	return [skin(p, 'Head'), skin(i, 'Head')]


def ribbon(reg, pts, w, mat, wf, dens=1.):
	"""Flat strap through pts = [(point, outward normal)]."""
	P = np.array([p for p, _ in pts]); N = np.array([unit(n) for _, n in pts]); s = unit(np.cross(N, np.gradient(P, axis=0)))
	p = loft(reg, np.stack([P - s * w / 2, P + s * w / 2], 1), wrap=False, us=[0, 1], mat=mat, dens=dens)
	t = p.F[0]; n = np.cross(p.V[t[1]] - p.V[t[0]], p.V[t[2]] - p.V[t[0]])
	if n @ N[0] < 0: p.F = p.F[:, ::-1]
	return skin(p, wf)


def strap(side, reg, mat, w, x0=.085, x1=.095, xb=.085, yb=1.38, s=1):
	"""Suspender from the belt in front, over the shoulder, down the back to yb."""
	at = lambda *a: surf_x(side, *a)
	pts = [at(x0, 1.02, 1), at(x0 + .004, 1.14, 1), at(x0 + .008, 1.27, 1, .008), at(x1, 1.38, 1, .010), at(x1, 1.455, 1, .011)]
	pts += [(A(x1, 1.500, -.028), A(.25, 1, -.45)), (A(x1 - .002, 1.503, .045), A(.25, 1, .4))]
	for y in [1.455] + list(np.linspace(1.38, yb, max(2, int((1.40 - yb) / .11) + 1))): pts.append(at(np.interp(y, [yb, 1.455], [xb, x1 - .003]), y, 0, .011 if y > 1.4 else .008))
	for i, (p, n) in enumerate(pts):
		if n[1] == 0: pts[i] = (p, n + A(0, .25 if p[1] > 1.4 else 0, 0))
	return [ribbon(reg, [(p * [s, 1, 1], n * [s, 1, 1]) for p, n in pts], w, mat, torso_w)]


def belt(side, mat):
	n = 14; f = lambda y, o: np.array([surf(side, d, y, o)[0] for d in np.linspace(0, 360, n, endpoint=False)]); h = .028 if side == 'us' else .023
	return [skin(loft('belt', [f(1.0 + h, .010), f(1.0 - h, .010)], us=np.linspace(0, 1, n + 1), mat=mat), 'Hips')]


def onbelt(side, reg, deg, y, s, mat, off=0., tilt=0., taper=(.9, .92), bone='Hips', dens=1., roll=0., **k):
	p, n = surf(side, deg, y); q = p + n * (s[2] / 2 + off)
	return skin(box(reg, q, s, face_rot(n, tilt) @ rotm('z', roll), taper=taper, mat=mat, dens=dens, **k), bone)


def rbox_loft(reg, prof, c, R=None, mat='', bone='Chest', dens=1.):
	"""Soft box: horizontal chamfered-rectangle rings, prof = (y, half width, half depth, z shift), top to bottom. Seam faces -Z."""
	q = np.array([(0, -1), (-.84, -1), (-1, -.7), (-1, .7), (-.84, 1), (.84, 1), (1, .7), (1, -.7), (.84, -1)])
	p = loft(reg, [np.stack([hw * q[:, 0], np.full(9, y), hd * q[:, 1] + dz], 1) for y, hw, hd, dz in prof], True, True, mat=mat, dens=dens)
	if R is not None: p.V = p.V @ np.asarray(R).T
	return skin(p.move(c), bone)


def roll(reg, y, z, r, L, mat, bone='Chest', n=9):
	p = loft(reg, [ring((x, y, z), q, n, (1, 0, 0), (0, 0, -1)) for x, q in ((-L / 2, r * .93), (0, r * 1.04), (L / 2, r * .93))], True, True, mat=mat, dens=1.1)
	return skin(p, bone)


def canteen(side, deg, y, off, mat, h=.19, w=.068, d=.04):
	p, n = surf(side, deg, y); c = p + n * (d + off)
	b = rbox_loft('canteen', [(h / 2, w * .5, d * .6, 0), (h / 2 - .03, w, d, 0), (-h / 2, w * .78, d * .7, 0)], c, face_rot(-n), mat=mat, bone='Hips')
	return [b, skin(tube('cap', c + A(0, h / 2 - .003, 0), c + A(0, h / 2 + .026, 0), .017, n=5, caps=(False, True), mat='blackmetal'), 'Hips')]


def scrim(side, rnd):
	"""Burlap strips on the helmet and shoulders."""
	out = []
	def leaf(p, n, s):
		n = unit(n + rnd.normal(size=3) * .35); a = unit(np.cross(n, rnd.normal(size=3))); b = np.cross(n, a); p = np.asarray(p)
		l = s * rnd.uniform(.9, 2.); w = s * rnd.uniform(.35, .6)
		q = loft('scrim', np.array([[p - a * w * .5, p + a * w * .5], [p + b * l + a * w * .3 + n * .006, p + b * l + a * w * .7 + n * .004]]), wrap=False, us=[0, 1], size=(.03, .06), mat='burlap'); t = q.F[0]
		if np.cross(q.V[t[1]] - q.V[t[0]], q.V[t[2]] - q.V[t[0]]) @ n < 0: q.F = q.F[:, ::-1]
		return q
	for i in range(22):
		t = rnd.uniform(0, 2 * np.pi); k = rnd.choice(4, p=[.15, .25, .3, .3]); fr = [(.4, .08, 0), (.7, .28, 0), (.9, .6, 0), (.99, .85, .15) if side == 'us' else (.99, 1., 0)][k]
		p = helmet_pts(side, t, fr); n = unit(p - A(0, 1.68, 0)); out.append(skin(leaf(p + n * .004, n, .034), 'Head'))
	for i in range(6):
		sg = rnd.choice([-1, 1]); x = rnd.uniform(.11, .17); z = rnd.uniform(-.05, .08); p = A(sg * x, 1.515 - (x - .1) * .35 - abs(z - .01) * .25, z); out.append(skin(leaf(p, A(sg * .5, 1, z * 6), .042), 'Chest'))
	return out


def armband():
	d1 = unit(EL - SH); f = lambda s, r: ring(SH + d1 * s, r, 9, d1, (-1, 0, .25), sy=.95, sx=1.04)
	return lr(loft('armband', [f(.09, .0715), f(.175, .0675)], us=np.linspace(0, 1, 10), mat='white', dens=1.2), lambda s: 'UpperArm.' + s)


def soldier(side, role):
	us = side == 'us'; P = torso(side) + collar(side) + arms(side) + hands() + legs(side) + shins(side) + feet() + head()
	P += helmet(side, {'medic': 'helmet_med', 'sniper': 'helmet_snp'}.get(role, 'helmet')); rnd = np.random.RandomState(3)
	web = 'web' if us else 'leather'; P += belt(side, web); ob = lambda *a, **k: P.append(onbelt(side, *a, **k))
	if us:
		for s in (1, -1): P += strap(side, 'strap', 'web', .044, x0=.085, xb=.09, yb=1.38, s=s)
		P.append(rbox_loft('pack', [(.185, .110, .038, -.005), (.16, .126, .054, 0), (-.14, .126, .055, 0), (-.17, .108, .038, -.005)], (0, 1.235, .19), mat='canvas', dens=1.12))
		P.append(skin(box('mess', (0, 1.315, .265), (.185, .15, .05), rotm('y', math.pi), taper=(.92, .9), mat='canvas', dens=1.1), 'Chest'))
		P.append(roll('roll', 1.452, .178, .056, .35, 'wool'))
		for q in slab('shovel', [(-.075, .055), (-.075, -.03), (-.04, -.08), (0, -.1), (.04, -.08), (.075, -.03), (.075, .055)], .006, 0, mat='odpaint', dens=.9, share=False, sides=(1, 0)):
			q.V = q.V @ rotm('y', -math.pi / 2).T + A(0, 1.17, .262); P.append(skin(q, 'Chest'))
		P.append(skin(tube('handle', (0, 1.23, .266), (0, .95, .245), .0125, n=5, caps=(False, True), mat='wood'), 'Chest'))
		P += canteen(side, 140, .915, .008, 'canvas')
		ob('bayonet', 262, .90, (.036, .26, .022), 'blackmetal', taper=(.8, .96), roll=.08)
	else:
		for s in (1, -1): P += strap(side, 'strap', 'leather', .03, x0=.075, x1=.09, xb=.012, yb=1.06, s=s)
		P.append(roll('roll', 1.37, .195, .058, .35, 'splinter'))
		P.append(rbox_loft('messkit', [(.09, .05, .03, 0), (.078, .069, .045, 0), (-.088, .062, .040, 0)], (0, 1.225, .178), mat='greypaint'))
		P.append(rbox_loft('bread', [(.10, .118, .024, 0), (.07, .127, .038, 0), (-.105, .120, .034, .002)], (.095, .90, .168), rotm('y', .42), mat='canvas', bone='Hips'))
		P += canteen(side, 143, .895, .072, 'wool', h=.17, w=.056, d=.036)
		q = tube('gascan', (0, -.13, 0), (0, .13, 0), .055, n=10, mat='greypaint'); q.V = q.V @ rotm('z', 1.12).T @ rotm('y', -.35).T + A(-.115, .945, .205); P.append(skin(q, 'Hips'))
		ob('bayonet', 268, .88, (.034, .27, .024), 'blackmetal', taper=(.8, .96), roll=.06)
	if role in ('rifleman', 'sniper', 'grenadier'):
		if us:
			for a in (28, 55, 84, -28, -55, -84)[::2 if role == 'grenadier' else 1]: ob('pouch', a, .988, (.064, .08, .028), 'web')
		else:
			for a in ((38, 55) if role == 'grenadier' else (24, 41, 58, -24, -41, -58)): ob('pouch', a, .985, (.04, .08, .034), 'leather')
	if role == 'lmg':
		if us:
			for a in (22, 49, 78, -22, -49, -78): ob('magpouch', a, .972, (.072, .135, .042), 'web')
		else:
			for a in (-38, 38): ob('toolpouch', a, .985, (.095, .085, .04), 'leather')
			for s in (1, -1):
				xs = [(.03, 1.12), (.075, 1.24), (.098, 1.36), (.088, 1.455)] if s > 0 else [(.005, 1.17), (.05, 1.27), (.09, 1.37), (.084, 1.455)]
				pts = []
				for x, y in xs: p, n = surf_x(side, x, y, 1, .016); pts.append((p * [s, 1, 1], (n + A(0, .2, 0)) * [s, 1, 1]))
				pts += [(A(s * .085, 1.518, -.02), A(s * .3, 1, -.3)), (A(s * .06, 1.522, .055), A(s * .3, 1, .5))]
				P.append(ribbon('ammobelt', pts, .062, 'ammo', torso_w))
			q = tube('barrelcase', (0, -.31, 0), (0, .31, 0), .036, n=8, mat='greypaint'); q.V = q.V @ rotm('z', -.5).T + A(.06, 1.26, .262); P.append(skin(q, 'Chest'))
	if role == 'grenadier':
		if us:
			for s, y in ((1, 1.30), (-1, 1.30), (1, 1.20)):
				p, n = surf(side, 40 * s, y, .024); P.append(skin(loft('frag', [ring(p + A(0, a, 0), r, 5, (0, -1, 0)) for a, r in ((.05, .010), (.022, .026), (-.018, .027), (-.036, .012))], True, True, mat='odpaint', dens=.9), 'Chest'))
			ob('bag', -112, .87, (.2, .21, .07), 'canvas', taper=(.92, .92))
		else:
			for a in (-10, 9):
				p, n = surf(side, a, 1.0, .026)
				P.append(skin(loft('stick', [ring(p + A(.02 * (a > 0), y, 0), r, 6, (0, -1, 0)) for y, r in ((.12, .029), (.045, .031), (.04, .012), (-.12, .011))], True, True, mat='greypaint', dens=.9), 'Hips'))
			ob('bag', -112, .90, (.2, .19, .07), 'canvas', taper=(.92, .92))
	if role == 'medic':
		for a in (100, -100): ob('medbag', a, .885, (.19, .19, .075), 'canvas' if us else 'leather', taper=(.92, .92))
		for a in (35, -35): ob('toolpouch', a, .985, (.095, .085, .04), web)
		P += armband()
	if role == 'sniper':
		P += scrim(side, rnd); ob('bino', 18, 1.24, (.15, .12, .06), 'leather', bone='Chest', off=.005, taper=(.85, .9))
	return P


ROLES = ('rifleman', 'lmg', 'grenadier', 'medic', 'sniper')
if __name__ == '__main__':
	for s in ('us', 'de'):
		for r in ROLES:
			P = soldier(s, r); V = np.concatenate([p.V for p in P]); print(s, r, sum(len(p.F) for p in P), V.min(0).round(3), V.max(0).round(3))
	c = {}
	for p in soldier('us', 'rifleman'): c[p.region] = c.get(p.region, 0) + len(p.F)
	print(c)
