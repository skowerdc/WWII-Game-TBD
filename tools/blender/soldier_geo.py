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
		(1.06, .168, .126, .12, 2.2), (1.0, .166, .124, .12, 2.2), (.94, .183, .134, .136, 2.3), (.865, .204, .150, .156, 2.3), (.853, .185, .13, .136, 2.3), (.80, .10, .08, .09, 2)],
	'de': [(1.515, .07, .06, .075, 2), (1.492, .105, .075, .098, 2), (1.462, .167, .098, .12, 2.2), (1.40, .192, .122, .134, 2.4), (1.30, .19, .134, .134, 2.4), (1.18, .172, .128, .122, 2.3),
		(1.06, .158, .12, .114, 2.2), (1.0, .157, .118, .114, 2.2), (.93, .18, .134, .138, 2.3), (.838, .208, .158, .164, 2.3), (.828, .19, .135, .14, 2.3), (.79, .10, .08, .09, 2)]}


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
	if y < .96 and y > .82 and abs(p[2]) > .02:  # the skirt of the jacket is carried along by the thighs
		t = .62 * float(smooth(.955, .87, y)) * float(smooth(0, .055, abs(p[0]))); return {'Hips': 1 - t, 'UpperLeg.' + ('R' if p[0] > 0 else 'L'): t}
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
	out.append(digit(W(.062, .0290, .002), ((.037, .30), (.033, 1.0)), .0125, False))  # trigger finger
	for z, k, a in ((.0095, 1.08, .52), (-.0100, 1.0, .62), (-.0290, .84, .74)): out.append(digit(W(.062, z, .002), ((.037 * k, a), (.032 * k, a + .85)), .0125 if k > .9 else .0112, False))
	out.append(digit(W(.012, .034, .006), ((.036, .25), (.034, .55)), .0145, True))
	r = []
	for p in out: r += lr(p, lambda s: 'Hand.' + s)
	return r


def legs(side):
	us = side == 'us'
	prof = [(.935, .046, .098, 0), (.865, .089, .098, 0), (.70, .088, .106, 0), (.56, .074, .11, -.006), (.50, .072, .11, -.008), (.44, .070, .11, -.002), (.37, .073, .11, .006)]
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


_h = [0, 5, 11, 18, 26, 36, 48, 62, 78, 98, 122, 150]
HT = np.radians(_h + [180] + [360 - a for a in _h[:0:-1]])


