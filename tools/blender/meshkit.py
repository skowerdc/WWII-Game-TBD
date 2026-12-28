"""Low-poly mesh, atlas, texture painting and GLB helpers for the Boots and Brass models.
Everything is in Godot/glTF space: Y up, -Z forward, metres."""
import json, math, os, struct
import bpy  # must be imported first: provides mathutils
import cv2
import numpy as np
from scipy import ndimage
from mathutils import Vector
from mathutils.bvhtree import BVHTree

A = lambda *a: np.array(a, float)


def unit(v):
	v = np.asarray(v, float)
	return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def smooth(a, b, x):
	t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


def rgb(h):
	return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


# ------------------------------------------------------------------ noise
_perm = np.random.RandomState(5).permutation(512)
_perm = np.concatenate([_perm, _perm, _perm])
_grad = unit(np.random.RandomState(6).normal(size=(512, 3))).astype(np.float32)


def noise3(P, scale=1.0, octaves=1, gain=.5):
	"""Gradient noise, about -1..1, at positions P (...,3)."""
	P = np.asarray(P, np.float32) * scale
	if np.ndim(scale):
		P = P.astype(np.float32)
	out = np.zeros(P.shape[:-1], np.float32)
	amp = 1.0
	for o in range(octaves):
		i = np.floor(P).astype(np.int32)
		f = P - i
		i &= 255
		w = f * f * f * (f * (f * 6 - 15) + 10)
		acc = 0
		for dx in (0, 1):
			for dy in (0, 1):
				for dz in (0, 1):
					g = _grad[_perm[_perm[_perm[(i[..., 0] + dx) & 255] + ((i[..., 1] + dy) & 255)] + ((i[..., 2] + dz) & 255)] & 511]
					d = g[..., 0] * (f[..., 0] - dx) + g[..., 1] * (f[..., 1] - dy) + g[..., 2] * (f[..., 2] - dz)
					ww = (w[..., 0] if dx else 1 - w[..., 0]) * (w[..., 1] if dy else 1 - w[..., 1]) * (w[..., 2] if dz else 1 - w[..., 2])
					acc = acc + d * ww
		out += acc * amp * 1.6
		amp *= gain
		P = P * 2.03 + 17.1
	return out


# ------------------------------------------------------------------ geometry
class Part:
	def __init__(s, region, V, F, uv, size, dens=1.0, mat='', hard=False, bone=None):
		s.region = region; s.V = np.asarray(V, float); s.F = np.asarray(F, int); s.uv = np.asarray(uv, float)
		s.size = size; s.dens = dens; s.mat = mat; s.hard = hard; s.bone = bone; s.W = None; s.node = None; s.smoothkey = None

	def copy(s):
		import copy
		return copy.deepcopy(s)

	def xf(s, fn):
		s.V = np.array([fn(v) for v in s.V]); return s

	def move(s, d):
		s.V = s.V + np.asarray(d, float); return s

	def rot(s, R, about=(0, 0, 0)):
		s.V = (s.V - about) @ np.asarray(R).T + about; return s

	def mirror(s):
		p = s.copy(); p.V[:, 0] *= -1; p.F = p.F[:, ::-1]
		if isinstance(p.bone, str) and p.bone.endswith('.R'): p.bone = p.bone[:-1] + 'L'
		return p


def rotm(ax, ang):
	c, s = math.cos(ang), math.sin(ang)
	return {'x': np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), 'y': np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), 'z': np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[ax]


