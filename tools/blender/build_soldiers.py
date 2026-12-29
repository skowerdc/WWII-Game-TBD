"""Builds assets/soldiers/{us,de}_{role}.glb, one shared 1024 atlas per side, and assets/gibs. Run: python3 tools/blender/build_soldiers.py [us|de] [--fast]"""
import hashlib, os, sys
from soldier_geo import *
from paint import *

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..')); OUT = ROOT + '/assets/soldiers/'
FAST = '--fast' in sys.argv
PAL = {
	'us': dict(tunic=rgb('4f5239'), trousers=rgb('564d38'), canvas=rgb('6e684d'), web=rgb('686146'), gaiter=rgb('6a6450'), helmet=rgb('3e432e'), boot=rgb('46301f'), accent=rgb('3d668a'), wool=rgb('524e34'), odpaint=rgb('4a4f33')),
	'de': dict(tunic=rgb('49524d'), trousers=rgb('4f5252'), canvas=rgb('64624b'), web=rgb('322a25'), gaiter=rgb('322a25'), helmet=rgb('363f3f'), boot=rgb('2c2522'), accent=rgb('8f4529'), wool=rgb('5b5547'), odpaint=rgb('4a5350'))}
SKIN = rgb('ad8068')


def cloth_part(R, side, pal):
	k = R.k; X, Y = R.X, R.Y; W, H = R.w_m, R.h_m; P, N = R.P, R.N; U = rs_u = lambda rs, a, b: rs.uniform(a, b)
	us = side == 'us'
	if k in ('torso', 'collar', 'arm'): weave(R, pal['tunic'], 'hbt' if us else 'wool')
	else: weave(R, pal['trousers'], 'wool')
	if k == 'torso':
		px, py = P[..., 0], P[..., 1]; back = smooth(-.1, .3, N[..., 2]); front = smooth(.1, -.3, N[..., 2]); yy = lambda y: float(np.interp(-y, -np.array([t[0] for t in TORSO[side]]), np.linspace(0, 1, 12))) * 0
		# map height y to row metres
		ys = P[:, P.shape[1] // 2, 1]; row = lambda y: float(np.interp(-y, -ys, Y[:, 0])); xb = lambda x: W * .5 - x * (W / 4 / .19) * .82
		def gather(rs):  # blousing above and flare below the belt
			up = rs.rand() < .62; y = row(1.0) + (-rs.uniform(.02, .075) if up else rs.uniform(.03, .07)); return rs.uniform(0, W), y, math.pi / 2 + rs.normal() * .22, rs.uniform(.03, .075), rs.uniform(.006, .011), rs.uniform(.002, .0042)
		strokes(R, 60, gather)
		def drape(rs):  # diagonals from the shoulder blades and armpits toward the small of the back
			s = rs.choice([-1, 1]); f = rs.rand() < .4; c = 0 if f else W / 2; x = rs.uniform(.05, .23); y = row(rs.uniform(1.10, 1.40)); return (c + s * x) % W, y, math.pi / 2 + s * rs.uniform(.15, .8), rs.uniform(.05, .11), rs.uniform(.009, .017), rs.uniform(.0025, .0055)
		strokes(R, 26, drape)
		strokes(R, 14, lambda rs: (rs.choice([.25, .75]) * W + rs.normal() * .03, row(rs.uniform(1.12, 1.36)), rs.normal() * .5, rs.uniform(.03, .06), rs.uniform(.007, .012), rs.uniform(.002, .0045)))
		strokes(R, 16, lambda rs: (rs.uniform(0, W), row(rs.uniform(.83, .9)), math.pi / 2 + rs.normal() * .12, .05, rs.uniform(.012, .022), rs.uniform(.003, .006)))
		seam(R, px, py, [(0, 1.44), (0, .84)], back)  # centre back
		seam(R, px, py, [(-.21, 1.415), (0, 1.425), (.21, 1.415)], back); seam(R, px, py, [(-.21, 1.407), (0, 1.417), (.21, 1.407)], back, stitch=.0025, depth=.0005)  # yoke, double stitched
		for s in (1, -1):
			seam(R, X, Y, [(W * (.5 + s * .25), row(1.4)), (W * (.5 + s * .25), row(.84))])
			# shoulder strap: cloth, German ones with a thin orange-red piping
			d = sd_box(px * s, P[..., 2], .140, .006, .015, .055, .010); top = smooth(.35, .6, N[..., 1]); R.h += .0025 * smooth(.002, -.002, d) * top; R.mul(1 - .5 * np.exp(-((d - .002) / .002) ** 2) * top); R.mul(1 + .10 * aa(d, R.px) * top)
			if us: R.mul(1 + .22 * np.exp(-((d + .003) / .0018) ** 2) * top)
			else: R.mix(aa(abs(d + .0022) - .0016, R.px) * top * .95, pal['accent'])
			button(R, px * s, P[..., 2], .110 if 0 else .137, -.034, .0055, rgb('4b4430') if us else rgb('7d8078'), top, 0 if us else .6)
		seam(R, X, Y, [(0, row(.862 if us else .828)), (W, row(.862 if us else .828))], depth=.0008)
		# fly and buttons in front
		seam(R, px, py, [(.022, 1.47), (.022, .84)], front); btn = rgb('4b4430') if us else rgb('7d8078')
		for y in (1.42, 1.33, 1.24, 1.15, 1.07, .93): button(R, px, py, 0, y, .0085, btn, front, .0 if us else .6)
		Py = lambda y: -y  # panels use a downward axis
		for s in (1, -1):
			if us: panel(R, px, -P[..., 1], s * .105, -1.31, .045, .010, front); panel(R, px, -P[..., 1], s * .11, -.925, .055, .009, front)
			else:
				panel(R, px, -P[..., 1], s * .10, -1.29, .05, .062, front); panel(R, px, -P[..., 1], s * .10, -1.335, .052, .02, front); button(R, px, -P[..., 1], s * .10, -1.325, .0075, btn, front, .6)
				panel(R, px, -P[..., 1], s * .115, -.895, .062, .07, front); panel(R, px, -P[..., 1], s * .115, -.945, .064, .022, front)
		low = smooth(.852, .84, py) if us else smooth(.815, .805, py); R.mix(low, pal['trousers'] * .7)
	if k == 'collar':
		R.mul(1 + .08 * smooth(.012, .0, Y)); seam(R, X, Y, [(0, H - .006), (W, H - .006)], stitch=0)
		if not us: R.mix(np.full(X.shape, .55), rgb('3d4a44'))
		for s in (1, -1):
			d = sd_box(P[..., 0] * s, -P[..., 1], .034, -1.512, .0085, .0060, .0015); f = (P[..., 2] < 0) * 1.; R.mix(aa(d, R.px) * f * (.85 if not us else 0), pal['accent'] * .72); R.h += .0012 * smooth(.001, -.001, d) * f; R.mul(1 + (.2 if not us else 0) * np.exp(-((d + .0012) / .001) ** 2) * f)
	if k == 'arm':
		L = H; ey = float(np.interp(-EL[1], -P[:, P.shape[1] // 2, 1], Y[:, 0]))
		strokes(R, 26, lambda rs: ((W * .5 + W * .5 * rs.choice([-1, 1]) * rs.beta(2, 1.2)) % W, ey + rs.normal() * .035, rs.normal() * .38, rs.uniform(.03, .08), rs.uniform(.006, .011), rs.uniform(.0025, .005)))
		strokes(R, 18, lambda rs: (rs.uniform(0, W), rs.uniform(.09, ey - .02), rs.choice([-1, 1]) * rs.uniform(.6, 1.2), rs.uniform(.04, .09), rs.uniform(.009, .015), rs.uniform(.002, .0045)))
		strokes(R, 24, lambda rs: (rs.uniform(0, W), rs.uniform(ey + .05, L - .045), rs.normal() * .55, rs.uniform(.03, .07), rs.uniform(.006, .011), rs.uniform(.002, .004)))
		seam(R, X, Y, [(.004, .05), (.004, L)]); seam(R, X, Y, [(0, .072), (W, .072)])
		panel(R, X, Y, W / 2, L - .018, W, .024, r=.001); button(R, X, Y, W * .30, L - .018, .007, rgb('4b4430') if us else rgb('7d8078'), 1., 0 if us else .6)
		if us:  # plain blue shoulder patch with a cream bar, invented
			d = sd_box(X, Y, W * .52, .150, .0165, .0195, .009); R.mix(aa(d, R.px * 1.5), pal['accent']); R.mix(aa(abs(sd_box(X, Y, W * .52, .150, .0165, .0195, .009) + .0025) - .0009, R.px), rgb('c9bf9b')); R.mix(aa(sd_box(X, Y, W * .52, .150, .0085, .0025), R.px), rgb('c9bf9b')); R.h += .0012 * smooth(.001, -.001, d)
		else:
			seam(R, X, Y, [(0, L - .062), (W, L - .062)])
	if k in ('arm', 'leg'):  # fine creases between the big folds
		ky_ = EL[1] if k == 'arm' else .5; kk = float(np.interp(-ky_, -P[:, P.shape[1] // 2, 1], Y[:, 0])); strokes(R, 60, lambda rs: (rs.uniform(0, W), kk + rs.normal() * .06, rs.normal() * .45, rs.uniform(.012, .032), rs.uniform(.0022, .004), rs.uniform(.0007, .0015)))
	if k == 'leg':
		ky = float(np.interp(-.5, -P[:, P.shape[1] // 2, 1], Y[:, 0]))
		strokes(R, 34, lambda rs: (rs.uniform(0, W), ky + rs.normal() * .045, rs.normal() * .32, rs.uniform(.03, .085), rs.uniform(.007, .012), rs.uniform(.0025, .0055)))
		strokes(R, 22, lambda rs: (rs.uniform(0, W), rs.uniform(.08, ky - .04), rs.choice([-1, 1]) * rs.uniform(.5, 1.25), rs.uniform(.05, .11), rs.uniform(.010, .018), rs.uniform(.0025, .005)))
		strokes(R, 26, lambda rs: (rs.uniform(0, W), H - rs.uniform(.02, .11), rs.normal() * .35, rs.uniform(.03, .08), rs.uniform(.008, .013), rs.uniform(.003, .006)))
		seam(R, X, Y, [(W * .5, .04), (W * .5, H)]); seam(R, X, Y, [(W * .5 + .007, .04), (W * .5 + .007, H)], stitch=.0025, depth=.0004)
		seam(R, X, Y, [(.003, 0), (.003, H)])
		if us: panel(R, X, Y, W * .5, .26, .06, .075); panel(R, X, Y, W * .5, .20, .062, .022)


def camo_splinter(R):
	c = [rgb('6b674a'), rgb('434d34'), rgb('4d382b')]; R.a[:] = c[0]; R.r[:] = .92; X, Y = R.X, R.Y; rs = np.random.RandomState(4)
	for col, n in ((c[1], 16), (c[2], 13)):
		for _ in range(n):
			x, y, a = rs.uniform(0, R.w_m), rs.uniform(0, R.h_m), rs.uniform(0, 3.1); p = [np.cos(a + t) * (X - x) + np.sin(a + t) * (Y - y) for t in (0, 2.0, 4.1)]; d = np.maximum.reduce([p[0] - .035, p[1] - .02, p[2] - .03]); R.mix(aa(d, R.px * 1.2), col)
	f = fibres(R.h.shape, R.rs, .6, .6); R.mul(1 + .05 * f); R.h += f * .0001


def gear(R, side, pal, part):
	k, mat = R.k, part.mat; X, Y = R.X, R.Y; W, H = R.w_m, R.h_m; us = side == 'us'; P, N = R.P, R.N
	brass = rgb('9a8450'); steel = rgb('85857c')
	if mat in ('canvas', 'web', 'gaiter'): weave(R, pal[mat], 'canvas')
	elif mat in ('leather', 'boot'): leather(R, pal['boot'] if mat == 'boot' else pal['web'] if not us else rgb('4a3325'))
	elif mat == 'wool': weave(R, pal['wool'], 'wool', .07)
	elif mat == 'splinter': camo_splinter(R)
	elif mat == 'odpaint': paintmetal(R, pal['odpaint'])
	elif mat == 'greypaint': paintmetal(R, rgb('414a45'))
	elif mat == 'blackmetal': paintmetal(R, rgb('2b2d2c')); R.r[:] = .5
	elif mat == 'wood': wood(R, rgb('8d6a43'), 1)
	elif mat == 'dark': R.a[:] = rgb('1b1a17'); return
	elif mat == 'burlap': weave(R, rgb('75704a'), 'canvas', .1); R.mix(smooth(-.1, .1, R.X - W * .5) * .8, rgb('57432e')); R.mul(1.05 - .4 * (Y / H)); return
	elif mat == 'white':
		weave(R, rgb('d3ccb9'), 'canvas', .04); strokes(R, 10, lambda rs: (rs.uniform(0, W), rs.uniform(0, H), rs.normal() * .3, .05, .006, .0025))
		for c in (.27, .77): cross(R, W * c, H * .5, .030, .0115)
		seam(R, X, Y, [(0, .005), (W, .005)], stitch=0); seam(R, X, Y, [(0, H - .005), (W, H - .005)], stitch=0); return
	if k == 'holster': leather(R, rgb('553c29') if us else rgb('2a2522'))
	E = edge_light(R, [part], .26 if mat != 'leather' else .5) if part.hard else None
	if part.hard:  # soften the hard box edges in the normal map
		R.h -= .0035 * np.exp(-(E / .0035) ** 1.5)
	if k == 'belt':
		if us:
			for c in np.arange(.012, W, .03): d = np.hypot(X - c, Y - H * .78); R.mix(aa(d - .0032, R.px), brass * .55)
			seam(R, X, Y, [(0, .006), (W, .006)], stitch=0); seam(R, X, Y, [(0, H - .006), (W, H - .006)], stitch=0)
		else:
			for y in (.004, H - .004): e = np.exp(-((Y - y) / .003) ** 2); R.mul(1 + .35 * e)
		d = np.minimum(sd_box(X, Y, 0, H / 2, .03, .021, .004), sd_box(X, Y, W, H / 2, .03, .021, .004)); i = aa(d, R.px); R.mix(i, brass if us else steel); R.m[:] = np.maximum(R.m, i * .6); R.r[:] = np.where(i > .5, .45, R.r); e = np.exp(-((d + .003) / .0025) ** 2); R.mul(1 + .35 * e); R.h += .003 * smooth(.001, -.002, d); d2 = abs(np.minimum(np.hypot(X, Y - H / 2), np.hypot(X - W, Y - H / 2)) - .012) - .002; R.mul(1 - .35 * aa(d2, R.px))
	if k == 'sling': weave(R, pal['web'], 'canvas') if us else None
	if k in ('strap', 'sling'):
		for x in (.0035, W - .0035): e = np.exp(-((X - x) / .0028) ** 2); R.mul(1 + (.16 if us else .55) * e); R.h -= e * .0008
		for x in (.007, W - .007): R.mul(1 - .28 * np.exp(-((X - x) / .0018) ** 2))
		for y in (.05, .44): d = sd_box(X, Y, W / 2, y, W * .5, .013, .002); i = aa(d, R.px); R.mix(i, brass if us else steel); R.mul(1 - .4 * np.exp(-((d - .003) / .003) ** 2)); R.mix(aa(sd_box(X, Y, W / 2, y, W * .32, .006, .001), R.px), pal['web'] * .8); R.h += .002 * i
	if k in ('pouch', 'magpouch', 'toolpouch', 'mess', 'bag', 'medbag', 'bino', 'holster', 'bread'):
		d0 = part_depth[k]; fw, fh = W - 2 * d0, H - 2 * d0; cx = W / 2; fl = {'pouch': .5, 'magpouch': .34, 'toolpouch': .55, 'mess': .42, 'bag': .45, 'medbag': .5, 'bino': .3, 'holster': .56, 'bread': .6}[k] * fh
		# flap covers the top of the front and folds over the top
		d = sd_box(X, Y, cx, d0 + fl / 2 - .1, fw / 2 + d0, fl / 2 + .1, .004); R.mul(1 - .55 * np.exp(-(np.maximum(d, 0) / .005) ** 2) * (d > 0)); R.mul(1 + .07 * aa(d, R.px)); e = np.exp(-((d + .002) / .0024) ** 2); R.mul(1 + (.2 if mat != 'leather' else .5) * e); R.h += .002 * smooth(.001, -.002, d)
		if mat != 'leather': R.mul(1 - .13 * np.exp(-((d + .007) / .0012) ** 2) * (np.sin((X + Y) / .0065 * 6.28) > -.2))
		for y in (d0 + .5 * fh + .1 * fh,): R.mul(1 + .0 * y)
		if k == 'holster':  # moulded pistol shape, stitched edge, closing stud
			q = sd_seg(X, Y, (cx, d0 + fh * .55), (cx, d0 + fh * .96))[0] - fw * .22; R.h += .003 * smooth(.006, -.006, q); R.mul(1 + .16 * np.exp(-((q + .003) / .004) ** 2)); e2 = np.minimum.reduce([X - d0, W - d0 - X, H - d0 - Y]); st_ = np.exp(-((e2 - .0055) / .0009) ** 2) * (np.sin((X + Y) / .0055 * 6.28) > -.2); R.mul(1 + st_ * (.45 if us else .8))
		if k in ('mess', 'bag', 'medbag', 'bread'):
			for s in ((-1, 1) if k not in ('mess', 'bread') else (0,) if k == 'mess' else (-1.05, 0, 1.05)):  # buckled straps
				x = cx + s * fw * .27; ds = sd_box(X, Y, x, d0 + fl * .75, .0095, fl * .55, .001); i = aa(ds, R.px); R.mul(1 - .35 * np.exp(-(np.maximum(ds, 0) / .003) ** 2) * (1 - i)); R.mix(i, pal['web'] * .72 if us else rgb('4b3a2c')); R.mul(1 + .3 * np.exp(-((ds + .0015) / .0015) ** 2)); R.h += .002 * i
				button(R, X, Y, x, d0 + fl * 1.12, .007, brass if us else steel, 1., .6)
		else: button(R, X, Y, cx, d0 + fl * .78, .006 if k != 'bino' else .008, brass if us else steel, 1., .6)
		if k == 'medbag': ds = np.hypot(X - cx, Y - d0 - fh * .5) - .045; R.mix(aa(ds, R.px), rgb('d3ccb9')); cross(R, cx, d0 + fh * .5, .032, .012)
	if k == 'pack':
		R.mul(1 + 0); xs = [W * .5 + s * .118 for s in (-1, 1)]
		for x in xs: e = np.exp(-((X - x) / .004) ** 2); R.mul(1 + .24 * e); R.h += e * .0015; R.mul(1 - .25 * np.exp(-((abs(X - x) - .007) / .003) ** 2))
		e = np.exp(-((Y - .035) / .004) ** 2); R.mul(1 + .18 * e)
		strokes(R, 16, lambda rs: (rs.uniform(0, W), rs.uniform(.06, H - .03), rs.normal() * .5, rs.uniform(.03, .07), .010, rs.uniform(.0015, .0035)))
		for y, c in ((.225, 'web'), (.315, 'web')):
			ds = abs(Y - y) - .0105; i = aa(ds, R.px); R.mul(1 - .45 * np.exp(-((Y - y - .015) / .004) ** 2)); R.mix(i, pal['web'] * .78); R.mul(1 + .22 * np.exp(-((Y - y + .009) / .002) ** 2)); R.h += .002 * i
			for x in xs + [W / 2]: db = sd_box(X, Y, x * .82 + W * .09, y, .011, .014, .002); b = aa(db, R.px); R.mix(b, brass * .8); R.mix(aa(sd_box(X, Y, x * .82 + W * .09, y, .006, .008, .001), R.px), rgb('3a3222'))
	if k == 'roll':
		R.h[:] += .0012 * np.sin(Y / H * 0 + X / .021 * 6.28) * 0
		strokes(R, 26, lambda rs: (rs.uniform(0, W), rs.uniform(0, H), math.pi / 2 + rs.normal() * .25 if 0 else rs.normal() * .25, rs.uniform(.03, .08), .008, rs.uniform(.002, .004)))
		if not us or 1:
			L = H; xx = P[..., 0]
			for s in (-1, 1):
				ds = abs(xx - s * .105) - .011; i = aa(ds, R.px); R.mul(1 - .5 * np.exp(-((abs(xx - s * .105) - .015) / .004) ** 2)); R.mix(i, pal['web'] * .75 if us else rgb('4b3a2c')); R.mix(aa(abs(xx - s * .105) - .0024, R.px) * (.9 if us else 0), pal['accent']); R.mul(1 + .25 * np.exp(-((abs(xx - s * .105) - .0085) / .0018) ** 2)); R.h -= .004 * smooth(.02, .0, abs(xx - s * .105))
			r = np.hypot(P[..., 1] - (1.452 if us else 1.37), P[..., 2] - (.178 if us else .195)); cap = smooth(.8, .95, abs(N[..., 0])); an = np.arctan2(P[..., 2] - .18, P[..., 1] - 1.4); R.mul(1 - .35 * cap * (np.sin(r / .013 * 6.28 + an) > .3))
	if k == 'canteen':
		seam(R, X, Y, [(W * .5, 0), (W * .5, H)], stitch=.004); R.h -= 0
		if us: button(R, X, Y, W * .43, .05, .006, brass, 1., .6); button(R, X, Y, W * .57, .05, .006, brass, 1., .6)
		else:
			ds = abs(Y - H * .45) - .007; R.mix(aa(ds, R.px), rgb('3a2a20')); ds = abs(X - W * .5) - .007; R.mix(aa(ds, R.px), rgb('3a2a20'))
	if k in ('bread', 'bag', 'medbag'): strokes(R, 9, lambda rs: (rs.uniform(0, W), rs.uniform(H * .3, H), rs.normal() * .5, .045, .009, .0022), False)
	if k == 'messkit': ds = sd_box(X, Y, W / 2, H * .5, .011, H, .001); chips(R, .18 + .5 * np.exp(-((Y - .02) / .01) ** 2)); d = abs(Y - H * .36) - .0015; R.mul(1 - .5 * np.exp(-(d / .002) ** 2)); R.mul(1 + .3 * np.exp(-((Y - H * .36 - .005) / .002) ** 2)); i = aa(ds, R.px); R.mix(i, rgb('4b3a2c')); R.mul(1 + .35 * np.exp(-((ds + .002) / .0018) ** 2)); R.h += .003 * i
	if k in ('gascan', 'barrelcase'):
		t = np.clip((Y - .03) / max(H - .06, .01), 0, 1); on = smooth(.0, .02, t) * smooth(1, .98, t); q = np.cos(X / W * 2 * np.pi * 14); R.h += .0022 * q * on; R.mul(1 + .10 * q * on)
		for y in (.022, .06): R.mul(1 - .4 * np.exp(-((Y - y) / .0025) ** 2) + .25 * np.exp(-((Y - y - .005) / .0025) ** 2))
		chips(R, np.full(X.shape, .2)); ds = abs(Y - H * .62) - .0055; R.mix(aa(ds, R.px), pal['accent'] * .75 if k == 'gascan' else rgb('4b3a2c')); R.r[:] = np.minimum(R.r, .7)
	if k in ('shovel_s', 'shovel_r', 'frag', 'stick', 'cap', 'bayonet'):
		if E is not None: chips(R, .3 + .5 * np.exp(-(E / .005) ** 2))
		if k == 'shovel_s': ed = np.minimum.reduce([Y, H - Y, X, W - X]); chips(R, .14 + .7 * np.exp(-(ed / .012) ** 2)); d = abs(X - W / 2) - .012; R.h += .003 * smooth(.004, -.004, d) * (Y < H * .5); R.mul(1 + .22 * np.exp(-((d + .001) / .003) ** 2) * (Y < H * .5))
		if k == 'frag': q = (np.sin(X / W * 2 * np.pi * 8) > -.75) & (np.sin((Y - .02) / .011 * 6.28) > -.6); R.h += .002 * q; R.mul(np.where(q, 1.1, .55)); R.mix(aa(abs(Y - .022) - .003, R.px), rgb('b19a3c'))
		if k == 'stick': R.mix((P[..., 1] < 1.035).astype(float), rgb('8d6a43')); R.mul(1 + .3 * np.exp(-((P[..., 1] - 1.117) / .003) ** 2))
		if k == 'bayonet': R.mix(aa(sd_box(X, Y, W / 2, .055, W, .0, .0) - .045, R.px) * .9, rgb('3b2a1f')); R.mul(1 + 0 * X)
	if k == 'ammobelt':
		R.a[:] = rgb('2e2b26'); p = .0125; u = (Y / p) % 1; c = np.sqrt(np.clip(1 - ((u - .5) / .42) ** 2, 0, 1)); x = X / W; case = (x > .1) & (x < .66); bul = (x >= .66) & (x < .92 - .12 * (1 - c)); br = rgb('b08d47')
		R.a[case] = (br * (.45 + .75 * c[..., None]))[case]; R.a[bul] = (rgb('8d5a3b') * (.4 + .8 * c[..., None]))[bul]; link = (x > .3) & (x < .5) & (u > .1); R.a[link] = R.a[link] * .4 + rgb('4a4b48') * .5; R.h += .004 * c * (case | bul); R.m[:] = (case | bul) * .7; R.r[:] = .42
	if k == 'shin':
		if us:  # canvas leggings: laces and hooks on the outside, strap under the shoe
			strokes(R, 12, lambda rs: (rs.uniform(0, W), rs.uniform(.03, H - .03), rs.normal() * .4, .045, .007, .002)); cx = W * .5
			seam(R, X, Y, [(0, .007), (W, .007)]); seam(R, X, Y, [(0, H - .008), (W, H - .008)])
			d = abs(X - cx) - .0105; R.mul(1 - .5 * np.exp(-(d / .0035) ** 2)); R.h -= .002 * smooth(.004, -.002, d)
			for i in range(8):
				y0 = .02 + i * (H - .04) / 8; y1 = y0 + (H - .04) / 8
				for a, b in (((cx - .014, y0), (cx + .014, y1)), ((cx + .014, y0), (cx - .014, y1))): e, _ = sd_seg(X, Y, a, b); R.mix(aa(e - .0019, R.px), rgb('b7a98a')); R.h += .001 * aa(e - .0019, R.px)
				for s in (-1, 1): button(R, X, Y, cx + s * .015, y0, .0035, brass * .7)
		else:
			strokes(R, 14, lambda rs: (rs.uniform(0, W), H * rs.uniform(.5, 1), rs.normal() * .25, rs.uniform(.03, .07), .007, rs.uniform(.002, .004))); R.mul(1 + .5 * np.exp(-((Y - .006) / .004) ** 2)); seam(R, X, Y, [(W * .5, 0), (W * .5, H)], stitch=0); R.mul(1 + .35 * smooth(.2, .9, noise3(P, 30, 3)))
	if k == 'foot':
		y, z = P[..., 1], P[..., 2]; sole = aa((y - .016 - .012 * (z > .025)) , .003); R.mul(1 + .35 * smooth(.2, .9, noise3(P, 40, 3))); R.mix(sole, rgb('2a2019')); wl = np.exp(-((y - .021 - .012 * (z > .025)) / .003) ** 2); R.mix(wl * .6, rgb('8a6d4c') if us else rgb('5a4a3c'))
		seam(R, z, y, [(-.10, .02), (-.095, .09)], smooth(.3, .6, abs(N[..., 0])) * 1., stitch=0); seam(R, z, y, [(.035, .03), (.03, .12)], smooth(.3, .6, abs(N[..., 0])), stitch=0)
		if us:
			for i in range(5): zz = -.085 + i * .014; e = np.exp(-((z - zz) / .0028) ** 2) * (abs(P[..., 0] - .115) < .018) * smooth(.3, .6, N[..., 1]); R.mix(e, rgb('9c8a64'))


part_depth = {}
BODY = {'torso', 'collar', 'arm', 'palm', 'digit', 'leg', 'shin', 'foot', 'head', 'ear', 'stump', 'bone'}
_t = np.linspace(0, 2 * np.pi, 12, endpoint=False)
STUMP_DISC = (np.concatenate([np.stack([np.cos(_t) * .05, np.zeros(12), np.sin(_t) * .05], 1), [[0, .001, 0]]]), [(i, 12, (i + 1) % 12) for i in range(12)], np.concatenate([np.stack([np.cos(_t), np.sin(_t)], 1) * .5 + .5, [[.5, .5]]]))
BONE_DISC = ([(0, 0, 0), (.06, 0, 0), (.06, -.05, 0), (0, -.05, 0)], [(0, 1, 2), (0, 2, 3)], [(0, 0), (1, 0), (1, 1), (0, 1)])


def cross(R, cx, cy, l, w, X=None, Y=None, mask=1.):
	X = R.X if X is None else X; Y = R.Y if Y is None else Y; d = np.minimum(sd_box(X, Y, cx, cy, l, w), sd_box(X, Y, cx, cy, w, l)); R.mix(aa(d, R.px * 1.2) * mask, rgb('a32620'))


def helmet_paint(R, side, pal):
	us = side == 'us'; P, N = R.P, R.N; X, Y = R.X, R.Y; H, W = R.h_m, R.w_m; px, py, pz = P[..., 0], P[..., 1], P[..., 2]
	paintmetal(R, pal['helmet'], seed=1.); f = noise3(P, 330, 1); R.mul(1 + .05 * f); R.h += f * .0002  # sand texture
	th = np.arctan2(px, -pz); rimy = np.interp(X, X[0], P[-3, :, 1]) if 0 else np.broadcast_to(P[min(P.shape[0] - 3, P.shape[0] - 1)][None, :, 1], py.shape); dr = py - rimy
	d = noise3(P, 7, 3); R.mix(smooth(.15, .8, d) * .22, rgb('83795a')); R.mix(smooth(.2, .8, noise3(P * [1, .25, 1] + 4, 26, 2)) * .14, pal['helmet'] * .5)
	rim = np.exp(-(dr / .0042) ** 2); chips(R, .10 + .5 * np.exp(-(dr / .012) ** 2) + .2 * smooth(1.77, 1.81, py)); R.mul(1 + .38 * rim); R.mul(1 - .32 * np.exp(-((dr - .009) / .0035) ** 2)); R.h += .002 * rim
	if R.k == 'helmet':
		for s in (-1, 1):
			if not us: button(R, pz * 1., -py, .005 if 1 else 0, -1.74, .008, pal['helmet'] * 1.1, (px * s > 0) * 1.)
		if us:  # chinstrap looped up over the back
			for y0 in (1.695,):
				b = abs(py - 1.668) - .0068; i = aa(b, .0018) * smooth(1.55, 1.62, abs(th)); R.mul(1 - .5 * np.exp(-((py - 1.6575) / .003) ** 2) * smooth(1.55, 1.62, abs(th))); R.mix(i, pal['web'] * .85); R.mul(1 + .25 * np.exp(-((py - 1.6735) / .0016) ** 2) * i); R.h += .002 * i
	if R.k == 'helmet_med':
		for q in (0, math.pi / 2, math.pi, -math.pi / 2):
			c, s = math.cos(q), math.sin(q); u = px * c + pz * s * 1. if 0 else (px * c - (-pz) * s); f = px * s + (-pz) * c; m = (f > .03) * 1.; cy = 1.747; d = np.hypot(u, (py - cy) * 1.12) - .037; R.mix(aa(d, .002) * m, rgb('ddd6c4')); cross(R, 0, cy, .027, .0095, u, py + (py - cy) * .12, m)
		f = noise3(P, 40, 3); R.mix(smooth(.45, .8, f) * .5, pal['helmet'] * .8)
	if R.k == 'helmet_snp':  # net
		a = th * .125; v = (py - 1.6) * 1.15; g1 = np.abs(((a + v) / .017) % 1 - .5) * .017 * 1.41 / 2; g2 = np.abs(((a - v) / .017) % 1 - .5) * .017 * 1.41 / 2; g = np.minimum(g1, g2); i = aa(g - .0011, .0012); R.mul(1 - .4 * np.exp(-((g - .0025) / .0015) ** 2)); R.mix(i * .95, rgb('8b8058')); R.h += .0015 * i


def head_paint(R):
	"""Inked comic face: three clean skin tones, hard shadow shapes, bold brows, lids and mouth."""
	P = R.P; x, y, z = P[..., 0], P[..., 1], P[..., 2]; ax = abs(x); skin_base(R, SKIN * 1.10); f = smooth(.0, -.045, z)
	G = lambda cx, cy, sx, sy: np.exp(-((ax - cx) / sx) ** 2 - ((y - cy) / sy) ** 2) * f
	wob = noise3(P, 70, 2); yy = y + .0006 * wob; xx = ax + .0006 * noise3(P + 4, 70, 2)
	edge = lambda v, t, s=.10: smooth(t - s, t + s, v + .05 * wob)      # painted edge, slightly soft
	# warm blood tone in cheeks, nose and ears
	R.mix(np.clip(.34 * G(.046, 1.641, .018, .012) + .38 * G(0, 1.634, .013, .009), 0, .5), rgb('b0604a'))
	# shadow shapes: sockets, under brow, side of nose, under nose, cheek hollow, under lip, under jaw, temples
	side = np.exp(-((xx - np.interp(y, [1.627, 1.642, 1.670], [.0150, .0120, .0105])) / .0034) ** 2) * smooth(1.626, 1.634, y) * smooth(1.676, 1.662, y) * f
	sh = 1.25 * G(.030, 1.6735, .0185, .0062) + .95 * G(.0135, 1.668, .0062, .0095) + .85 * side + 1.15 * G(0, 1.6235, .0135, .0040) + .95 * np.exp(-((ax - (.056 - (y - 1.615) * -.35)) / .0085) ** 2 - ((y - 1.614) / .019) ** 2) * f + .85 * G(0, 1.5945, .0145, .0030)
	sh = sh + .95 * smooth(.060, .076, ax) * smooth(1.60, 1.63, y) * f + .80 * smooth(1.571, 1.560, y) * smooth(1.50, 1.53, y)
	R.mix(edge(sh, .55) * .62, SKIN * [.56, .47, .46]); R.mix(edge(sh, 1.02, .08) * .40, SKIN * [.34, .26, .27])
	# light planes: cheekbone, bridge, tip, chin, brow
	hi = G(.050, 1.6515, .012, .0050) + 1.05 * np.exp(-(ax / .0036) ** 2) * smooth(1.632, 1.640, y) * smooth(1.690, 1.676, y) * f + .9 * G(0, 1.577, .011, .0055) + .7 * G(.020, 1.700, .022, .006) + .8 * G(0, 1.6005, .009, .0016)
	R.mix(edge(hi, .55) * .42, np.clip(SKIN * [1.62, 1.55, 1.45], 0, 1))
	# stubble as one flat cool tone with a clean edge
	jaw = smooth(1.624, 1.612, y + .16 * np.clip(ax - .040, 0, 1) * -1) * smooth(1.548, 1.560, y) * smooth(.035, -.005, z) * (1 - .95 * G(0, 1.603, .021, .0062)); R.mix(np.clip(jaw, 0, 1) * .30, rgb('4c4541'))
	# eyes
	ex, ey, hw_ = .0308, 1.6658, .0150; u = (ax - ex) / hw_; arch = np.clip(1 - np.abs(u) ** 2.2, 0, 1); ytop = ey + .0050 * arch ** .7 + .0010 * u; ybot = ey - .0036 * arch ** .9 + .0010 * u
	ins = np.minimum(ytop - y, y - ybot); i = aa(-ins, .0007) * (abs(u) < 1) * f; R.mix(i, rgb('c9c1b0')); R.mul(1 - .38 * i * smooth(.0030, .0008, ytop - y))
	d = np.hypot(ax - ex, y - ey - .0006); R.mix(aa(d - .0052, .0006) * i, rgb('41606b')); R.mix(aa(abs(d - .0050) - .0007, .0005) * i, rgb('141414')); R.mix(aa(d - .0025, .0006) * i, rgb('080808')); R.mix(aa(np.hypot(x - np.sign(x) * ex + .0018, y - ey - .0026) - .0011, .0005) * i, (.95, .95, .92)); R.r[:] = np.where(i > .5, .25, R.r)
	ink = rgb('1b120d'); lid = np.exp(-(np.clip(np.abs(y - ytop - .0006) - (.0007 + .0006 * smooth(-.2, 1., u)), 0, 1) / .0006) ** 2) * smooth(1.16, 1.06, abs(u)) * f; R.mix(lid * .96, ink)
	R.mix(np.exp(-((y - ybot + .0005) / .0007) ** 2) * smooth(-.5, .2, u) * smooth(1.04, .94, abs(u)) * .70 * f, ink); R.mix(np.exp(-((y - ytop - .0046 - .0005 * u) / .0007) ** 2) * smooth(1.05, .8, abs(u)) * .55 * f, ink)
	R.mix(np.exp(-((y - ybot + .0052 - .0018 * u) / .0008) ** 2) * smooth(1.0, .5, abs(u)) * .30 * f, ink)
	# brows: one bold tapering stroke
	bx = (ax - .0310) / .0205; by = 1.6815 + .0030 * bx - .0040 * bx ** 2; th = np.interp(bx, [-1, -.7, .3, 1], [.0026, .0033, .0025, .0006]); R.mix(aa(abs(yy - by) - th, .0008) * (abs(bx) < 1) * f * .96, rgb('24170f'))
	# nose, cheek crease, mouth, chin: drawn lines
	R.mix(np.exp(-(np.hypot((ax - .0072) * .75, (y - 1.6272) * 1.7) / .0032) ** 2) * f * .95, rgb('1f0f0b'))
	wl, _ = sd_seg(xx, yy, (.0165, 1.6275), (.0172, 1.6350)); R.mix(np.exp(-(wl / .0009) ** 2) * f * .62, ink)
	e, t = sd_seg(xx, yy, (.0205, 1.6275), (.0330, 1.6045)); R.mix(np.exp(-(e / .0010) ** 2) * f * .55, rgb('3a1d15'))
	ml = 1.6055 + .0012 * np.cos(ax * 210) - .0012 * smooth(.010, .026, ax); R.mix(smooth(.0002, .0010, y - ml) * smooth(.0056, .0040, y - ml + .10 * ax) * smooth(.0240, .019, ax) * f * .62, rgb('7a3a30')); R.mix(smooth(.0002, .0010, ml - y) * smooth(.0070, .0054, ml - y + .12 * ax) * smooth(.022, .017, ax) * f * .45, rgb('a65d4c'))
	R.mix(aa(abs(yy - ml) - (.0009 - .00002 * ax * 1000 * .6), .0006) * smooth(.0270, .0235, ax) * f * .96, rgb('1f0f0b')); R.mix(np.exp(-((yy - 1.5935 + .10 * ax) / .0008) ** 2) * smooth(.013, .008, ax) * f * .5, rgb('3a1d15'))
	for y0 in (1.704,): R.mix(np.exp(-((yy - y0 - .0018 * np.cos(ax * 70)) / .0008) ** 2) * smooth(.040, .028, ax) * f * .30, ink)
	# hair: solid dark mass with a few lights
	hl = np.where(z < .0, 1.735, np.interp(z, [0, .02, .06, .1], [1.70, 1.635, 1.605, 1.600])); h = smooth(-.004, .005, y - hl + .004 * noise3(P, 90, 2)) * smooth(-.026, -.014, z); h = np.maximum(h, smooth(1.728, 1.738, y)); s = fibres(R.h.shape, R.rs, .9, 3.5); R.mix(np.clip(h * .96, 0, 1), rgb('2a1c13')); R.mix(h * edge(s, .55) * .35, rgb('5a4230')); R.r += .2 * h
	jl = np.interp(z, [-.07, -.03, 0, .02], [1.556, 1.576, 1.618, 1.690]); st = aa(abs(y - jl) - .0042, .0010) * smooth(-.062, -.052, z) * smooth(.018, .010, z); R.mix(aa(abs(y - jl) - .0056, .0010) * smooth(-.062, -.052, z) * smooth(.018, .010, z) * .7, ink); R.mix(st * .95, rgb('6b6040'))  # chin strap


def paint_side(side, at, ao, regs):
	C = Canvas(at); pal = PAL[side]
	for k, p in at.src.items():
		R = Reg(C, k)
		if k in ('torso', 'collar', 'arm', 'leg'): cloth_part(R, side, pal)
		elif k.startswith('helmet'): helmet_paint(R, side, pal)
		elif k == 'head': head_paint(R)
		elif k == 'stump': flesh_paint(R, np.hypot(R.X - .05, R.Y - .05) / .05); continue
		elif k == 'bone': bone_paint(R, R.Y / R.h_m); continue
		elif k == 'ear': skin_base(R, SKIN * [.98, .9, .88]); d = np.hypot((R.X - R.w_m / 2) * 1.6, R.Y - R.h_m / 2); R.mul(1 - .5 * np.exp(-(d / .012) ** 2))
		elif k in ('palm', 'digit'):
			skin_base(R, SKIN * [.95, .88, .86]); R.mul(1 - .16 * smooth(.3, .9, noise3(R.P, 60, 3)))
			if k != 'palm':
				for y in (.3, .52): e = np.exp(-((R.Y / R.h_m - y) / .05) ** 2); R.mul(1 - .18 * e)
			if k == 'palm':
				for c in (-.029, -.001, .024): e = np.exp(-(((R.P[..., 2] - c) / .007) ** 2 + ((R.Y - R.h_m * .84) / .008) ** 2)); R.mul(1 + .16 * e); R.a[:] = R.a * (1 - e[..., None] * [0, .08, .08])
		else: gear(R, side, pal, p)
		# dirt: legs and boots get dry mud, everything else a light dust
		y = R.P[..., 1]; n = noise3(R.P, 13, 4) * .5 + .5
		if p.mat not in ('skin', 'dark'):
			low = {'shin', 'foot', 'leg'}; mud = smooth(.55, .02, y) * smooth(.32, .7, n + .28 * smooth(.35, .0, y)) if k in low else smooth(.62, .85, n) * .16; R.mix(np.clip(mud * (.30 if k == 'foot' else .42), 0, 1), rgb('6b5c44')); R.r[:] = R.r + (.95 - R.r) * mud * .6
			R.mix(smooth(.55, .8, noise3(R.P + 31, 8, 3) * .5 + .5) * .16, rgb('2c2a20'))
	finish(C, ao); return C


def pack_atlas(side):
	"""Two 1024 atlases per side: skin and uniform, helmets and equipment."""
	allp = {r: soldier(side, r) for r in ROLES}; part_depth.clear(); out = []
	for r in ROLES:
		for p in allp[r]:
			if p.hard: part_depth.setdefault(p.region, p.depth)
	for name in ('body', 'gear'):
		at = Atlas(1024, 1024)
		for r in ROLES: at.add([p for p in allp[r] if (p.region in BODY) == (name == 'body')])
		if name == 'body': at.add([Part('stump', *STUMP_DISC, (.1, .1), 1.3, 'flesh'), Part('bone', *BONE_DISC, (.06, .05), 1.2, 'bone')])
		out.append(at.pack(os.path.dirname(os.path.abspath(__file__)) + '/layout_%s_%s.json' % (side, name)).raster())
	return out, allp


def ao_side(side, at, allp):
	key = hashlib.md5(b''.join(p.V.tobytes() for r in ROLES for p in allp[r]) + repr(at.reg).encode()).hexdigest()[:12]; f = '/tmp/m/ao_%s.npy' % key
	if os.path.exists(f): return np.load(f)
	os.makedirs('/tmp/m', exist_ok=True); out = np.ones((at.h, at.w), np.float32); done = set()
	for r in ROLES:
		reg = {p.region for p in allp[r] if p.region in at.reg} - done; done |= reg; keep = np.zeros((at.h, at.w), bool)
		if not reg: continue
		for k in reg: x, y, w, h = at.reg[k]; keep[max(y - 3, 0):y + h + 3, max(x - 3, 0):x + w + 3] = True
		m = at.mask; at.mask = m & keep; a = bake_ao(at, allp[r], step=8 if FAST else 4, rays=24 if FAST else 40); at.mask = m; out[keep] = a[keep]
	np.save(f, out); return out


def clip(p, c, n):
	"""Keep the side of part p in front of the plane through c with normal n."""
	V = [v for v in p.V]; U = [u for u in p.uv]; F = []; d = (p.V - c) @ n; memo = {}
	def cut(a, b):
		k = (min(a, b), max(a, b))
		if k not in memo: t = d[a] / (d[a] - d[b]); memo[k] = len(V); V.append(p.V[a] + (p.V[b] - p.V[a]) * t); U.append(p.uv[a] + (p.uv[b] - p.uv[a]) * t)
		return memo[k]
	for t in p.F:
		poly = []
		for i in range(3):
			a, b = t[i], t[(i + 1) % 3]
			if d[a] >= 0: poly.append(a)
			if (d[a] >= 0) != (d[b] >= 0): poly.append(cut(a, b))
		for i in range(1, len(poly) - 1): F.append((poly[0], poly[i], poly[i + 1]))
	q = p.copy(); q.W = None; used = sorted({i for t in F for i in t}); m = {o: i for i, o in enumerate(used)}
	if not F: return None
	q.V = np.array([V[i] for i in used]); q.uv = np.array([U[i] for i in used]); q.F = np.array([[m[i] for i in t] for t in F]); return q


def stump(c, n, r, bone=.03, squash=1.):
	"""Torn flesh cap at c, facing -n (away from the kept part), with a broken bone."""
	n = unit(n); o = -n; up = (0, 0, -1); rs = np.random.RandomState(int(r * 1e4)); k = 10; out = []
	prof = [(1.02, -.012), (1.06, .004), (.82, .010), (.45, .003), (.05, .006)]; R = []
	for f, h in prof: q = ring(np.asarray(c) + o * h, r * f, k, o, up, sx=squash); R.append(q + (rs.normal(size=(k, 1)) * o * .004 if f > .4 else 0) + (unit(q - c) * rs.normal(size=(k, 1)) * .0035 if f > .4 else 0))
	p = loft('stump', R, mat='flesh'); a = np.tile(np.append(np.arange(k), 0) / k * 2 * np.pi, len(prof)); f = np.repeat([min(q[0], .98) for q in prof], k + 1); p.uv = np.stack([.5 + .5 * f * np.cos(a), .5 + .5 * f * np.sin(a)], 1); out.append(p)
	if bone:
		b = [ring(np.asarray(c) + o * h, q, 6, o, up) + rs.normal(size=(6, 1)) * o * (.005 if h > .02 else 0) for h, q in ((-.004, r * .27), (bone * .7, r * .24), (bone, r * .30))]; out.append(loft('bone', b, cap1=tuple(-o * .006), us=np.linspace(0, 1, 7), mat='bone'))
	return out


def gibs(side, ab, ag, ims):
	ims = [{k: (v if k == 'name' else '../soldiers/' + v) for k, v in im.items()} for im in ims]; P = soldier(side, 'rifleman'); G = ROOT + '/assets/gibs/'; os.makedirs(G, exist_ok=True)
	pick = lambda *b: [p for p in P if {IDX[x] for x in b} >= set(p.W[0][p.W[1] > 0].tolist())]
	d1, d2 = unit(EL - SH), unit(WR - EL); arm = pick('UpperArm.R', 'LowerArm.R', 'Hand.R'); leg = pick('UpperLeg.R', 'LowerLeg.R', 'Foot.R'); H = pick('Neck', 'Head'); hel = [p for p in H if p.region in ('helmet', 'helmin')]; head_ = [p for p in H if p not in hel]
	dl = unit(A(.11, .5, -.01) - A(.1, .92, 0)); ds = unit(A(.11, .09, .02) - A(.11, .5, -.01))
	for n, ps, c, d, r, b in (('arm', arm, SH + d1 * .035, d1, .066, .03), ('forearm', arm, EL + d2 * .02, d2, .054, .028), ('leg', leg, A(.1, .86, 0), dl, .096, .04), ('shin', leg, A(.11, .47, -.008), ds, .066, .035), ('head', head_, A(0, 1.535, .004), A(0, 1, 0), .054, .02), ('helmet', hel, A(0, 1.70, 0), None, 0, 0)):
		q = [x for x in (clip(p, c, d) for p in ps) if x is not None] + stump(c, d, r, b) if d is not None else [p.copy() for p in ps]
		for p in q: p.W = None; p.V = p.V - c
		at, im = (ag, ims[1]) if n == 'helmet' else (ab, ims[0])
		print(side, n, write_glb(G + '%s_%s.glb' % (side, n), [{'name': 'Gib', 'parts': q, 'at': at}], im))


def chunks():
	at = Atlas(256, 256); all_ = []
	for i, (s, seed) in enumerate((((.075, .045, .055), 1), ((.05, .035, .085), 2), ((.045, .04, .04), 3))):
		rs = np.random.RandomState(seed); R = []
		for t in np.linspace(.12, .88, 5): a = t * math.pi; R.append(ring((0, math.cos(a) * s[1], 0), math.sin(a), 8, (0, 1, 0)) * [s[0], 1, s[2]])
		R = np.array(R); R += .75 * min(s) * noise3(R + seed, 24, 2)[..., None] * unit(R); p = loft('c%d' % i, R, True, True, mat='flesh'); ps = [p]
		if i < 2: b = tube('b%d' % i, A(-.02, 0, -.01) * (1 + i), A(.075, .03, .02) if i == 0 else A(.01, .02, .10), .011, .013, 6, mat='bone'); b.F = b.F; ps.append(b)
		all_.append(ps); at.add(ps)
	at.pack(os.path.dirname(os.path.abspath(__file__)) + '/layout_flesh.json').raster(); C = Canvas(at)
	for k, p in at.src.items():
		R = Reg(C, k)
		if p.mat == 'bone': bone_paint(R, R.Y / R.h_m)
		else: flesh_paint(R, .4 + .55 * smooth(.35, .8, noise3(R.P, 22, 2)))
	ao = np.ones((256, 256), np.float32); finish(C, ao); G = ROOT + '/assets/gibs/'; im = outputs(C, ao, G + 'flesh')
	for i, ps in enumerate(all_): print('chunk%d' % (i + 1), write_glb(G + 'chunk%d.glb' % (i + 1), [{'name': 'Gib', 'parts': ps, 'at': at}], im))


def main():
	chunks()
	os.makedirs(OUT, exist_ok=True); sides = [s for s in ('us', 'de') if s in sys.argv] or ['us', 'de']
	for side in sides:
		(ab, ag), allp = pack_atlas(side); im = []
		for at, n in ((ab, 'soldier'), (ag, 'gear')): ao = ao_side(side, at, allp); im.append(outputs(paint_side(side, at, ao, None), ao, OUT + side + '_' + n, 1.0))
		for r in ROLES: print(side, r, write_glb(OUT + '%s_%s.glb' % (side, r), [{'name': 'Body', 'parts': allp[r], 'at': (ab, ag)}], im[0], JOINTS, im[1]), 'tris', round(ab.ppm), round(ag.ppm), 'px/m')
		gibs(side, ab, ag, im)


if __name__ == '__main__': main()