def head():
	"""Comic-book head: hard brow, wedge nose, cheekbones, square jaw. Big readable planes instead of small detail."""
	base = [(1.768, .028, .030, .045), (1.748, .058, .070, .081), (1.720, .0745, .090, .093), (1.700, .0768, .0935, .097), (1.682, .0765, .0930, .098), (1.666, .0755, .0905, .097), (1.652, .0745, .0900, .094),
		(1.639, .0732, .0890, .089), (1.627, .0722, .0880, .083), (1.606, .0700, .0865, .073), (1.590, .0665, .0850, .067), (1.577, .0600, .0810, .064), (1.566, .0530, .0700, .061), (1.555, .049, .056, .060), (1.525, .056, .050, .064), (1.46, .064, .055, .072)]
	B = np.array(base)[::-1]; ys = [1.768, 1.748, 1.722, 1.706, 1.696, 1.689, 1.682, 1.675, 1.668, 1.660, 1.651, 1.642, 1.635, 1.629, 1.621, 1.613, 1.606, 1.599, 1.590, 1.580, 1.571, 1.564, 1.555, 1.525, 1.46]
	R = []
	for y in ys:
		hw, f, b = [np.interp(y, B[:, 0], B[:, i]) for i in (1, 2, 3)]; s, c = np.sin(HT), np.cos(HT); pw = 2.35 if y > 1.6 else 2.2
		s, c = np.sign(s) * abs(s) ** (2 / pw), np.sign(c) * abs(c) ** (2 / pw); x = hw * s; z = np.where(c > 0, -c * f, -c * b) - .004; ax = abs(x); fr = c > .2
		g = lambda cx, cy, sx, sy: np.exp(-((ax - cx) / sx) ** 2 - ((y - cy) / sy) ** 2)
		nose = np.interp(y, [1.619, 1.627, 1.633, 1.642, 1.655, 1.670, 1.684, 1.694], [0, .014, .0290, .0275, .0205, .0130, .0070, 0]) * np.exp(-(ax / np.interp(y, [1.627, 1.638, 1.655, 1.670], [.0145, .0135, .0095, .0085])) ** 2.6)
		wing = .0070 * g(.0125, 1.6315, .0055, .0055)
		dz = nose + wing - .0110 * g(.030, 1.667, .0145, .0085) + .0085 * g(.024, 1.6845, .026, .0060) + .0070 * g(.050, 1.649, .013, .0085) - .0065 * g(.044, 1.617, .013, .013) + .0050 * g(0, 1.609, .017, .0035) + .0055 * g(0, 1.6005, .015, .0035) - .0035 * g(0, 1.593, .016, .0035) + .0115 * g(0, 1.576, .020, .010) + .0040 * g(.020, 1.574, .010, .010)
		z = z - np.where(fr, dz, 0); x = x * (1 + .045 * g(.075, 1.583, .03, .012)); R.append(np.stack([x, np.full(len(HT), y), z], 1))
	p = loft('head', np.array(R), cap0=True, us=np.linspace(0, 1, len(HT) + 1), size=(.44, .33), mat='skin', dens=1.75)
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
	n = 22
	pr = [(.004, 0, 0), (.34, .045, 0), (.62, .155, 0), (.83, .325, 0), (.955, .56, 0), (.997, .80, 0), (1.0, 1, 1)] if side == 'us' else [(.004, 0, 0), (.34, .06, 0), (.62, .215, 0), (.83, .44, 0), (.955, .74, 0), (.992, 1.0, 0), (1., 1, 1)]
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


def bent(side, reg, deg, y, s, mat, off=0., taper=(.92, .94), bone='Hips', dens=1., nx=2, lean=0.):
	"""Box wrapped round the body so its back lies on the cloth, unwrapped like box(). s = (width, height, depth)."""
	w, h, d = s; hw = w / 2; TH = np.radians(np.linspace(-70, 70, 57)) + math.radians(deg); P = np.array([surf(side, math.degrees(t), y)[0] for t in TH]); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); L -= L[28]
	def at(x, yy, o):  # x to the soldier's right of the centre
		a = math.degrees(np.interp(x + lean * (yy - y), L, TH)); q, n = surf(side, a, float(np.clip(yy, .87, 1.45))); q = q.copy(); q[1] = yy; return q + n * (o + off)
	W, H = w + 2 * d, h + 2 * d; U = lambda x: (d + hw - x) / W; Vv = lambda yy: (d + h / 2 - (yy - y)) / H; V, F, uv = [], [], []
	xs = np.linspace(-hw, hw, nx + 1); tx, ty = taper; yt, yb = y + h / 2, y - h / 2; ft, fb = y + h / 2 * ty, y - h / 2 * ty
	def quad(ps, us, out):
		i = len(V); V.extend(ps); uv.extend(us); f = [(i, i + 1, i + 2), (i, i + 2, i + 3)]; n = np.cross(ps[1] - ps[0], ps[2] - ps[0]); F.extend(f if n @ out > 0 else [t[::-1] for t in f])
	_, no = surf(side, deg, y); up = A(0, 1, 0)
	for a, b in zip(xs, xs[1:]):
		quad([at(a * tx, ft, d), at(b * tx, ft, d), at(b * tx, fb, d), at(a * tx, fb, d)], [(U(a), Vv(yt)), (U(b), Vv(yt)), (U(b), Vv(yb)), (U(a), Vv(yb))], no)
		quad([at(a, yt, -.004), at(b, yt, -.004), at(b * tx, ft, d), at(a * tx, ft, d)], [(U(a), 0), (U(b), 0), (U(b), Vv(yt)), (U(a), Vv(yt))], up)
		quad([at(a, yb, -.004), at(b, yb, -.004), at(b * tx, fb, d), at(a * tx, fb, d)], [(U(a), 1), (U(b), 1), (U(b), Vv(yb)), (U(a), Vv(yb))], -up)
	for x, u, sg in ((-hw, 1, -1), (hw, 0, 1)):
		ps = [at(x, yt, -.004), at(x * tx, ft, d), at(x * tx, fb, d), at(x, yb, -.004)]; quad(ps, [(u, Vv(yt)), (U(x), Vv(yt)), (U(x), Vv(yb)), (u, Vv(yb))], at(x + sg * .01, y, 0) - at(x, y, 0))
	p = Part(reg, np.array(V), np.array(F), uv, (W, H), dens, mat, True); p.depth = d; return skin(p, bone)


