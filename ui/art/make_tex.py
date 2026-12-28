"""Makes the metal, wood and paper textures for the UI. Run: python3 make_tex.py"""
import numpy as np, os
from PIL import Image, ImageFilter, ImageDraw
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex")
rng = np.random.default_rng(7)

def noise(h, w, cy, cx):
	"""Periodic smooth noise, cy by cx cells, 0..1"""
	g = rng.random((cy, cx))
	y = np.arange(h) / h * cy; x = np.arange(w) / w * cx
	y0 = y.astype(int); x0 = x.astype(int)
	fy = y - y0; fx = x - x0; fy = (fy * fy * (3 - 2 * fy))[:, None]; fx = (fx * fx * (3 - 2 * fx))[None, :]
	y1 = (y0 + 1) % cy; x1 = (x0 + 1) % cx
	a = g[np.ix_(y0, x0)]; b = g[np.ix_(y0, x1)]; c = g[np.ix_(y1, x0)]; d = g[np.ix_(y1, x1)]
	return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def fbm(h, w, cy, cx, n=4):
	s = np.zeros((h, w)); a = 1.0; t = 0
	for i in range(n):
		s += a * noise(h, w, min(cy * 2**i, h), min(cx * 2**i, w)); t += a; a *= 0.55
	return s / t

def save(name, rgb, alpha=None):
	a = np.clip(rgb, 0, 255).astype(np.uint8)
	if alpha is not None: a = np.dstack([a, np.clip(alpha, 0, 255).astype(np.uint8)])
	Image.fromarray(a).save(os.path.join(OUT, name + ".png"))

def col(c, f): return np.array(c, float)[None, None, :] * f[..., None]
def mix(a, b, m): return a * (1 - m[..., None]) + b * m[..., None]

