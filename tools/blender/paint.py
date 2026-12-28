"""Texture painting on an Atlas: cloth weave and folds, seams, pockets, leather, painted metal, wood, skin, flesh.
Look: crisp and clean, light upper edges and dark creases, muted colours with small team colour accents."""
import cv2
import numpy as np
from meshkit import *


class Reg:
	"""View on one atlas region (with a small margin) with metric coordinates."""
	def __init__(s, C, k, m=2):
		x, y, w, h = C.at.reg[k]; p = C.at.src[k]; s.k = k; s.C = C
		s.sl = (slice(max(y - m, 0), y + h + m), slice(max(x - m, 0), x + w + m)); oy, ox = max(y - m, 0) - y, max(x - m, 0) - x
		s.a, s.h, s.r, s.m = C.alb[s.sl], C.hgt[s.sl], C.rgh[s.sl], C.met[s.sl]; s.P, s.N = C.at.P[s.sl], C.at.N[s.sl]
		s.w_m, s.h_m = p.size; H, W = s.h.shape; s.px = p.size[0] / w
		s.X, s.Y = np.meshgrid((np.arange(W) + ox + .5) / w * p.size[0], (np.arange(H) + oy + .5) / h * p.size[1]); s.X = s.X.astype(np.float32); s.Y = s.Y.astype(np.float32)
		s.rs = np.random.RandomState(abs(hash(k)) % 1000 if 0 else sum(map(ord, k)) * 7 % 9973)

	def mul(s, k): s.a *= k[..., None] if np.ndim(k) == 2 else k

	def mix(s, m, c): s.a[:] = s.a * (1 - m[..., None]) + np.asarray(c, float) * m[..., None]


class Canvas:
	def __init__(s, at):
		s.at = at; s.alb = np.full((at.h, at.w, 3), .3, np.float32); s.hgt = np.zeros((at.h, at.w), np.float32)
		s.rgh = np.full((at.h, at.w), .9, np.float32); s.met = np.zeros((at.h, at.w), np.float32)


def sd_box(X, Y, cx, cy, hw, hh, r=0.):
	dx, dy = abs(X - cx) - hw + r, abs(Y - cy) - hh + r
	return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r


def sd_seg(X, Y, a, b):
	ax, ay = a; bx, by = b; dx, dy = bx - ax, by - ay; t = np.clip(((X - ax) * dx + (Y - ay) * dy) / max(dx * dx + dy * dy, 1e-12), 0, 1)
	return np.hypot(X - ax - t * dx, Y - ay - t * dy), t * np.hypot(dx, dy)


def aa(d, px): return np.clip(.5 - d / px, 0, 1)


def fibres(shape, rs, sx=1., sy=1.):
	n = cv2.GaussianBlur(rs.normal(size=shape).astype(np.float32), (0, 0), sigmaX=max(sx, .01), sigmaY=max(sy, .01)); return n / (n.std() + 1e-6)


def strokes(R, n, place, wrap=True):
	"""Add n cloth folds to the height. place(rs) -> (cx, cy, angle, length, width, amp) in metres, or None."""
	W = R.w_m; H = np.zeros_like(R.h)
	for _ in range(n):
		q = place(R.rs)
		if q is None: continue
		cx, cy, an, l, w, amp = q; bend = R.rs.uniform(-1.6, 1.6); c, s_ = math.cos(an), math.sin(an)
		for ox in ((0, -W, W) if wrap else (0,)):
			if cx + ox < -l or cx + ox > W + l: continue
			dx, dy = R.X - cx - ox, R.Y - cy; s = dx * c + dy * s_; t = -dx * s_ + dy * c; t = t - bend * s * s
			u = np.clip(1 - (s / l) ** 2, 0, 1); ww = w * (.45 + .55 * u); f = np.where(t < 0, np.exp(-(t / ww) ** 2), np.exp(-(t / (ww * .55)) ** 2)) * u
			H = np.maximum(H, f * amp) if amp > 0 else H + f * amp
	H = cv2.GaussianBlur(H, (0, 0), max(.0016 / R.px, .5)); R.h += H; return H


def weave(R, col, kind='wool', var=.05):
	"""Base cloth colour with visible weave."""
	R.a[:] = col; R.r[:] = .93; sh = R.h.shape; px = R.px
	if kind == 'hbt':
		p = .011; z = np.abs(((R.X / p) % 1) - .5) * p; t = np.sin((R.Y + z * 1.0) / .0042 * 2 * np.pi); R.mul(1 + .04 * t + .020 * np.sign(((R.X / p) % 1) - .5)); R.h += t * .00012
	elif kind == 'canvas':
		f = .6 * fibres(sh, R.rs, .5, 2.2) + .6 * fibres(sh, R.rs, 2.2, .5); R.mul(1 + .05 * f); R.h += f * .00012
	else:
		t = np.sin((R.X + R.Y) / .0052 * 2 * np.pi); f = fibres(sh, R.rs, .7, .7); R.mul(1 + .03 * t + .045 * f); R.h += (t * .5 + f) * .0001
	big = noise3(R.P, 9, 3); mid = noise3(R.P + 3, 34, 2); R.mul(1 + var * 1.1 * big + var * .6 * mid)
	R.a[:] = R.a * (1 + np.array([.05, 0, -.06]) * noise3(R.P + 7, 5, 2)[..., None])


