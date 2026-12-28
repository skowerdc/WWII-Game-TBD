"""Prints the recon map: contours, roads, hedges, houses and the stream from the real map data.
First: godot --headless --path . -s res://tests/ui/dump_map.gd   Then: python3 ui/art/make_map.py"""
import json, os, re
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, zoom
HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open("/tmp/ui_map.json")); H = np.fromfile("/tmp/ui_heights.f32", np.float32).reshape(501, 501)
defs = open(os.path.join(HERE, "../../core/defs.gd")).read()
def paths(name):
	t = defs[defs.index("const " + name + " :="):]; t = t[:t.index("\n]")]
	return [[(float(a), float(b)) for a, b in re.findall(r"Vector3\((-?[\d.]+),\s*0,\s*(-?[\d.]+)\)", l)] for l in t.splitlines()[1:] if "Vector3" in l]
def chaikin(p, it=3):
	for _ in range(it):
		q = [p[0]]
		for a, b in zip(p, p[1:]): q += [(a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75)]
		p = q + [p[-1]]
	return p
ROADS = [chaikin(p) for p in paths("LANES") + paths("CROSS")]
HOUSE = {"house_a": (10, 7.6), "house_b": (8.6, 7), "house_c": (13, 7), "ruin_a": (9.4, 7.4), "ruin_b": (8.2, 6.6), "church": (26, 9.4), "barn": (14, 8.6), "mill": (7, 7)}
INK = (52, 46, 36); BROWN = (150, 104, 62); GREEN = (108, 122, 78); BLUE = (92, 126, 138); ROAD = (236, 222, 186)

def draw(px, small):
	S = 2; n = px * S; k = n / 500.0
	T = lambda x, z: ((x + 250) * k, (z + 250) * k)
	rng = np.random.default_rng(3)
	base = np.ones((n, n, 3)) * np.array([214, 204, 172.])
	g = gaussian_filter(rng.random((n // 4, n // 4)), 18); g = (g - g.min()) / (g.max() - g.min()); base *= (0.94 + 0.09 * zoom(g, 4, order=1))[..., None]
	# hill shade, printed very lightly
	hh = gaussian_filter(H, 2.0); gy, gx = np.gradient(hh); sh = np.clip(1 - (gx * .7 + gy * .7) * .55, .82, 1.1); base *= zoom(sh, n / 501, order=1)[:n, :n, None]
	im = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(im, "RGBA")
	W = lambda m, lo: max(1, int(round(max(m * k, lo * S))))
	# woods tint under the trees
	tint = Image.new("L", (n, n), 0); td = ImageDraw.Draw(tint)
	for t in ("tree_a", "tree_b", "tree_c"):
		a = D["inst"].get(t, [])
		for i in range(0, len(a), 5): x, y = T(a[i], a[i + 2]); r = 7 * k; td.ellipse([x - r, y - r, x + r, y + r], fill=95)
	tint = tint.filter(ImageFilter.GaussianBlur(2.5 * k)); im.paste(Image.new("RGB", (n, n), (150, 164, 112)), (0, 0), tint); d = ImageDraw.Draw(im, "RGBA")
	# contours, every fifth one heavier
	hs = zoom(gaussian_filter(H, 3.0 if small else 2.2), n / 501, order=3)[:n, :n]; step = .9 if small else .45
	lay = np.zeros((n, n))
	for heavy in (0, 1):
		lev = np.floor(hs / (step * (5 if heavy else 1))); e = np.zeros((n, n), bool)
		e[:-1] |= lev[1:] != lev[:-1]; e[:, :-1] |= lev[:, 1:] != lev[:, :-1]
		m = Image.fromarray((e * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3 if not heavy or small else 5)); lay = np.maximum(lay, np.asarray(m) / 255 * (.62 if heavy else .30))
	im = Image.composite(Image.new("RGB", (n, n), BROWN), im, Image.fromarray((lay * 255).astype(np.uint8))); d = ImageDraw.Draw(im, "RGBA")
	# stream
	st = [T(x, z) for x, z in D["stream"]]
	d.line(st, fill=(70, 96, 106, 255), width=W(9, 5), joint="curve"); d.line(st, fill=BLUE + (255,), width=W(7, 3.6), joint="curve")
	# hedges as dark rows
	a = D["inst"].get("hedge_a", [])
	for i in range(0, len(a), 5):
		x, z, yaw = a[i], a[i + 2], a[i + 3]; dx, dz = np.cos(yaw) * 1.5, -np.sin(yaw) * 1.5
		d.line([T(x - dx, z - dz), T(x + dx, z + dz)], fill=(84, 98, 58, 190 if small else 235), width=W(1.5, .9))
	if not small:
		for t in ("tree_a", "tree_b", "tree_c"):
			a = D["inst"].get(t, [])
			for i in range(0, len(a), 5): x, y = T(a[i], a[i + 2]); r = 1.5 * k; d.ellipse([x - r, y - r, x + r, y + r], outline=(78, 96, 56, 210), width=S)
	# roads: cased
	for r in ROADS: d.line([T(*p) for p in r], fill=(110, 88, 58, 255), width=W(5.2, 3.4), joint="curve")
	for r in ROADS: d.line([T(*p) for p in r], fill=ROAD + (255,), width=W(3.6, 1.9), joint="curve")
	b = D["bridge"]; dx, dz = b["dx"] * 10, b["dz"] * 10; nx, nz = -b["dz"] * 4, b["dx"] * 4
	for s in (-1, 1): d.line([T(b["x"] - dx + nx * s, b["z"] - dz + nz * s), T(b["x"] + dx + nx * s, b["z"] + dz + nz * s)], fill=INK + (255,), width=W(1.2, 1))
	for name, (w, l) in HOUSE.items():
		a = D["inst"].get(name, [])
		for i in range(0, len(a), 5):
			c, s = np.cos(a[i + 3]), np.sin(a[i + 3]); g = 1.25 if small else 1.0
			q = [T(a[i] + (u * w * c + v * l * s) * g / 2, a[i + 2] + (-u * w * s + v * l * c) * g / 2) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
			if "ruin" in name: d.polygon(q, outline=INK + (255,), width=S)
			else: d.polygon(q, fill=INK + (255,))
	# 100 m grid
	for i in range(1, 5):
		p = i * n / 5
		for q in ([(p, 0), (p, n)], [(0, p), (n, p)]): d.line(q, fill=(52, 46, 36, 70), width=S if not small else 1)
	im = im.resize((px, px), Image.LANCZOS)
	f = np.asarray(im, float); f = f * (1 + (rng.normal(0, .022, (px, px, 1))))
	if not small:
		for q in (px // 3, 2 * px // 3):   # folds
			m = np.exp(-((np.arange(px) - q) / 1.6) ** 2) * .16 + np.exp(-((np.arange(px) - q - 9) / 11.) ** 2) * .045; f *= (1 - m)[None, :, None]; f *= (1 - m)[:, None, None]
	return Image.fromarray(np.clip(f, 0, 255).astype(np.uint8))
draw(1280, False).save(os.path.join(HERE, "map_print.jpg"), quality=92)
draw(640, True).save(os.path.join(HERE, "map_mini.jpg"), quality=93)