def paint(h, w, base, metal=(150, 148, 138), wear=0.0):
	"""Painted steel: soft blotches, streaks, grain, chips down to bare metal."""
	f = 0.80 + 0.28 * fbm(h, w, 3, 3) + 0.10 * (fbm(h, w, 2, max(8, w // 10), 2) - .5) + 0.09 * (rng.random((h, w)) - .5)
	r = col(base, f)
	n = fbm(h, w, max(4, h // 16), max(4, w // 16), 4)
	chips = np.clip((n - (0.735 - wear)) * 30, 0, 1)
	edge = np.clip((np.roll(n, 1, 0) - (0.72 - wear)) * 30, 0, 1)
	r = mix(r, r * 0.55, np.clip(edge - chips, 0, 1) * 0.8)
	return mix(r, col(metal, 0.62 + 0.4 * f * rng.uniform(.9, 1.1, (h, w))), chips * 0.75)

def rrdist(h, w, r):
	"""Distance inside a rounded rectangle, pixels from the edge; negative outside"""
	y, x = np.mgrid[0:h, 0:w] + 0.5
	qx = np.abs(x - w / 2) - (w / 2 - r); qy = np.abs(y - h / 2) - (h / 2 - r)
	return -(np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r)

def light(h, w):
	"""+1 on top-left faces, -1 on bottom-right faces"""
	y, x = np.mgrid[0:h, 0:w] + 0.5
	l, t, r, b = x, y, w - x, h - y
	m = np.minimum(np.minimum(l, t), np.minimum(r, b))
	return np.where(m == t, 1.0, np.where(m == l, 0.6, np.where(m == b, -1.0, -0.6)))

def plate(name, h, w, base, r=6, bevel=5, up=1.0, glow=None, hole=None, wear=0.04):
	d = rrdist(h, w, r); L = light(h, w)
	p = paint(h, w, base, wear=wear)
	y = np.linspace(1.12, 0.86, h)[:, None] if up > 0 else np.linspace(0.82, 1.0, h)[:, None]
	p = p * y[..., None]
	band = np.clip((bevel + 2 - d) / 1.5, 0, 1)
	p = np.clip(p * (1 + band * L * 0.62 * up)[..., None] + (band * np.maximum(L * up, 0) * 26)[..., None], 0, 255)
	# worn bright line where the bevel breaks
	ln = np.exp(-((d - bevel - 2) / 0.9) ** 2) * (0.25 + 0.6 * fbm(h, w, 6, 6)) * np.clip(L * up + .4, 0, 1)
	p = mix(p, np.full_like(p, 205.0), ln * 0.6)
	if glow is not None: p = mix(p, np.array(glow, float) * np.ones_like(p), np.clip(1 - np.abs(d - bevel - 4) / 3, 0, 1) * 0.85)
	p = mix(p, np.zeros_like(p) + 8, np.clip(2.2 - d, 0, 1))
	a = np.clip(d + 0.5, 0, 1) * 255
	if hole:
		inn = np.clip((d - hole) / 1.0, 0, 1); a = a * (1 - inn)
		sh = np.clip(1 - np.abs(d - hole + 1.5) / 2.5, 0, 1)
		p = p * (1 - 0.65 * sh)[..., None]
		# soft shadow falling inside the hole
		a = np.maximum(a, np.where(d > hole, np.clip(1 - (d - hole) / 9, 0, 1) ** 1.6 * 130, 0)); p = np.where((d > hole)[..., None], 0, p)
	save(name, p, a)

OLIVE = (92, 95, 64); STEEL = (112, 114, 110); DARK = (58, 61, 50)
save("steel_olive", paint(512, 512, OLIVE, wear=-0.085))
save("steel_dark", paint(512, 512, (54, 57, 47), wear=-0.085))
plate("frame", 120, 120, STEEL, r=8, bevel=4, hole=15, wear=0.06)
plate("frame_thin", 80, 80, STEEL, r=5, bevel=2, hole=8, wear=0.05)
for n, b, u, g in [("btn", (104, 108, 74), 1, None), ("btn_hover", (128, 131, 90), 1, None), ("btn_down", (70, 72, 50), -1, None),
	("btn_on", (112, 100, 56), -1, (250, 178, 62)), ("btn_off", (74, 75, 66), 1, None)]:
	plate(n, 72, 120, b, r=6, bevel=4, up=u, glow=g, wear=-.5)
# inset screen
h = w = 96; d = rrdist(h, w, 6); L = light(h, w)
v = 19 + 5 * fbm(h, w, 4, 4) + 2 * rng.random((h, w)); p = np.dstack([v * 0.95, v * 1.1, v * 0.86])
p *= (1 - 0.6 * np.clip(1 - (d - 4) / 12, 0, 1))[..., None]
rim = np.clip(4.5 - d, 0, 1); p = mix(p, col(STEEL, 0.62 - 0.42 * L), rim)
save("inset", p, np.clip(d + .5, 0, 1) * 255)
# slider groove
h, w = 22, 80; d = rrdist(h, w, 8); L = light(h, w)
p = np.zeros((h, w, 3)) + np.array([14, 15, 12]); p = mix(p, col(STEEL, 0.7 - 0.45 * L), np.clip(3 - d, 0, 1)); save("groove", p, np.clip(d + .5, 0, 1) * 255)
# slider handles
for n, b in [("handle", (150, 150, 140)), ("handle_hot", (196, 190, 164))]:
	h, w = 44, 30; d = rrdist(h, w, 5); L = light(h, w)
	p = paint(h, w, b, wear=0.02); x = np.abs(np.arange(w) - w / 2 + .5)[None, :]
	p = p * (1.12 - 0.35 * (x / 15) ** 2)[..., None]
	p *= (1 + np.clip(5 - d, 0, 1) * L * 0.5)[..., None]
	for gx in (8, 11, 18, 21): p[9:35, gx] *= 0.45; p[9:35, gx + 1] *= 1.25
	p[7:37, 14:16] = [236, 160, 48]; p = mix(p, np.zeros_like(p) + 8, np.clip(1.8 - d, 0, 1)); save(n, p, np.clip(d + .5, 0, 1) * 255)
# rivet, lamps
def dome(name, s, base, glow=0.0, ring=True):
	y, x = np.mgrid[0:s, 0:s] + .5; c = s / 2; r = np.hypot(x - c, y - c); R = c - 2.5
	nx = (x - c) / R; ny = (y - c) / R; nz = np.sqrt(np.clip(1 - nx**2 - ny**2, 0, 1)); l = np.clip(-0.5 * nx - 0.6 * ny + 0.62 * nz, 0, 1)
	p = col(base, 0.35 + 0.85 * l + glow * nz) + (np.clip(l, 0, 1) ** 18 * 150)[..., None]
	if ring: p = mix(p, np.zeros_like(p) + 10, np.clip(r - R + 1.2, 0, 1))
	save(name, p, np.clip(c - r, 0, 1) * 255)
dome("rivet", 18, (138, 138, 126)); dome("lamp_amber", 26, (255, 166, 46), 0.5); dome("lamp_off", 26, (74, 62, 44))
dome("lamp_green", 26, (120, 205, 84), 0.4); dome("lamp_red", 26, (230, 62, 40), 0.45)
# glow sprite, vignette, scope mask
y, x = np.mgrid[0:128, 0:128]; r = np.hypot(x - 63.5, y - 63.5) / 64
save("glow", np.full((128, 128, 3), 255.0), np.clip(1 - r, 0, 1) ** 2.2 * 255)
y, x = np.mgrid[0:256, 0:256]; r = np.hypot((x - 127.5) / 128, (y - 127.5) / 128)
save("vignette", np.full((256, 256, 3), 255.0), np.clip((r - 0.62) / 0.75, 0, 1) ** 1.5 * 255)
y, x = np.mgrid[0:1024, 0:1024]; r = np.hypot(x - 511.5, y - 511.5)
save("scope", np.zeros((1024, 1024, 3)), np.clip((r - 440) / 60, 0, 1) ** 1.4 * 200 + np.clip(r - 492, 0, 1) * 55)
# paper
f = 0.86 + 0.16 * fbm(512, 512, 3, 3, 5) + 0.05 * (rng.random((512, 512)) - .5); p = col((206, 194, 158), f)
st = np.clip((fbm(512, 512, 4, 4, 3) - .6) * 5, 0, 1); p = mix(p, p * np.array([.86, .78, .66]), st * .6)
for k in (171, 341):
	for ax in (0, 1):
		dd = np.abs(np.arange(512) - k); m = np.exp(-(dd / 2.0) ** 2); m = m[:, None] if ax == 0 else m[None, :]
		p *= (1 - 0.13 * m * np.ones((512, 512)))[..., None]; m2 = np.exp(-((np.arange(512) - k - 4) / 3.) ** 2); m2 = m2[:, None] if ax == 0 else m2[None, :]
		p *= (1 + 0.06 * m2 * np.ones((512, 512)))[..., None]
save("paper", p)
# wooden table planks
H, W = 512, 1024; p = np.zeros((H, W, 3))
for i in range(4):
	h = H // 4; g = fbm(h, W, 10, 3, 4); g2 = fbm(h, W, 40, 5, 2); t = rng.uniform(.82, 1.1)
	q = col((92, 66, 42), t * (0.62 + 0.42 * g + 0.22 * g2)); yy = np.minimum(np.arange(h), h - 1 - np.arange(h)); q *= np.clip(.25 + yy / 5, .25, 1)[:, None, None]; p[i * h:(i + 1) * h] = q
save("wood", p)