def loft(region, rings, cap0=False, cap1=False, us=None, size=None, wrap=True, **k):
	"""rings (nr,ns,3). Outward faces when a ring runs counter-clockwise seen from the far end of the path
	(checked and flipped automatically for closed lofts)."""
	R = np.asarray(rings, float); nr, ns = R.shape[:2]
	if wrap: R = np.concatenate([R, R[:, :1]], 1)
	nc = R.shape[1]
	seg = np.linalg.norm(np.diff(R, axis=1), axis=2)
	circ = seg.sum(1).max()
	ln = np.linalg.norm(np.diff(R, axis=0), axis=2).mean(1)
	v = np.concatenate([[0], np.cumsum(ln)]); L = max(v[-1], 1e-6); v = v / L
	if us is None:
		b = seg[np.argmax(seg.sum(1))]; us = np.concatenate([[0], np.cumsum(b)]) / b.sum()
	V = R.reshape(-1, 3); uv = np.stack(np.broadcast_arrays(np.asarray(us)[None, :], v[:, None]), -1).reshape(-1, 2)
	F = []
	for i in range(nr - 1):
		for j in range(nc - 1):
			a, b, c, d = i * nc + j, i * nc + j + 1, (i + 1) * nc + j + 1, (i + 1) * nc + j
			for t in ((a, b, c), (a, c, d)):
				p = V[list(t)]
				if np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) > 1e-10: F.append(t)
	V = list(V); uv = list(uv)
	for on, row in ((cap0, 0), (cap1, nr - 1)):
		if not on: continue
		c = R[row, :ns].mean(0); ci = len(V)
		if not isinstance(on, bool): c = c + np.asarray(on, float)
		V.append(c); uv.append(np.array([.5, float(v[row])]))
		for j in range(nc - 1):
			a, b = row * nc + j, row * nc + j + 1
			F.append((b, a, ci) if row == 0 else (a, b, ci))
	V = np.array(V); F = np.array(F)
	if wrap:
		cen = R[:, :ns].mean(1)
		vol = 0
		for i in range(nr - 1):
			for j in range(ns):
				a, b, c = R[i, j], R[i, j + 1], R[i + 1, j]
				vol += np.dot(np.cross(b - a, c - a), (a + b + c) / 3 - (cen[i] * 2 + cen[i + 1]) / 3)
		if vol < 0: F = F[:, ::-1]
	return Part(region, V, F, uv, size or (circ, L), **k)


def ring(c, r, n, ax=(0, 1, 0), up=(0, 0, -1), sx=1., sy=1., start=0., pw=2.):
	"""Ellipse ring around axis ax; angle 0 points along `up`."""
	ax = unit(ax); u = np.asarray(up, float); u = unit(u - ax * np.dot(u, ax)); s = np.cross(ax, u)
	t = np.linspace(0, 2 * np.pi, n, endpoint=False) + start
	c_, s_ = np.cos(t), np.sin(t)
	if pw != 2: c_, s_ = np.sign(c_) * abs(c_) ** (2 / pw), np.sign(s_) * abs(s_) ** (2 / pw)
	return np.asarray(c, float) + np.outer(c_ * r * sy, u) + np.outer(s_ * r * sx, s)


def tube(region, a, b, r1, r2=None, n=8, caps=(True, True), **k):
	a, b = np.asarray(a, float), np.asarray(b, float); d = b - a
	up = (0, 1, 0) if abs(unit(d)[1]) < .9 else (0, 0, -1)
	return loft(region, [ring(a, r1, n, d, up), ring(b, r1 if r2 is None else r2, n, d, up)], *caps, **k)


def lathe(region, prof, n=10, c=(0, 0), start=0., caps=(True, True), **k):
	"""prof: (z, r) along -Z axis, centre (x, y)."""
	return loft(region, [ring((c[0], c[1], z), r, n, (0, 0, -1), (0, 1, 0), start=start) for z, r in prof], *caps, **k)