def seam(R, X, Y, pts, mask=1., stitch=.005, depth=.0012, col=1.2, width=.0022):
	d = np.full(X.shape, 9., np.float32); L = np.zeros(X.shape, np.float32); o = 0.
	for a, b in zip(pts, pts[1:]):
		e, t = sd_seg(X, Y, a, b); m = e < d; d = np.where(m, e, d); L = np.where(m, o + t, L); o += math.dist(a, b)
	g = np.exp(-(d / width) ** 2) * mask; R.h -= g * depth; R.mul(1 - .42 * g)
	hl = np.exp(-((d - width * 2.1) / width) ** 2) * mask; R.mul(1 + .10 * hl); R.h += hl * depth * .45
	if stitch:
		s = np.exp(-((d - stitch) / .0011) ** 2) * (np.sin(L / .0065 * 2 * np.pi) > -.2) * mask; R.mul(1 + (col - 1) * s)
	return d


def panel(R, X, Y, cx, cy, hw, hh, mask=1., r=.006, raise_=.0025, stitch=True, tone=1.04):
	"""Sewn-on pocket or flap: raised, lit edge, shadow under it."""
	d = sd_box(X, Y, cx, cy, hw, hh, r); px = R.px; i = aa(d, px * 1.5) * mask
	sh = np.exp(-(np.maximum(sd_box(X, Y, cx, cy + .003, hw, hh, r), 0) / .005) ** 2) * (1 - aa(d, px)) * mask; R.mul(1 - .45 * sh)
	R.h += raise_ * smooth(.002, -.003, d) * mask; R.mul(1 + (tone - 1) * i)
	e = np.exp(-((d + .002) / .0022) ** 2) * mask; up = np.clip((cy - Y) / hh, -1, 1); R.mul(1 + e * (.16 + .13 * up))
	if stitch: s = np.exp(-((d + .006) / .0011) ** 2) * (np.sin((X + Y) / .0065 * 2 * np.pi) > -.2) * mask; R.mul(1 - .13 * s)
	return d


def button(R, X, Y, cx, cy, r, col, mask=1., metal=0.):
	d = np.hypot(X - cx, Y - cy); sh = np.exp(-(np.maximum(np.hypot(X - cx, Y - cy - r * .35) - r, 0) / (r * .45)) ** 2) * mask; R.mul(1 - .5 * sh)
	i = aa(d - r, R.px) * mask; R.mix(i, col); l = np.clip(-(X - cx) * .3 - (Y - cy), -r, r) / r; R.mul(1 + i * .45 * l); R.h += .002 * np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)) * mask
	R.m[:] = np.where(i > .5, metal, R.m); R.r[:] = np.where(i > .5, .5, R.r)


def leather(R, col):
	R.a[:] = col; R.r[:] = .55; c = noise3(R.P, 160, 2); b = noise3(R.P, 22, 3); R.mul(1 + .10 * b + .06 * c); R.h += c * .0002 + b * .0005; R.r += .12 * b


def paintmetal(R, col, rust=.5, seed=0.):
	R.a[:] = col; R.r[:] = .72; b = noise3(R.P + seed, 14, 3); f = noise3(R.P + seed, 220, 1); R.mul(1 + .06 * b + .035 * f); R.h += f * .00012; R.r += .06 * b


def chips(R, amount, seed=0., col=(.42, .41, .38), under=(.19, .115, .07)):
	"""Paint chips, amount is a 0..1 field."""
	n = noise3(R.P + seed, 60, 3) * .5 + .5; k = smooth(1.02 - amount * .55, 1.07 - amount * .55, n + .12); R.mix(k * .85, under)
	k2 = smooth(1.10 - amount * .55, 1.14 - amount * .55, n + .12); R.mix(k2 * .8, col); R.m[:] = np.maximum(R.m, k2 * .7); R.h -= k * .0003; return k


