"""Makes the grain, shade, paper, scope and vignette textures for the UI. Run: python3 make_tex.py"""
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

y, x = np.mgrid[0:256, 0:256]; r = np.hypot((x - 127.5) / 128, (y - 127.5) / 128)
save("vignette", np.full((256, 256, 3), 255.0), np.clip((r - 0.62) / 0.75, 0, 1) ** 1.5 * 255)
y, x = np.mgrid[0:1024, 0:1024]; r = np.hypot(x - 511.5, y - 511.5); t = np.clip((r - 380) / 88, 0, 1)
save("scope", np.zeros((1024, 1024, 3)), np.maximum((t * t * (3 - 2 * t)) ** 1.6 * 255, np.clip(r - 467, 0, 1) * 255))
n = rng.normal(0, 1, (256, 256)); n = (n + np.roll(n, 1, 0) + np.roll(n, 1, 1)) / 1.7
save("grain", np.full((256, 256, 3), 230.0), np.clip(9 + n * 7, 0, 40))
y, x = np.mgrid[0:128, 0:128]; t = np.clip(1 - np.hypot(x - 63.5, y - 63.5) / 64, 0, 1); save("shade", np.zeros((128, 128, 3)), t * t * (3 - 2 * t) * 255)
# paper
f = 0.86 + 0.16 * fbm(512, 512, 3, 3, 5) + 0.05 * (rng.random((512, 512)) - .5); p = col((206, 194, 158), f)
st = np.clip((fbm(512, 512, 4, 4, 3) - .6) * 5, 0, 1); p = mix(p, p * np.array([.86, .78, .66]), st * .6)
for k in (171, 341):
	for ax in (0, 1):
		dd = np.abs(np.arange(512) - k); m = np.exp(-(dd / 2.0) ** 2); m = m[:, None] if ax == 0 else m[None, :]
		p *= (1 - 0.13 * m * np.ones((512, 512)))[..., None]; m2 = np.exp(-((np.arange(512) - k - 4) / 3.) ** 2); m2 = m2[:, None] if ax == 0 else m2[None, :]
		p *= (1 + 0.06 * m2 * np.ones((512, 512)))[..., None]
save("paper", p)