def box(region, c, s, R=None, taper=(1, 1), skip=(), **k):
	"""Box whose front is -Z local (outward), unwrapped as a cross: front centre. taper scales the front face."""
	w, h, d = np.asarray(s, float) / 2
	tx, ty = taper
	b = [(-w, h, d), (w, h, d), (w, -h, d), (-w, -h, d)]
	f = [(-w * tx, h * ty, -d), (w * tx, h * ty, -d), (w * tx, -h * ty, -d), (-w * tx, -h * ty, -d)]
	W, H, D = 2 * w, 2 * h, 2 * d
	TW, TH = W + 2 * D, H + 2 * D
	# viewed from the front (-Z looking +Z) +x is on the left, so mirror u
	U = lambda x: (D + w - x) / TW
	Vv = lambda y: (D + h - y) / TH
	V, F, uv = [], [], []
	def quad(ps, us):
		i = len(V); V.extend(ps); uv.extend(us); F.extend([(i, i + 1, i + 2), (i, i + 2, i + 3)])
	if 'f' not in skip: quad([f[0], f[1], f[2], f[3]], [(U(-w), Vv(h)), (U(w), Vv(h)), (U(w), Vv(-h)), (U(-w), Vv(-h))])
	if 't' not in skip: quad([b[0], b[1], f[1], f[0]], [(U(-w), 0), (U(w), 0), (U(w), Vv(h)), (U(-w), Vv(h))])
	if 'b' not in skip: quad([f[3], f[2], b[2], b[3]], [(U(-w), Vv(-h)), (U(w), Vv(-h)), (U(w), 1), (U(-w), 1)])
	if 'l' not in skip: quad([b[0], f[0], f[3], b[3]], [(1, Vv(h)), (U(-w), Vv(h)), (U(-w), Vv(-h)), (1, Vv(-h))])
	if 'r' not in skip: quad([f[1], b[1], b[2], f[2]], [(U(w), Vv(h)), (0, Vv(h)), (0, Vv(-h)), (U(w), Vv(-h))])
	if 'k' not in skip and k.pop('back', False): quad([b[1], b[0], b[3], b[2]], [(U(w), Vv(h)), (U(-w), Vv(h)), (U(-w), Vv(-h)), (U(w), Vv(-h))])
	k.pop('back', None)
	V = np.array(V)
	cen = V.mean(0); F = np.array(F)
	for i, t in enumerate(F):
		p = V[t]
		if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), p.mean(0) * (1, 1, 1)) < 0: F[i] = t[::-1]
	k.setdefault('hard', True)
	p = Part(region, V, F, uv, (TW, TH), **k); p.depth = D
	if R is not None: p.V = p.V @ np.asarray(R).T
	return p.move(c)


def disc(region, c, r, n, ax, start=0., **k):
	"""Flat round cap facing ax with its own planar texture."""
	up = (0, 1, 0) if abs(ax[1]) < .9 else (0, 0, -1); R = ring(c, r, n, ax, up, start=start); V = np.concatenate([R, [np.asarray(c, float)]]); t = np.linspace(0, 2 * np.pi, n, endpoint=False) + start
	F = np.array([(i, (i + 1) % n, n) for i in range(n)]); q = V[F[0]]
	if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), np.asarray(ax, float)) < 0: F = F[:, ::-1]
	uv = np.concatenate([np.stack([.5 + .5 * np.sin(t), .5 - .5 * np.cos(t)], 1), [[.5, .5]]]); return Part(region, V, F, uv, (2 * r, 2 * r), hard=True, **k)


def earclip(P):
	P = np.asarray(P, float); n = len(P); idx = list(range(n)); T = []
	ar = sum(P[i][0] * P[(i + 1) % n][1] - P[(i + 1) % n][0] * P[i][1] for i in range(n))
	if ar < 0: idx.reverse()
	cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
	g = 0
	while len(idx) > 3 and g < 9999:
		g += 1; best = None
		for i in range(len(idx)):
			a, b, c = idx[i - 1], idx[i], idx[(i + 1) % len(idx)]
			if cr(P[a], P[b], P[c]) <= 1e-12: continue
			if any(cr(P[a], P[b], P[q]) >= 0 and cr(P[b], P[c], P[q]) >= 0 and cr(P[c], P[a], P[q]) >= 0 for q in idx if q not in (a, b, c)): continue
			q = np.linalg.norm(P[a] - P[c])
			if best is None or q < best[0]: best = (q, i, (a, b, c))
		if best is None: break
		T.append(best[2]); idx.pop(best[1])
	T.append(tuple(idx)); return T