def wood(R, col, axis=2, dark=.5):
	S = np.array([1., 1., 1.]) * 60; S[axis] = 2.2; g = noise3(R.P * S, 1, 3); r = np.sin((R.P[..., (axis + 1) % 3] * 170 + g * 2.2 + noise3(R.P * S * .3, 1, 2) * 6)); S2 = np.array([1., 1., 1.]) * 420; S2[axis] = 9
	f = noise3(R.P * S2, 1, 2); R.a[:] = col; R.mul(1 + .13 * r + .15 * g + .11 * f); R.r[:] = .58 + .06 * f; R.h += f * .00012
	R.mix(smooth(.25, .7, noise3(R.P * S * .5 + 9, 1, 2)) * dark * .5, np.asarray(col) * .45)


def skin_base(R, col):
	R.a[:] = col; R.r[:] = .62; n = noise3(R.P, 45, 3); R.a[:] = R.a * (1 + n[..., None] * [.05, .07, .075]); f = fibres(R.h.shape, R.rs, .7, .7); R.mul(1 + .015 * f); R.h += f * .00005


def flesh_paint(R, r):
	"""Raw cut meat: r is 0 at the bone and 1 at the skin."""
	rs = np.random.RandomState(8); X, Y = R.X, R.Y; c = rs.uniform(0, 1, (46, 2)) * [R.w_m, R.h_m]; D = np.sort(np.stack([np.hypot(X - a, Y - b) for a, b in c]), 0); e = D[1] - D[0]
	id_ = np.argmin(np.stack([np.hypot(X - a, Y - b) for a, b in c]), 0); tone = rs.uniform(.7, 1.25, 46)[id_]
	R.a[:] = rgb('5a100d'); R.mul(tone); f = noise3(R.P, 260, 2); R.mul(1 + .22 * f); w = np.exp(-(e / .0011) ** 2); R.mix(w * .40, rgb('8a4a3c')); R.h += .0022 * smooth(0, .004, e) + .0005 * f
	fat = np.exp(-((r - .90 + .03 * noise3(R.P, 60, 2)) / .055) ** 2); R.mix(fat * .75, rgb('8f6446')); R.mix(smooth(.95, .99, r) * .9, rgb('6e2a20')); cl = smooth(.1, .5, noise3(R.P + 5, 40, 3)); R.mix(cl * .7, rgb('2c0505'))
	R.r[:] = .28 + .12 * f; R.m[:] = 0


def bone_paint(R, v):
	"""Bone shaft, v runs from the flesh (0) to the broken end (1)."""
	n = noise3(R.P, 120, 3); R.a[:] = rgb('a89878'); R.mul(1 + .10 * n); R.mix(smooth(.55, .05, v + .15 * n) * .85, rgb('6a1410')); R.mix(smooth(.93, .97, v) * .95, rgb('3a0a08')); R.mix(smooth(.15, .5, noise3(R.P + 9, 50, 3)) * .5, rgb('8a2a1f')); R.r[:] = .4; R.h += n * .0004


def edge_light(R, parts, amt=.22, w=.0035, wear=None):
	"""Clean highlight on convex hard edges."""
	E = R.C.at.hard_edges(parts, 25)
	if not len(E): return np.full(R.h.shape, 9., np.float32)
	d = seg_dist(R.P, E); k = np.exp(-(d / w) ** 2); R.mul(1 + amt * k); return d


def finish(C, ao, relief=1.0, grime=None, topl=.10):
	"""Cavity shading from the height field, ambient occlusion and soft light from above baked into the colour."""
	at = C.at; cav = np.zeros_like(C.hgt)
	for k in at.reg:
		R = Reg(C, k); g = lambda s: cv2.GaussianBlur(R.h, (0, 0), max(s / R.px, .6), borderType=cv2.BORDER_REPLICATE)
		c = np.clip((R.h - g(.007)) / .0016, -1.6, 1.3) * .6 + np.clip((g(.003) - g(.020)) / .004, -1.4, 1.2) * .6; cav[R.sl] = c
	C.cav = cav; C.alb *= (1 + relief * np.where(cav > 0, .11, .28) * cav)[..., None]
	C.alb *= (1 + topl * at.N[..., 1])[..., None]
	a = np.clip(ao, 0, 1); shade = .55 + .45 * smooth(.10, .78, a); C.alb = C.alb * shade[..., None] ** np.array([.95, 1., .97]); C.alb = np.clip(C.alb, .008, .95); return C


def outputs(C, ao, path, strength=1.0):
	at = C.at; nm = normal_map(at, C.hgt, strength); orm = np.stack([.35 + .65 * np.clip(ao * 1.15, 0, 1), np.clip(C.rgh, .12, 1), np.clip(C.met, 0, 1)], -1)
	save_png(path + '_albedo.png', dilate(at, C.alb)); save_png(path + '_orm.png', dilate(at, orm)); save_png(path + '_normal.png', dilate(at, nm) * .5 + .5)
	n = path.split('/')[-1]; return {'name': n, 'albedo': n + '_albedo.png', 'orm': n + '_orm.png', 'normal': n + '_normal.png'}