def bagstrap(side, s, x_end=.165, y_end=1.03, off=.014):
	"""Carrying strap from a bag on the hip (s = 1 right, -1 left) across the chest over the other shoulder and down the back."""
	pts = []
	for t in np.linspace(0, 1, 6): x, y = np.interp(t, [0, 1], [x_end, -.088]), np.interp(t, [0, 1], [y_end, 1.452]); p, n = surf_x(side, abs(x), y, 1, off); m = A(math.copysign(1, x) if x else 1, 1, 1); pts.append((p * m, (n + A(0, .2 if y > 1.4 else 0, 0)) * m))
	pts += [(A(-.092, 1.506, -.028), A(-.25, 1, -.45)), (A(-.090, 1.509, .045), A(-.25, 1, .4))]
	for t in np.linspace(0, 1, 5): x, y = np.interp(t, [0, 1], [-.086, x_end]), np.interp(t, [0, 1], [1.452, y_end]); p, n = surf_x(side, abs(x), y, 0, off - .003); m = A(math.copysign(1, x) if x else 1, 1, 1); pts.append((p * m, (n + A(0, .2 if y > 1.4 else 0, 0)) * m))
	return ribbon('sling', [(p * [s, 1, 1], n * [s, 1, 1]) for p, n in pts], .028, 'web' if side == 'us' else 'leather', torso_w)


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
	web = 'web' if us else 'leather'; P += belt(side, web); ob = lambda *a, **k: P.append(onbelt(side, *a, **k)); be = lambda *a, **k: P.append(bent(side, *a, **k))
	be('holster', 94, .905, (.078, .165, .036), 'leather', nx=2, taper=(.86, .93), dens=1.15, lean=.10)
	if us:
		for s in (1, -1): P += strap(side, 'strap', 'web', .044, x0=.085, xb=.09, yb=1.38, s=s)
		P.append(rbox_loft('pack', [(.185, .110, .038, -.005), (.16, .126, .054, 0), (-.14, .126, .055, 0), (-.17, .108, .038, -.005)], (0, 1.235, .19), mat='canvas', dens=1.12))
		P.append(skin(box('mess', (0, 1.315, .265), (.185, .15, .05), rotm('y', math.pi), taper=(.92, .9), mat='canvas', dens=1.1), 'Chest'))
		P.append(roll('roll', 1.452, .178, .056, .35, 'wool'))
		for q in slab('shovel', [(-.075, .055), (-.075, -.03), (-.04, -.08), (0, -.1), (.04, -.08), (.075, -.03), (.075, .055)], .006, 0, mat='odpaint', dens=.9, share=False, sides=(1, 0)):
			q.V = q.V @ rotm('y', -math.pi / 2).T + A(0, 1.17, .262); P.append(skin(q, 'Chest'))
		P.append(skin(tube('handle', (0, 1.23, .266), (0, .95, .245), .0125, n=5, caps=(False, True), mat='wood'), 'Chest'))
		P += canteen(side, 163, .915, -.006, 'canvas')
		ob('bayonet', 262, .90, (.036, .26, .022), 'blackmetal', taper=(.8, .96), roll=.08)
	else:
		for s in (1, -1): P += strap(side, 'strap', 'leather', .03, x0=.075, x1=.09, xb=.012, yb=1.06, s=s)
		P.append(roll('roll', 1.37, .195, .058, .35, 'splinter'))
		P.append(rbox_loft('messkit', [(.09, .05, .03, 0), (.078, .069, .045, 0), (-.088, .062, .040, 0)], (0, 1.225, .178), mat='greypaint'))
		be('bread', 151, .905, (.20, .19, .05), 'canvas', nx=3)
		P += canteen(side, 151, .895, .044, 'wool', h=.17, w=.056, d=.036)
		q = tube('gascan', (0, -.13, 0), (0, .13, 0), .055, n=10, mat='greypaint'); q.V = q.V @ rotm('z', 1.12).T @ rotm('y', -.35).T + A(-.098, .945, .186); P.append(skin(q, 'Hips'))
		ob('bayonet', 268, .88, (.034, .27, .024), 'blackmetal', taper=(.8, .96), roll=.06)
	if role in ('rifleman', 'sniper', 'grenadier'):
		if us:
			for a in (27, 51, -27, -51, -75)[::2 if role == 'grenadier' else 1]: be('pouch', a, .988, (.060, .08, .028), 'web', nx=1)
		else:
			for a in ((38, 55) if role == 'grenadier' else (24, 41, 58, -24, -41, -58)): be('pouch', a, .985, (.04, .08, .034), 'leather', nx=1)
	if role == 'lmg':
		if us:
			for a in (21, 47, -21, -47, -74): be('magpouch', a, .972, (.070, .135, .038), 'web', nx=1)
		else:
			for a in (-38, 38): be('toolpouch', a, .985, (.095, .085, .036), 'leather')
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
			be('bag', -108, .895, (.2, .20, .065), 'canvas', nx=3); P.append(bagstrap(side, -1))
		else:
			for a in (-10, 9):
				p, n = surf(side, a, 1.0, .026)
				P.append(skin(loft('stick', [ring(p + A(.02 * (a > 0), y, 0), r, 6, (0, -1, 0)) for y, r in ((.12, .029), (.045, .031), (.04, .012), (-.12, .011))], True, True, mat='greypaint', dens=.9), 'Hips'))
			be('bag', -100, .905, (.18, .19, .06), 'canvas', nx=3); P.append(bagstrap(side, -1))
	if role == 'medic':
		be('medbag', -100, .90, (.19, .19, .07), 'canvas' if us else 'leather', nx=3); P.append(bagstrap(side, -1))
		for a in (35, -35): be('toolpouch', a, .985, (.095, .085, .036), web)
		P += armband()
	if role == 'sniper':
		P += scrim(side, rnd); be('bino', 0, 1.215, (.15, .11, .055), 'leather', bone='Chest', off=.004, taper=(.88, .9)); P.append(ribbon('sling', [(surf_x(side, .06, 1.265, 1, .03)[0], A(.2, 0, -1)), (surf_x(side, .075, 1.36, 1, .018)[0], A(.2, .1, -1)), (surf_x(side, .080, 1.455, 1, .018)[0], A(.2, .4, -1)), (A(.078, 1.518, -.02), A(.3, 1, -.3))], .018, 'leather', torso_w))
	return P


ROLES = ('rifleman', 'lmg', 'grenadier', 'medic', 'sniper')
if __name__ == '__main__':
	for s in ('us', 'de'):
		for r in ROLES:
			P = soldier(s, r); V = np.concatenate([p.V for p in P]); print(s, r, sum(len(p.F) for p in P), V.min(0).round(3), V.max(0).round(3))
	c = {}
	for p in soldier('us', 'rifleman'): c[p.region] = c.get(p.region, 0) + len(p.F)
	print(c)