def slab(region, poly, hw, bevel=.004, x=0., dens=1., mat='', share=True, sides=(1, 1), rimdens=None, rounded=False):
	"""Side silhouette poly [(z, y)...] extruded along X with half width hw (number or function of z, y) and chamfer."""
	P = np.asarray(poly, float); n = len(P)
	ar = sum(P[i][0] * P[(i + 1) % n][1] - P[(i + 1) % n][0] * P[i][1] for i in range(n))
	if ar < 0: P = P[::-1]
	e = unit(np.roll(P, -1, 0) - P); no = np.stack([e[:, 1], -e[:, 0]], 1)
	m = no + np.roll(no, 1, 0); m = m / np.maximum((m * no).sum(1, keepdims=True), .45)
	# never bevel past the middle of a thin section
	b_ = np.full((n, 1), float(bevel))
	for i in range(n):
		for j in range(n):
			if i in (j, (j + 1) % n): continue
			q0, q1 = P[j], P[(j + 1) % n]; t = np.clip((P[i] - q0) @ (q1 - q0) / max((q1 - q0) @ (q1 - q0), 1e-12), 0, 1); b_[i] = min(b_[i, 0], .40 * np.linalg.norm(P[i] - q0 - t * (q1 - q0)))
	In = P - m * b_
	f = hw if callable(hw) else (lambda z, y: hw)
	w = np.array([f(*q) for q in P])
	mk = lambda Q, xx: np.stack([np.zeros(n) + xx + x, Q[:, 1], Q[:, 0]], 1)
	out = []
	lo = P.min(0); hi = P.max(0); S = hi - lo
	T = earclip(In)
	uvs = np.stack([(In[:, 0] - lo[0]) / S[0], (hi[1] - In[:, 1]) / S[1]], 1)
	for sgn, on in ((1, sides[0]), (-1, sides[1])):
		if not on: continue
		V = mk(In, sgn * w); F = np.array(T)
		nn = np.cross(V[F[0, 1]] - V[F[0, 0]], V[F[0, 2]] - V[F[0, 0]])
		if nn[0] * sgn < 0: F = F[:, ::-1]
		p = Part(region + ('_s' if share or sgn > 0 else '_t'), V, F, uvs, (S[0], S[1]), dens, mat); p.smoothkey = region; out.append(p)
	rings = [mk(In, -w), mk(P, -w + bevel), mk(P, w - bevel), mk(In, w)] if bevel > 0 else [mk(P, -w), mk(P, w)]
	if rounded: q = .293 * bevel; Mi = P - m * .293 * b_; rings = [mk(In, -w), mk(Mi, -w + q), mk(P, -w + bevel), mk(P, w - bevel), mk(Mi, w - q), mk(In, w)]
	r = loft(region + '_r', np.array(rings), dens=(rimdens or dens), mat=mat)
	r.smoothkey = region; out.append(r)
	return out


# ------------------------------------------------------------------ atlas
class Atlas:
	def __init__(s, w, h, pad=3):
		s.w, s.h, s.pad = w, h, pad; s.reg = {}; s.src = {}

	def add(s, parts):
		for p in parts:
			if p.region not in s.src: s.src[p.region] = p

	def pack(s, keep=None):
		"""keep: json file with a saved layout. It is reused while every region is still in it, so rebuilt models and
		textures always match even when Godot has only re-imported one of them."""
		if keep and os.path.exists(keep):
			d = json.load(open(keep))
			if set(d['reg']) == set(s.src) and [d['w'], d['h']] == [s.w, s.h]: s.reg = {k: tuple(v) for k, v in d['reg'].items()}; s.ppm = d['ppm']; return s
		s._pack()
		if keep: json.dump({'w': s.w, 'h': s.h, 'ppm': s.ppm, 'reg': s.reg}, open(keep, 'w'))
		return s

	def _pack(s):
		best = (0, None); rs = np.random.RandomState(2)
		for t in range(60):  # random orders, keep the densest packing
			s.key = None if t == 0 else {k: math.exp(rs.normal() * .35) for k in s.src}
			lo, hi = best[0], 8000.
			if lo and not s._try(lo * 1.002): continue
			lo = max(lo, 20.)
			for _ in range(16):
				m = math.sqrt(lo * hi)
				if s._try(m): lo = m
				else: hi = m
			if lo > best[0]: best = (lo, s.key)
		s.key = best[1]; s._try(best[0]); s.ppm = best[0]
		return s

	def _try(s, ppm):
		it = []
		for k, p in s.src.items():
			w = max(4, int(p.size[0] * ppm * p.dens)); h = max(4, int(p.size[1] * ppm * p.dens))
			it.append((k, min(w, s.w - 2 * s.pad) + 2 * s.pad, min(h, s.h - 2 * s.pad) + 2 * s.pad))
		it.sort(key=lambda t: (-t[2] * (s.key[t[0]] if s.key else 1), -t[1]))
		sky = np.zeros(s.w, int); reg = {}
		for k, w, h in it:
			c = np.lib.stride_tricks.sliding_window_view(sky, w).max(1)
			x = int(np.argmin(c)); y = int(c[x])
			if y + h > s.h: return False
			sky[x:x + w] = y + h; reg[k] = (x + s.pad, y + s.pad, w - 2 * s.pad, h - 2 * s.pad)
		s.reg = reg; return True

	def uv(s, p):
		x, y, w, h = s.reg[p.region]
		return (np.array([x, y]) + p.uv * [w, h]) / [s.w, s.h]

	def raster(s):
		H, W = s.h, s.w
		s.P = np.zeros((H, W, 3), np.float32); s.N = np.zeros((H, W, 3), np.float32); s.mask = np.zeros((H, W), bool)
		s.edge = np.full((H, W), 1.0, np.float32)
		for k, p in s.src.items():
			no = normals([p])[0]; uv = s.uv(p) * [W, H] - .5
			for t in p.F:
				q = uv[t]; x0, y0 = np.maximum(np.floor(q.min(0) - 1).astype(int), 0); x1 = min(int(q[:, 0].max()) + 2, W); y1 = min(int(q[:, 1].max()) + 2, H)
				d = (q[1, 0] - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (q[1, 1] - q[0, 1])
				if abs(d) < 1e-6: continue
				X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
				b = ((X - q[0, 0]) * (q[2, 1] - q[0, 1]) - (Y - q[0, 1]) * (q[2, 0] - q[0, 0])) / d
				c = ((q[1, 0] - q[0, 0]) * (Y - q[0, 1]) - (q[1, 1] - q[0, 1]) * (X - q[0, 0])) / d
				a = 1 - b - c; e = .02
				m = (a >= -e) & (b >= -e) & (c >= -e)
				w = np.stack([a, b, c], -1)[m]
				s.P[Y[m], X[m]] = w @ p.V[t]; s.N[Y[m], X[m]] = w @ no[t]; s.mask[Y[m], X[m]] = True
		s.N = unit(s.N).astype(np.float32)
		i = ndimage.distance_transform_edt(~s.mask, return_distances=False, return_indices=True)
		s.near = i
		s.P = s.P[i[0], i[1]]; s.N = s.N[i[0], i[1]]
		return s

	def hard_edges(s, parts, ang=35):
		"""Distance in metres (at 3D scale) from each texel to the nearest convex hard edge of the mesh."""
		E = {}
		for p in parts:
			for t in p.F:
				n = unit(np.cross(p.V[t[1]] - p.V[t[0]], p.V[t[2]] - p.V[t[0]])); c = p.V[t].mean(0)
				for i in range(3):
					a, b = tuple(np.round(p.V[t[i]], 5)), tuple(np.round(p.V[t[(i + 1) % 3]], 5))
					E.setdefault((min(a, b), max(a, b)), []).append((n, c))
		out = []
		for (a, b), l in E.items():
			if len(l) == 2 and np.dot(l[0][0], l[1][0]) < math.cos(math.radians(ang)) and np.dot(l[0][0], l[1][1] - l[0][1]) < 0: out.append((a, b))
		return np.array(out).reshape(-1, 2, 3)


def seg_dist(P, S):
	d = np.full(P.shape[:-1], 9., np.float32)
	for a, b in S:
		ab = b - a; t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
		d = np.minimum(d, np.linalg.norm(P - a - t[..., None] * ab, axis=-1))
	return d


def normals(parts):
	"""Smooth normals, merged by position within one region/smoothkey; hard parts are flat."""
	acc = {}
	res = []
	for pi, p in enumerate(parts):
		key = p.smoothkey or pi
		for t in p.F:
			q = p.V[t]; n = np.cross(q[1] - q[0], q[2] - q[0]); l = np.linalg.norm(n)
			if l < 1e-14: continue
			n = n / l
			for i in range(3):
				e1, e2 = unit(q[(i + 1) % 3] - q[i]), unit(q[(i + 2) % 3] - q[i]); an = math.acos(np.clip(e1 @ e2, -1, 1))
				if p.hard: acc.setdefault((pi, *np.round(q[i], 5)), []).append(n * an); continue
				k = (key, *np.round(q[i], 5)); acc[k] = acc.get(k, 0) + n * an
	for pi, p in enumerate(parts):
		key = p.smoothkey or pi; N = np.zeros_like(p.V)
		for t in p.F:
			q = p.V[t]; n = unit(np.cross(q[1] - q[0], q[2] - q[0]))
			for i in range(3):
				if p.hard:  # smooth only across edges softer than about 40 degrees
					l = acc.get((pi, *np.round(q[i], 5)))
					if l: N[t[i]] = unit(sum((m for m in l if unit(m) @ n > .76), np.zeros(3)) + n * 1e-6)
					continue
				k = (key, *np.round(q[i], 5))
				if k in acc: N[t[i]] = unit(acc[k])
		z = np.linalg.norm(N, axis=1) < .5; N[z] = (0, 1, 0)
		res.append(N)
	return res


def bake_ao(at, parts, step=4, rays=40, dist=.35, extra=None):
	V = []; F = []
	for p in parts:
		o = len(V); V += [Vector(v) for v in p.V]; F += [tuple(int(i) + o for i in t) for t in p.F]
	bv = BVHTree.FromPolygons(V, F)
	rs = np.random.RandomState(1); D = unit(rs.normal(size=(rays, 3)))
	h, w = at.h // step, at.w // step
	out = np.ones((h, w), np.float32)
	P = at.P[step // 2::step, step // 2::step]; N = at.N[step // 2::step, step // 2::step]
	near = cv2.dilate(at.mask.astype(np.uint8), np.ones((step * 2 + 1,) * 2))[step // 2::step, step // 2::step] > 0
	for y, x in zip(*np.nonzero(near)):
		n = N[y, x]; o = Vector((P[y, x] + n * .004).tolist()); d = unit(D + n * 1.02); a = 0.
		for r in d:
			hit = bv.ray_cast(o, Vector(r.tolist()), dist)
			if hit[3] is not None: a += 1 - (hit[3] / dist) ** .7
		out[y, x] = 1 - a / rays
	out = cv2.GaussianBlur(out, (0, 0), .8)
	return cv2.resize(out, (at.w, at.h), interpolation=cv2.INTER_CUBIC).clip(0, 1)


def normal_map(at, height, strength=1.0):
	"""Tangent space normal map from a height field in metres, using the real 3D size of each texel."""
	out = np.zeros((at.h, at.w, 3), np.float32); out[..., 2] = 1
	for k, (x, y, w, h) in at.reg.items():
		x0, y0, x1, y1 = max(x - 2, 0), max(y - 2, 0), min(x + w + 2, at.w), min(y + h + 2, at.h)
		H = height[y0:y1, x0:x1]; P = at.P[y0:y1, x0:x1]
		if min(H.shape) < 5: continue
		mx = np.median(np.linalg.norm(np.diff(P[2:-2, 2:-2], axis=1), axis=2)) if 1 else 0
		my = np.median(np.linalg.norm(np.diff(P[2:-2, 2:-2], axis=0), axis=2))
		base = 1 / (at.ppm * at.src[k].dens); mx = mx if mx > base * .2 else base; my = my if my > base * .2 else base
		gx = cv2.Sobel(H, cv2.CV_32F, 1, 0, ksize=3) / 8 / mx; gy = cv2.Sobel(H, cv2.CV_32F, 0, 1, ksize=3) / 8 / my
		out[y0:y1, x0:x1, 0] = -gx * strength; out[y0:y1, x0:x1, 1] = gy * strength
	return unit(out)


def save_png(path, img):
	"""img float 0..1 RGB, written atomically."""
	im = (np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)
	cv2.imwrite(path + '.tmp.png', im[..., ::-1] if im.ndim == 3 else im); os.replace(path + '.tmp.png', path)


def dilate(at, img):
	i = at.near; return img[i[0], i[1]]


# ------------------------------------------------------------------ GLB
def write_glb(path, nodes, images, bones=None, images2=None):
	"""nodes: [{name, parts, at, mats:(index)}|{name, pos}]. images: {albedo, orm, normal} file names relative to the glb.
	bones: [(name, parent index or -1, position)]. Parts carry W = (joints Nx4, weights Nx4)."""
	bin_ = bytearray(); bv = []; ac = []; ims = [images] + ([images2] if images2 else [])
	def acc(arr, ct, ty, target=None, mm=False):
		while len(bin_) % 4: bin_.append(0)
		b = arr.tobytes(); bv.append({'buffer': 0, 'byteOffset': len(bin_), 'byteLength': len(b), **({'target': target} if target else {})}); bin_.extend(b)
		a = {'bufferView': len(bv) - 1, 'componentType': ct, 'count': len(arr), 'type': ty}
		if mm: a['min'] = [float(x) for x in arr.min(0)]; a['max'] = [float(x) for x in arr.max(0)]
		ac.append(a); return len(ac) - 1
	root = os.path.splitext(os.path.basename(path))[0]
	N = [{'name': root, 'children': []}]; meshes = []; skins = []
	if bones:
		for i, (n, par, pos) in enumerate(bones):
			pp = np.array(bones[par][2]) if par >= 0 else np.zeros(3)
			N.append({'name': n, 'translation': [float(x) for x in (np.array(pos) - pp)]})
			if par >= 0: N[par + 1].setdefault('children', []).append(i + 1)
			else: N[0]['children'].append(i + 1)
		ib = np.tile(np.eye(4, dtype=np.float32), (len(bones), 1, 1))
		for i, b in enumerate(bones): ib[i, 3, :3] = -np.array(b[2])
		skins.append({'joints': list(range(1, len(bones) + 1)), 'inverseBindMatrices': acc(ib.reshape(-1, 16), 5126, 'MAT4'), 'skeleton': 1})
	tris = 0
	for nd in nodes:
		n = {'name': nd['name']}; pos = np.array(nd.get('pos', (0, 0, 0)), float)
		if np.abs(pos).max() > 0: n['translation'] = pos.tolist()
		if 'parts' in nd:
			groups = [(nd['at'], 0, nd['parts'])] if not images2 else [(a, i, q) for i, a in enumerate(nd['at']) for q in [[p for p in nd['parts'] if p.region in a.reg]] if q]; prims = []
			for at, mi, ps in groups:
				no = normals(ps); Vs, Ns, Us, Fs, Js, Ws = [], [], [], [], [], []; o = 0; seen = {}
				for p, nn in zip(ps, no):
					uv = at.uv(p); mp = []
					for i in range(len(p.V)):
						key = (*np.round(p.V[i], 5), *np.round(nn[i], 3), *np.round(uv[i], 5), *(p.W[0][i] if p.W else ()))
						if key not in seen:
							seen[key] = len(Vs); Vs.append(p.V[i] - pos); Ns.append(nn[i]); Us.append(uv[i])
							if p.W: Js.append(p.W[0][i]); Ws.append(p.W[1][i])
						mp.append(seen[key])
					Fs += [[mp[i] for i in t] for t in p.F if len({mp[i] for i in t}) == 3]
				F = np.array(Fs, np.uint32 if len(Vs) > 65535 else np.uint16); tris += len(F)
				at_ = {'POSITION': acc(np.array(Vs, np.float32), 5126, 'VEC3', 34962, True), 'NORMAL': acc(unit(np.array(Ns)).astype(np.float32), 5126, 'VEC3', 34962), 'TEXCOORD_0': acc(np.array(Us, np.float32), 5126, 'VEC2', 34962)}
				if Js: at_['JOINTS_0'] = acc(np.array(Js, np.uint16), 5123, 'VEC4', 34962); at_['WEIGHTS_0'] = acc(np.array(Ws, np.float32), 5126, 'VEC4', 34962)
				prims.append({'attributes': at_, 'indices': acc(F.reshape(-1), 5123 if F.dtype == np.uint16 else 5125, 'SCALAR', 34963), 'material': mi})
			meshes.append({'name': root + '_' + nd['name'], 'primitives': prims})
			n['mesh'] = len(meshes) - 1
			if Js: n['skin'] = 0
		N.append(n); N[0]['children'].append(len(N) - 1)
	g = {'asset': {'version': '2.0', 'generator': 'Boots and Brass meshkit'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': N, 'meshes': meshes, 'accessors': ac, 'bufferViews': bv,
		'materials': [{'name': im['name'], 'pbrMetallicRoughness': {'baseColorTexture': {'index': 3 * k}, 'metallicRoughnessTexture': {'index': 3 * k + 1}, 'metallicFactor': 1., 'roughnessFactor': 1.}, 'occlusionTexture': {'index': 3 * k + 1}, 'normalTexture': {'index': 3 * k + 2}} for k, im in enumerate(ims)],
		'textures': [{'source': i, 'sampler': 0} for i in range(3 * len(ims))], 'samplers': [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 10497, 'wrapT': 10497}],
		'images': [{'uri': im[k]} for im in ims for k in ('albedo', 'orm', 'normal')]}
	if skins: g['skins'] = skins
	while len(bin_) % 4: bin_.append(0)
	g['buffers'] = [{'byteLength': len(bin_)}]
	js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
	with open(path + '.tmp', 'wb') as f:
		f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(bin_), 0x004E4942) + bin_)
	os.replace(path + '.tmp', path)
	return tris
