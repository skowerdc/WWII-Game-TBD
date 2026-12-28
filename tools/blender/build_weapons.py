"""Builds assets/weapons/*.glb, one 1024x512 atlas per weapon. Run: python3 tools/blender/build_weapons.py [ids...] [--fast]
Dimensions are given as f = metres forward of the right-hand grip (so z = -f) and y = up. Grip is the origin."""
import os, sys
from meshkit import *
from paint import *

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..')); OUT = ROOT + '/assets/weapons/'; FAST = '--fast' in sys.argv


class Gun:
	def __init__(s): s.parts = []; s.e = {}; s.n = 0; s.node = None; s.opt = {}

	def add(s, ps, mat=None, tag=''):
		for p in ps if isinstance(ps, list) else [ps]: p.node = s.node; p.tag = tag; s.parts.append(p)

	def nm(s): s.n += 1; return 'r%d' % s.n

	def slab(s, poly, hw, mat, bevel=.004, x=0., dens=1., tag='', share=True, rounded=False):
		s.add(slab(s.nm(), [(-f, y) for f, y in poly], (lambda z, y: hw(-z, y)) if callable(hw) else hw, bevel, x, dens, mat, share, rounded=rounded), tag=tag)

	def box(s, f0, f1, y0, y1, hw, mat, bevel=.0025, x=0., dens=1., tag=''): s.slab([(f0, y0), (f1, y0), (f1, y1), (f0, y1)], hw, mat, bevel, x, dens, tag)

	def cyl(s, f0, f1, y, r, mat, r2=None, n=8, x=0., caps=(True, True), dens=1., start=None, tag=''): s.lathe([(f0, r), (f1, r if r2 is None else r2)], y, mat, n, x, caps, dens, start, tag)

	def lathe(s, prof, y, mat, n=8, x=0., caps=(True, True), dens=1., start=None, tag=''):
		st = math.pi / n if start is None else start; big = [bool(c) and prof[i][1] > .0075 and mat not in ('glass', 'inner', 'dark') for c, i in zip(caps, (0, -1))]
		s.add(lathe(s.nm(), [(-f, r) for f, r in prof], n, (x, y), st, [c and not b for c, b in zip(caps, big)], dens=dens, mat=mat), tag=tag)
		for b, i, d in zip(big, (0, -1), (1, -1)):
			if b: s.add(disc(s.nm(), (x, y, -prof[i][0]), prof[i][1], n, (0, 0, d), start=st, dens=dens * .8, mat=mat), tag='cap')

	def aperture(s, f, y, yb, ro=.0085, ri=.0046, hw=.0075, mat='steel', n=10):
		"""Peep sight: a real ring you can look through, on a base that reaches down to yb."""
		c = lambda f_, r: ring((0, y, -f_), r, n, (0, 0, -1), (0, 1, 0), start=math.pi / n); a = f - .0016; b = f + .0016
		t = loft(s.nm(), [c(a, ri), c(a, ro - .001), c(a + .0008, ro), c(b, ro), c(b, ri), c(a, ri)], mat=mat, dens=1.6); s.add(t)
		v = t.V[t.F]; nn = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]); mid = v.mean(1); q = (ro + ri) / 2 / np.hypot(mid[:, 0], mid[:, 1] - y)
		core = np.stack([mid[:, 0] * q, y + (mid[:, 1] - y) * q, np.full(len(mid), -f)], 1); fl = (nn * (mid - core)).sum(1) < 0; t.F[fl] = t.F[fl][:, ::-1]
		s.slab([(f - .007, yb), (f + .007, yb), (f + .0035, y - ro * .80), (f - .0025, y - ro * .80)], hw, mat, .0012)

	def notch(s, f, top, yb, hw=.0070, gap=.0020, depth=.0034, t=.0022, mat='steel'):
		"""Open rear sight with a real U notch; top is on the sight line."""
		for q in (1, -1): s.slab([(f - t, yb), (f + t, yb), (f + t * .7, top), (f - t * .7, top)], (hw - gap) / 2, mat, 0, q * (hw + gap) / 2, tag='sight')
		s.slab([(f - t, yb), (f + t, yb), (f + t * .8, top - depth), (f - t * .8, top - depth)], gap, mat, 0, tag='sight')

	def post(s, f, top, yb, hw=.0010, mat='sight'): s.slab([(f - .003, yb), (f + .003, yb), (f + .0022, top), (f - .0018, top)], hw, mat, 0)

	def rod(s, a, b, r, mat, n=6, r2=None, caps=(True, True), dens=1.): s.add(tube(s.nm(), (a[0], a[1], -a[2]), (b[0], b[1], -b[2]), r, r2, n, caps, mat=mat, dens=dens))

	def wire(s, pts, r, mat, n=4, dens=1., flat=1.):
		"""Bent rod through pts (x, y, f). flat widens it in X."""
		P = np.array([(x, y, -f) for x, y, f in pts], float); d = unit(np.gradient(P, axis=0)); R = []
		for p, q in zip(P, d):
			up = (0, 1, 0) if abs(q[0]) > .9 else (1, 0, 0); R.append(ring(p, r, n, q, up, sy=flat, start=math.pi / n))
		s.add(loft(s.nm(), R, True, True, mat=mat, dens=dens))

	def guard(s, f0, f1, y, d, mat, hw=2.2, r=.0028): 
		T = np.linspace(0, math.pi, 9 if not s.opt.get('lean') else 6); m, h = (f0 + f1) / 2, (f1 - f0) / 2; s.wire([(0, y - d * math.sin(t) ** .62 if 0 < t < 3.14 else y, m - h * math.copysign(abs(math.cos(t)) ** .8, math.cos(t))) for t in T], r, mat, flat=hw)

	def trigger(s, f, y): s.wire([(0, y, f), (0, y - .012, f + .002), (0, y - .024, f + .008)], .0028, 'steel', dens=.7)

	def at(s, name, x, y, f): s.e[name] = (x, y, -f)

	def bipod(s, f, y, L, mat='steel', spread=.028, foot=True):
		s.box(f - .012, f + .012, y - .012, y + .006, .02, mat)
		for q in (1, -1):
			s.rod((q * .016, y - .006, f), (q * spread, y - .035, f - L), .0055, mat, 5)
			if foot: s.slab([(f - L - .03, y - .05), (f - L + .012, y - .034), (f - L + .004, y - .024), (f - L - .026, y - .034)], .008, mat, .002, q * spread)

	def scope(s, y, prof, mounts, mat='scope', turret=None):
		s.lathe(prof, y, mat, 8, caps=(False, False)); r0, r1 = prof[0], prof[-1]
		s.cyl(r0[0] + .004, r0[0] + .0045, y, r0[1] * .98, 'glass', n=8); s.cyl(r1[0] - .0045, r1[0] - .004, y, r1[1] * .98, 'glass', n=8)
		s.lathe([(r0[0], r0[1]), (r0[0] + .006, r0[1] * .82)], y, 'inner', 8, caps=(False, False)); s.parts[-1].F = s.parts[-1].F[:, ::-1]
		s.lathe([(r1[0] - .006, r1[1] * .82), (r1[0], r1[1])], y, 'inner', 8, caps=(False, False)); s.parts[-1].F = s.parts[-1].F[:, ::-1]
		for f, yb in mounts: s.slab([(f - .009, yb), (f + .009, yb), (f + .007, y + .004), (f - .007, y + .004)], .012, mat, .002); s.cyl(f - .007, f + .007, y, max(np.interp(f, [p[0] for p in prof], [p[1] for p in prof]) + .0025, .01), mat, n=8)
		if turret is not None: s.rod((0, y, turret), (0, y + .028, turret), .009, mat, 5); s.rod((0, y, turret), (.027, y, turret), .009, mat, 5)


def stock_w(butt=.021, wrist=.018, fore=.0225, f_b=-.28, f_w=-.02, f_r=.06):
	return lambda f, y: float(np.interp(f, [f_b, f_w, f_r], [butt, wrist, fore]))


def handguard(g, f0, f1, y, r0, r1, n=10, mat='wood'):
	g.lathe([(f0, r0), (f1, r1)], y, mat, n)


def m1_garand():
	g = Gun(); Y = .048
	g.slab([(-.285, .000), (-.09, .022), (-.05, .020), (-.015, .014), (.01, .026), (.035, .040), (.225, .040), (.245, .034), (.40, .034), (.592, .034), (.592, .012), (.40, .004), (.24, -.006), (.06, -.012), (.02, -.020), (-.02, -.028), (-.06, -.044), (-.285, -.130)], stock_w(.0215, .0185, .0235), 'wood', .0115, rounded=True)
	g.slab([(-.291, .001), (-.284, .001), (-.284, -.131), (-.291, -.129)], .0205, 'steel', .002)  # butt plate
	handguard(g, .235, .415, Y - .002, .0225, .0205); g.cyl(.412, .426, Y - .006, .0225, 'steel', n=10); handguard(g, .426, .592, Y - .004, .020, .0175)
	g.slab([(-.012, .010), (.05, .020), (.232, .028), (.236, .06), (.21, .069), (.17, .064), (.075, .064), (.055, .075), (.012, .075), (-.002, .058), (-.016, .030)], .0178, 'steel', .005)  # receiver
	g.box(.075, .165, .058, .0675, .0105, 'dark', .001)  # open top with the en-bloc clip
	g.node = 'BoltMesh'; g.lathe([(.07, .0095), (.16, .0095)], .062, 'bright', 8); g.slab([(.10, .054), (.125, .054), (.122, .066), (.104, .066)], .006, 'steel', .002, .022); g.rod((.024, .061, .112), (.041, .064, .112), .0055, 'steel', 6); g.box(.12, .30, .036, .046, .0035, 'steel', .001, .0225); g.node = None
	g.aperture(.018, .0795, .070, hw=.0095); g.rod((-.024, .0635, .020), (.026, .0635, .020), .0070, 'steel', 8)  # rear sight and knobs
	g.lathe([(.59, .0085), (.822, .0082)], Y, 'steel', 8); g.lathe([(.585, .0135), (.60, .0135), (.605, .0115), (.775, .0115), (.782, .0085), (.79, .0085)], .026, 'steel', 10)  # barrel, gas cylinder
	g.slab([(.735, .014), (.79, .018), (.79, .056), (.772, .060), (.735, .052)], .0095, 'steel', .003)  # gas cylinder block
	for s in (1, -1): g.slab([(.765, .056), (.788, .056), (.785, .086), (.771, .086)], .0012, 'steel', 0, s * .0086)
	g.post(.777, .0795, .056)
	g.guard(.035, .125, -.008, .034, 'steel'); g.trigger(.075, -.010); g.wire([(0, -.004, .37), (0, -.018, .365), (0, -.018, .415), (0, -.002, .41)], .002, 'steel')
	g.at('Muzzle', 0, Y, .824); g.at('LeftHand', 0, .004, .34); g.at('Sight', 0, .0795, -.06); g.at('Mag', 0, .066, .12); return g


def m1_carbine():
	g = Gun(); Y = .046
	g.slab([(-.275, .004), (-.085, .020), (-.05, .016), (-.012, .014), (.02, .034), (.20, .036), (.455, .034), (.455, .014), (.30, .006), (.17, -.002), (.08, -.008), (.03, -.015), (-.005, -.032), (-.035, -.046), (-.07, -.040), (-.275, -.112)], stock_w(.018, .0165, .0195), 'wood', .010, rounded=True)
	g.slab([(-.280, .005), (-.274, .005), (-.274, -.113), (-.280, -.112)], .0175, 'steel', .002)
	handguard(g, .215, .455, Y - .003, .0185, .0165); g.slab([(.452, .012), (.466, .012), (.466, .062), (.452, .062)], .0175, 'steel', .005)
	g.slab([(-.012, .010), (.04, .020), (.212, .026), (.212, .052), (.195, .060), (.06, .060), (.03, .066), (-.004, .060), (-.018, .030)], .0155, 'steel', .005)
	g.node = 'BoltMesh'; g.lathe([(.055, .008), (.15, .008)], .058, 'bright', 8); g.box(.10, .27, .034, .044, .003, 'steel', .001, .0185); g.rod((.018, .052, .105), (.036, .054, .105), .005, 'steel', 6); g.node = None
	g.aperture(.008, .0745, .058, ro=.0082, hw=.0085)
	g.lathe([(.455, .0085), (.62, .0075)], Y, 'steel', 8); g.cyl(.585, .602, Y, .0115, 'steel')
	for s in (1, -1): g.slab([(.584, .054), (.603, .054), (.600, .081), (.588, .081)], .0012, 'steel', 0, s * .0080)
	g.post(.5935, .0745, .054)
	g.guard(.03, .11, -.010, .030, 'steel'); g.trigger(.066, -.010)
	g.node = 'MagMesh'; g.slab([(.120, .012), (.160, .012), (.163, -.112), (.123, -.115)], .0095, 'mag', .003); g.node = None
	g.slab([(.114, -.010), (.166, -.010), (.166, .004), (.114, .004)], .0125, 'steel', .003)
	g.at('Muzzle', 0, Y, .622); g.at('LeftHand', 0, .006, .30); g.at('Sight', 0, .0745, -.07); g.at('Mag', 0, .01, .14); return g


def bar():
	g = Gun(); Y = .062
	g.slab([(-.365, .008), (-.13, .034), (-.03, .056), (-.012, .056), (-.012, .012), (-.05, -.004), (-.12, -.028), (-.365, -.108)], stock_w(.022, .021, .021, -.36, -.12, 0), 'wood', .012, rounded=True)
	g.slab([(-.372, .010), (-.364, .010), (-.364, -.109), (-.372, -.107)], .021, 'steel', .002); g.slab([(-.365, .014), (-.30, .021), (-.300, .025), (-.365, .018)], .012, 'steel', .001)
	g.slab([(-.022, .004), (.014, .004), (.008, -.030), (-.014, -.092), (-.050, -.086), (-.034, -.036)], .0165, 'wood', .009, rounded=True)  # pistol grip
	g.slab([(-.020, .000), (.275, .000), (.275, .076), (.23, .080), (.03, .080), (-.020, .066)], .0215, 'steel', .005)  # receiver
	g.box(.12, .20, .046, .066, .001, 'dark', 0, .0215); g.box(.10, .125, .01, .04, .003, 'steel', .001, -.023)
	g.node = 'BoltMesh'; g.box(.20, .222, .050, .062, .011, 'steel', .003, -.030); g.node = None
	g.slab([(.275, .004), (.50, .010), (.50, .058), (.46, .066), (.275, .070)], .0245, 'wood', .012, rounded=True)  # forearm
	g.lathe([(.27, .0165), (.32, .0145), (.50, .012), (.79, .0105)], Y + .004, 'steel', 10); g.lathe([(.50, .0115), (.735, .0115), (.74, .009), (.76, .009)], .032, 'steel', 8)  # barrel, gas tube
	g.slab([(.715, .024), (.745, .024), (.745, .066), (.715, .066)], .0085, 'steel', .003)
	g.lathe([(.785, .0145), (.80, .0155), (.85, .0145), (.858, .012)], Y + .004, 'steel', 10); g.bipod(.782, .060, .30)
	g.slab([(.745, .070), (.772, .070), (.768, .090), (.752, .090)], .0045, 'steel', .0012); g.post(.760, .1005, .088); g.slab([(-.006, .074), (.062, .076), (.058, .084), (.0, .0855)], .0105, 'steel', .002); g.aperture(.004, .1005, .083, hw=.0085)
	g.guard(.018, .10, .002, .036, 'steel'); g.trigger(.055, .002)
	g.node = 'MagMesh'; g.slab([(.118, .018), (.196, .018), (.200, -.112), (.122, -.118)], .0125, 'mag', .003); g.node = None
	g.at('Muzzle', 0, Y + .004, .86); g.at('LeftHand', 0, .006, .39); g.at('Sight', 0, .1005, -.09); g.at('Mag', 0, .016, .158); return g


def mg42():
	g = Gun(); Y = .062
	g.slab([(-.365, .062), (-.355, .082), (-.26, .080), (-.20, .086), (-.135, .086), (-.135, .034), (-.20, .036), (-.27, .012), (-.345, -.052), (-.362, -.045)], lambda f, y: float(np.interp(f, [-.36, -.25, -.13], [.021, .016, .021])), 'bakelite', .010, rounded=True)
	g.slab([(-.138, .026), (.265, .022), (.265, .082), (.24, .088), (-.138, .088)], .0225, 'steel', .004)
	g.slab([(-.02, .088), (.225, .088), (.220, .106), (.05, .112), (-.005, .104)], .0215, 'steel', .005)  # feed cover
	g.box(.105, .165, .070, .086, .034, 'steel', .003); g.box(.110, .160, .074, .083, .0345, 'dark', 0)
	g.slab([(.262, .032), (.735, .036), (.735, .090), (.262, .094)], .0215, 'shroud', .006, dens=1.15)  # perforated barrel shroud
	g.lathe([(.735, .0165), (.752, .0165), (.757, .0125), (.80, .0135), (.852, .0225), (.856, .0195)], Y, 'steel', 10, dens=.9)
	g.cyl(.8562, .857, Y, .010, 'dark', n=8)
	g.slab([(-.010, .026), (.028, .026), (.018, -.012), (-.002, -.086), (-.036, -.080), (-.022, -.02)], .0155, 'bakelite', .006); g.slab([(-.02, .026), (.095, .024), (.095, .014), (.02, .010)], .014, 'steel', .002)
	g.guard(.022, .092, .014, .036, 'steel'); g.trigger(.052, .012)
	g.node = 'BoltMesh'; g.box(.03, .20, .046, .056, .002, 'steel', 0, .0235); g.slab([(.045, .040), (.066, .040), (.066, .062), (.045, .062)], .014, 'steel', .003, .036); g.node = None
	g.bipod(.665, .036, .335, spread=.026)
	g.slab([(.700, .086), (.724, .086), (.718, .108), (.706, .108)], .0045, 'steel', .0012); g.post(.712, .1205, .106); g.slab([(.180, .100), (.255, .092), (.257, .100), (.190, .1105)], .0085, 'steel', .002); g.notch(.192, .1205, .106, hw=.0095, gap=.0026, depth=.0042)
	g.node = 'MagMesh'; g.lathe([(.082, .058), (.088, .064), (.182, .064), (.188, .058)], .040, 'drum', 12, -.088); g.slab([(.095, .076), (.175, .076), (.175, .096), (.095, .096)], .022, 'drum', .004, -.050); g.node = None
	g.at('Muzzle', 0, Y, .86); g.at('LeftHand', 0, .030, .30); g.at('Sight', 0, .1205, .03); g.at('Mag', -.05, .07, .135); return g


def _mauser(g, sniper=False):
	Y = .050; g.opt['lean'] = sniper
	g.slab([(-.300, -.004), (-.09, .020), (-.055, .018), (-.02, .012), (.015, .028), (.04, .038), (.21, .038), (.24, .032), (.45, .034), (.665, .036), (.672, .030), (.672, .018), (.55, .010), (.35, .002), (.22, -.008), (.06, -.010), (.025, -.018), (-.002, -.034), (-.03, -.046), (-.07, -.046), (-.300, -.126)], stock_w(.0205, .0175, .022, -.29), 'wood', .0105, tag='disc', rounded=not sniper)
	g.slab([(-.306, -.003), (-.299, -.003), (-.299, -.127), (-.306, -.125)], .0195, 'steel', .002)
	handguard(g, .225, .56, Y - .003, .0195, .0165, 9)
	g.slab([(-.045, .008), (.03, .018), (.215, .026), (.215, .058), (.18, .064), (.148, .064), (.142, .056), (.055, .056), (.045, .064), (.0, .062), (-.026, .050), (-.050, .024)], .0162, 'steel', .005)
	g.lathe([(.21, .0145), (.24, .0135), (.30, .0105), (.56, .0095), (.808, .0078)], Y, 'steel', 8)
	g.slab([(.553, .008), (.568, .008), (.568, .068), (.553, .068)], .0195, 'steel', .006); g.slab([(.655, .015), (.690, .018), (.690, .052), (.678, .062), (.655, .062)], .0155, 'steel', .006)  # bands
	g.rod((0, .030, .67), (0, .034, .775), .003, 'bright', 4)
	g.slab([(.215, .060), (.302, .060), (.302, .066), (.225, .0725), (.215, .0725)], .0078, 'steel', .002)  # tangent sight
	if not sniper: g.notch(.219, .0780, .071)
	g.slab([(.775, .054), (.796, .054), (.793, .064), (.778, .064)], .0055, 'steel', .0015); g.post(.7855, .0780, .060)
	g.lathe([(.772, .0110), (.799, .0110)], .0755, 'steel', 6 if sniper else 10, caps=(False, False)); q = g.parts[-1].copy(); q.F = q.F[:, ::-1]; q.mat = 'steel'; g.parts.append(q)  # hood, open both ends
	g.node = 'BoltMesh'; g.lathe([(-.062, .006), (-.055, .0105), (-.03, .0115), (-.028, .0092), (.13, .0092)], .056, 'bright', 7 if sniper else 8); g.wire([(.004, .056, .022), (.028, .050, .022), (.038, .030, .020), (.042, .008, .016)], .0045, 'bright', 5)
	g.add(loft(g.nm(), [ring((.0435 + .002 * i, .006 - q, -.016), r, 8, (0, -1, 0), (0, 0, -1)) for i, (q, r) in enumerate(((-.006, .005), (0, .0095), (.008, .0095), (.014, .005)))], True, True, mat='bright')); g.node = None
	g.guard(.018, .115, -.012, .032, 'steel'); g.trigger(.055, -.012); g.slab([(.10, -.018), (.225, -.014), (.225, -.004), (.10, -.006)], .013, 'steel', .003)
	g.at('Muzzle', 0, Y, .81); g.at('LeftHand', 0, .002, .33); g.at('Mag', 0, .05, .11)
	return g


def kar98k():
	g = _mauser(Gun()); g.at('Sight', 0, .0780, -.02); return g


def kar98k_zf():
	g = _mauser(Gun(), True); g.scope(.112, [(-.075, .0165), (-.035, .0165), (-.028, .0132), (.13, .0132), (.145, .0195), (.215, .0195)], ((-.002, .058), (.165, .060)), turret=.055); g.at('Sight', 0, .112, -.15); return g


def m1903a4():
	g = Gun(); Y = .049; g.opt['lean'] = True
	g.slab([(-.290, .000), (-.08, .022), (-.045, .018), (-.012, .012), (.015, .028), (.04, .038), (.21, .038), (.24, .032), (.45, .033), (.640, .034), (.640, .016), (.45, .008), (.30, .000), (.22, -.008), (.06, -.010), (.03, -.016), (.004, -.036), (-.025, -.050), (-.058, -.046), (-.290, -.128)], stock_w(.021, .018, .022), 'wood', .0105)
	g.slab([(-.296, .001), (-.289, .001), (-.289, -.129), (-.296, -.127)], .020, 'steel', .002)
	handguard(g, .225, .635, Y - .003, .0195, .0165)
	g.slab([(-.045, .008), (.03, .018), (.215, .026), (.215, .058), (.19, .064), (.145, .064), (.138, .055), (.055, .055), (.045, .064), (.0, .062), (-.026, .050), (-.050, .024)], .0162, 'steel', .005)
	g.lathe([(.21, .0145), (.30, .0105), (.56, .0095), (.806, .0078)], Y, 'steel', 8)
	g.slab([(.440, .006), (.454, .006), (.454, .067), (.440, .067)], .0195, 'steel', .006); g.slab([(.625, .012), (.668, .016), (.668, .052), (.656, .062), (.625, .062)], .0160, 'steel', .006); g.slab([(.668, .018), (.705, .024), (.705, .034), (.668, .036)], .005, 'steel', .002)
	g.node = 'BoltMesh'; g.lathe([(-.070, .0085), (-.058, .0085), (-.055, .0105), (-.03, .0115), (-.028, .0092), (.13, .0092)], .056, 'bright', 8); g.wire([(.004, .056, .020), (.026, .048, .020), (.036, .028, .012), (.040, .008, .002)], .0045, 'bright', 6)
	g.add(loft(g.nm(), [ring((.041 + .002 * i, .006 - q, 0), r, 8, (0, -1, 0), (0, 0, -1)) for i, (q, r) in enumerate(((-.006, .005), (0, .0095), (.008, .0095), (.014, .005)))], True, True, mat='bright')); g.node = None
	g.guard(.018, .115, -.012, .032, 'steel'); g.trigger(.055, -.012); g.slab([(.10, -.018), (.22, -.014), (.22, -.004), (.10, -.006)], .013, 'steel', .003)
	g.box(-.005, .20, .062, .072, .010, 'steel', .003); g.scope(.098, [(-.085, .0125), (-.040, .0125), (-.034, .0100), (.17, .0100), (.178, .0125), (.205, .0125)], ((.012, .070), (.165, .070)), turret=.065)
	g.at('Muzzle', 0, Y, .808); g.at('LeftHand', 0, .001, .33); g.at('Sight', 0, .098, -.155); g.at('Mag', 0, .05, .11); return g


def g43():
	g = Gun(); Y = .052
	g.slab([(-.300, .000), (-.09, .024), (-.055, .021), (-.018, .014), (.015, .028), (.04, .040), (.235, .040), (.25, .034), (.505, .036), (.505, .010), (.35, .000), (.22, -.008), (.06, -.012), (.028, -.018), (.0, -.036), (-.03, -.050), (-.066, -.046), (-.300, -.128)], stock_w(.0205, .018, .0245, -.29), 'wood', .0115, rounded=True)
	g.slab([(-.306, .001), (-.299, .001), (-.299, -.129), (-.306, -.127)], .0195, 'steel', .002)
	handguard(g, .245, .505, Y - .002, .0225, .0190)
	g.slab([(-.040, .008), (.03, .018), (.245, .028), (.245, .064), (.232, .074), (.05, .076), (.02, .070), (-.022, .060), (-.045, .028)], .0172, 'steel', .005)
	g.box(.085, .185, .066, .077, .0125, 'dark', .001)
	g.node = 'BoltMesh'; g.box(.078, .19, .064, .0795, .0105, 'bright', .003); g.slab([(.095, .062), (.118, .062), (.116, .076), (.097, .076)], .010, 'steel', .003, -.028); g.node = None
	g.slab([(.50, .008), (.516, .008), (.516, .072), (.50, .072)], .0205, 'steel', .006)
	g.lathe([(.51, .0110), (.70, .0095), (.79, .0088), (.792, .0115), (.826, .0115)], Y, 'steel', 8); g.slab([(.572, .040), (.640, .040), (.640, .076), (.628, .084), (.582, .084), (.572, .074)], .0105, 'steel', .004); g.rod((0, .078, .50), (0, .078, .58), .0065, 'steel', 6); g.rod((0, .028, .51), (0, .032, .72), .003, 'bright', 5)
	g.slab([(.752, .056), (.782, .056), (.778, .070), (.757, .070)], .006, 'steel', .0015); g.post(.7665, .0875, .066)
	g.lathe([(.752, .0112), (.782, .0112)], .0850, 'steel', 10, caps=(False, False)); q = g.parts[-1].copy(); q.F = q.F[:, ::-1]; g.parts.append(q)
	g.slab([(.215, .066), (.302, .066), (.302, .074), (.228, .0815), (.215, .0815)], .0080, 'steel', .002); g.notch(.2195, .0875, .080)
	g.guard(.018, .092, -.012, .032, 'steel'); g.trigger(.053, -.012)
	g.node = 'MagMesh'; g.slab([(.098, .012), (.178, .012), (.182, -.070), (.104, -.078)], .0125, 'mag', .003); g.node = None
	g.at('Muzzle', 0, Y, .828); g.at('LeftHand', 0, .001, .33); g.at('Sight', 0, .0875, -.02); g.at('Mag', 0, .01, .138); return g


def m3_grease():
	g = Gun(); Y = .056
	g.lathe([(-.075, .017), (-.070, .0225), (.182, .0225), (.187, .0165), (.215, .0165)], Y, 'park', 12); g.lathe([(.215, .0088), (.415, .0088)], Y, 'steel', 8)
	g.slab([(-.066, .040), (.120, .040), (.112, .028), (.02, .020), (-.050, .022)], .0125, 'park', .004)
	g.slab([(-.020, .028), (.020, .028), (.014, -.010), (-.004, -.078), (-.040, -.074), (-.030, -.02)], .0150, 'park', .005, tag='grip')
	g.slab([(.108, .046), (.158, .046), (.158, -.030), (.108, -.026)], .0175, 'park', .004)
	g.slab([(.045, .072), (.130, .072), (.126, .083), (.049, .083)], .0115, 'park', .003); g.aperture(-.047, .0885, .072, ro=.0080, hw=.0085, mat='park'); g.post(.161, .0885, .076, .0013, 'sight')
	g.wire([(0, .022, .030), (0, -.012, .034), (0, -.018, .050), (0, -.016, .092), (0, .030, .108)], .0030, 'park', 5); g.trigger(.055, .024)
	g.node = 'BoltMesh'; g.box(.052, .124, .080, .0855, .0125, 'park', .002); g.node = None
	for s in (1, -1): g.wire([(s * .0225, .050, .10), (s * .0235, .050, -.07), (s * .0235, .040, -.27), (s * .022, .024, -.300), (s * .020, -.080, -.306), (0, -.092, -.306)], .0036, 'steel', 5)
	g.node = 'MagMesh'; g.slab([(.116, .030), (.150, .030), (.152, -.205), (.118, -.208)], .0145, 'mag', .003); g.node = None
	g.at('Muzzle', 0, Y, .417); g.at('LeftHand', 0, -.045, .133); g.at('Sight', 0, .0885, -.17); g.at('Mag', 0, .02, .133); return g


def mp40():
	g = Gun(); Y = .064
	g.lathe([(-.105, .016), (-.098, .0195), (.180, .0195), (.186, .0165), (.225, .0165), (.230, .0095), (.445, .0085), (.447, .0115), (.468, .0115)], Y, 'steel', 10)
	g.slab([(-.098, .052), (.165, .052), (.165, .020), (.12, .010), (.02, .012), (-.090, .024)], .0165, 'bakelite', .006)
	g.slab([(-.022, .020), (.018, .020), (.010, -.014), (-.008, -.080), (-.044, -.076), (-.030, -.02)], .0140, 'bakelite', .006, tag='grip')
	g.slab([(.160, .062), (.215, .062), (.212, -.014), (.166, -.014)], .0165, 'steel', .004); g.slab([(.232, .054), (.400, .054), (.396, .042), (.240, .040)], .0065, 'bakelite', .003)
	g.slab([(.415, .072), (.436, .072), (.433, .084), (.419, .084)], .005, 'steel', .0015); g.post(.426, .0980, .080)
	g.lathe([(.416, .0110), (.436, .0110)], .0955, 'steel', 10, caps=(False, False)); q = g.parts[-1].copy(); q.F = q.F[:, ::-1]; g.parts.append(q)
	g.slab([(.088, .080), (.132, .080), (.128, .088), (.094, .0895)], .0088, 'steel', .002); g.notch(.100, .0980, .0885, hw=.0085)
	g.node = 'BoltMesh'; g.wire([(-.014, .072, .060), (-.034, .074, .060), (-.040, .076, .050)], .0055, 'bright', 6); g.node = None
	g.guard(.016, .090, .014, .034, 'steel'); g.trigger(.050, .014)
	for s in (1, -1): g.wire([(s * .019, .038, -.060), (s * .019, .038, -.09), (s * .015, .030, -.300)], .0046, 'steel', 4)
	g.slab([(-.318, .052), (-.304, .056), (-.298, .030), (-.302, -.040), (-.316, -.050)], .0125, 'steel', .003); g.rod((-.024, .038, -.060), (.024, .038, -.060), .012, 'steel', 8)
	g.node = 'MagMesh'; g.slab([(.172, .030), (.205, .030), (.203, -.188), (.170, -.190)], .0125, 'mag', .003); g.node = None
	g.at('Muzzle', 0, Y, .47); g.at('LeftHand', 0, -.045, .189); g.at('Sight', 0, .0980, -.12); g.at('Mag', 0, .02, .188); return g


# ------------------------------------------------------------------ pistols: Sight is the eye 0.45 m behind the rear sight
def m1911a1():
	g = Gun(); Y = .047; F = .0112
	# frame: dust cover, trigger area, grip tang
	g.slab([(-.056, .031), (-.040, .0345), (.128, .0345), (.128, .022), (.060, .018), (.026, .017), (.018, .006), (.004, -.066), (-.041, -.066), (-.038, -.050), (-.034, -.034), (-.030, .006), (-.040, .019), (-.057, .024)], lambda f, y: .0102, 'pist', .0022, tag='frame', dens=1.)
	for s in (1, -1):
		g.slab([(-.027, .012), (.016, .012), (.003, -.060), (-.034, -.060)], .0026, 'walnut', .0016, s * .0116, tag='grip')
	g.node = 'BoltMesh'
	g.slab([(-.046, .0335), (.163, .0335), (.163, .054), (.160, .0585), (-.040, .0585), (-.046, .053)], F, 'pist', .0030, tag='slide')
	g.box(.056, .088, .0475, .0592, .0088, 'dark', .0008, .0032, tag='port')  # ejection port, right side
	g.notch(-.030, .0634, .0580, hw=.0062, gap=.0017, depth=.0030, t=.0040, mat='pist'); g.post(.151, .0634, .0580, .0014)
	g.node = None
	g.lathe([(.1625, .0088), (.1660, .0088)], Y, 'pist', 14, dens=1.2); g.lathe([(.1655, .0072), (.1690, .0068)], Y, 'bright', 14); g.cyl(.1690, .1693, Y, .0044, 'dark', n=10)
	g.lathe([(.1625, .0066), (.1645, .0062)], .0375, 'pist', 12)
	g.slab([(-.046, .036), (-.056, .046), (-.0585, .0545), (-.0535, .0560), (-.047, .050), (-.042, .040)], .0034, 'pist', .0011)  # hammer spur
	g.guard(.026, .068, .0185, .0265, 'pist', hw=2.6, r=.0019); g.slab([(.036, .017), (.044, .017), (.0425, .006), (.040, -.0035), (.037, -.0035), (.0385, .006)], .0030, 'pist', .0009)
	g.slab([(-.027, .0215), (.004, .0245), (.004, .0285), (-.027, .0275)], .0014, 'pist', .0006, -.0118); g.slab([(.018, .0245), (.040, .0265), (.040, .0305), (.018, .0300)], .0014, 'pist', .0006, -.0118)  # safety, slide stop
	g.rod((-.0098, .0085, .0130), (-.0128, .0085, .0130), .0026, 'pist', 8)  # magazine catch
	g.slab([(-.041, -.0655), (.003, -.0655), (.003, -.0695), (-.041, -.0695)], .0085, 'pist', .0012); g.node = 'MagMesh'
	g.slab([(-.021, .018), (.010, .018), (-.0025, -.0725), (-.0375, -.0725)], .0070, 'mag', .0012); g.slab([(-.041, -.0695), (.0035, -.0695), (.0035, -.0730), (-.041, -.0730)], .0098, 'pist', .0010); g.node = None
	g.at('Muzzle', 0, Y, .1695); g.at('LeftHand', 0, -.026, .022); g.at('Sight', 0, .0634, -.028 - .45); g.at('Mag', 0, -.066, -.020); return g


def p38():
	g = Gun(); Y = .0475
	g.slab([(-.050, .0325), (-.040, .0358), (.112, .0358), (.112, .0225), (.062, .0190), (.028, .018), (.019, .006), (.007, -.064), (-.036, -.064), (-.031, -.030), (-.029, .004), (-.036, .018), (-.052, .0255)], .0108, 'pist', .0022, tag='frame')
	g.slab([(-.0300, .0165), (.0175, .0165), (.0165, .004), (.0055, -.0600), (-.0350, -.0600), (-.0300, -.030), (-.0278, .004)], .0150, 'bakelite', .0045, tag='grip')
	g.node = 'BoltMesh'
	g.slab([(-.050, .0350), (.070, .0350), (.070, .0560), (.066, .0600), (-.040, .0600), (-.050, .0520)], .0122, 'pist', .0032, tag='slide')
	for s in (1, -1): g.slab([(.066, .0350), (.112, .0350), (.112, .0440), (.107, .0485), (.066, .0520)], .0026, 'pist', .0011, s * .0096)
	g.notch(-.0245, .0650, .0595, hw=.0062, gap=.0017, depth=.0032, t=.0038, mat='pist'); g.rod((-.0118, .047, -.030), (-.0150, .047, -.030), .0050, 'pist', 10); g.slab([(-.030, .0445), (-.030, .0495), (-.012, .0505), (-.012, .0475)], .0012, 'pist', .0004, -.0145)
	g.node = None
	g.lathe([(.060, .0092), (.074, .0092), (.077, .0076), (.166, .0072), (.1665, .0082), (.1715, .0082), (.1725, .0074)], Y, 'pist', 10); g.cyl(.1725, .1728, Y, .0046, 'dark', n=10)
	g.slab([(.1575, .0530), (.1690, .0530), (.1665, .0600), (.1610, .0600)], .0016, 'pist', .0004); g.post(.1640, .0650, .0590, .0013); g.box(.071, .108, .0340, .0400, .0070, 'pist', .0015)
	g.slab([(-.049, .038), (-.0590, .048), (-.0600, .0545), (-.0550, .0560), (-.0500, .0520), (-.0455, .042)], .0036, 'pist', .0011)
	g.guard(.026, .070, .0195, .0275, 'pist', hw=2.6, r=.0019); g.slab([(.037, .019), (.0455, .019), (.0440, .008), (.0420, -.0035), (.0390, -.0035), (.0402, .008)], .0030, 'pist', .0009)
	g.slab([(.020, .0255), (.045, .0265), (.045, .0310), (.020, .0305)], .0013, 'pist', .0006, -.0122); g.slab([(.074, .0245), (.090, .0245), (.087, .0300), (.077, .0300)], .0013, 'pist', .0006, -.0122)
	g.node = 'MagMesh'; g.slab([(-.020, .018), (.012, .018), (.0005, -.0655), (-.0325, -.0655)], .0070, 'mag', .0012); g.slab([(-.037, -.0645), (.0085, -.0645), (.0085, -.0695), (-.040, -.0695)], .0112, 'pist', .0014); g.node = None
	g.at('Muzzle', 0, Y, .173); g.at('LeftHand', 0, -.026, .024); g.at('Sight', 0, .0650, -.0245 - .45); g.at('Mag', 0, -.064, -.016); return g


# ------------------------------------------------------------------ grenades, standing along Y, centred on the grip
def upright(parts):  # built along the barrel axis, turned so forward points up
	R = rotm('x', math.pi / 2)
	for p in parts: p.V = p.V @ R.T
	return parts


def frag_us():
	g = Gun(); g.lathe([(-.046, .012), (-.040, .021), (-.018, .0285), (.012, .0285), (.032, .021), (.038, .013)], 0, 'mk2', 12); g.lathe([(.036, .0125), (.058, .0125), (.062, .009)], 0, 'park', 8)
	g.wire([(0, .010, .062), (0, .020, .060), (0, .0335, .034), (0, .036, -.020), (0, .034, -.040)], .0028, 'od', 4, flat=2.0); g.wire([(.012 + .013 * math.sin(a), .0, .052 + .013 * math.cos(a) - .012) for a in np.linspace(.3, 5.9, 7)], .0011, 'bright', 4); g.up = 1; return g


def frag_de():
	g = Gun(); g.lathe([(-.105, .0095), (-.100, .0125), (-.085, .0125), (-.080, .0105), (.10, .0105)], 0, 'wood', 8); g.lathe([(-.112, .0118), (-.100, .0132), (-.086, .0132)], 0, 'steel', 8); g.lathe([(.098, .0135), (.112, .0145), (.114, .0325), (.196, .0325), (.200, .028)], 0, 'field', 12); g.up = 1; return g


def rifle_grenade():
	g = Gun(); g.lathe([(-.150, .0125), (-.030, .0125), (-.010, .0135), (.012, .0270), (.050, .0285), (.075, .0250), (.105, .0115), (.112, .0060)], 0, 'od', 10); g.lathe([(-.150, .0275), (-.110, .0275)], 0, 'od', 10, caps=(False, False)); q = g.parts[-1].copy(); q.F = q.F[:, ::-1]; g.parts.append(q)
	for a in range(3):
		t = a * math.pi / 3; p = box(g.nm(), (0, 0, .130), (.055, .0014, .040), rotm('z', t), taper=(1, 1), mat='od', back=True); g.add(p)
	return g


def smoke():
	g = Gun(); g.lathe([(-.062, .027), (-.058, .0300), (.052, .0300), (.056, .027)], 0, 'smoke', 12); g.lathe([(.055, .0125), (.074, .0125), (.078, .009)], 0, 'park', 8); g.wire([(0, .010, .078), (0, .020, .076), (0, .0355, .050), (0, .037, -.010), (0, .036, -.030)], .0028, 'od', 4, flat=2.0); g.wire([(.012 + .013 * math.sin(a), 0, .068 + .013 * math.cos(a) - .012) for a in np.linspace(.3, 5.9, 7)], .0011, 'bright', 4); g.up = 1; return g


GUNS = dict(m1_garand=m1_garand, g43=g43, bar=bar, mg42=mg42, m1_carbine=m1_carbine, kar98k=kar98k, m3_grease=m3_grease, mp40=mp40, m1903a4=m1903a4, kar98k_zf=kar98k_zf, m1911a1=m1911a1, p38=p38)
SMALL = dict(frag_us=frag_us, frag_de=frag_de, rifle_grenade=rifle_grenade, smoke=smoke)
US = {'m1911a1', 'm1_garand', 'bar', 'm1_carbine', 'm3_grease', 'm1903a4', 'frag_us', 'rifle_grenade', 'smoke'}


def paint_gun(name, g, at, ao):
	C = Canvas(at); us = name in US; seed = sum(map(ord, name)) * .37
	E = at.hard_edges(g.parts, 30); base = {'sight': rgb('24272a'), 'pist': rgb('474b47') if us else rgb('2b3037'), 'steel': rgb('43484a') if us else rgb('363c43'), 'scope': rgb('2a2d30'), 'park': rgb('545a52'), 'mag': rgb('4a4f4d') if us else rgb('3b4147'), 'bright': rgb('84878a'), 'shroud': rgb('3a4046'), 'drum': rgb('5a6058'), 'od': rgb('565b36'), 'mk2': rgb('4e5532'), 'field': rgb('4d564c'), 'smoke': rgb('66706a')}
	for k, p in at.src.items():
		R = Reg(C, k); m = p.mat; P, N = R.P, R.N; f, y = -P[..., 2], P[..., 1]
		near = E[np.array([np.all(np.maximum(np.minimum(a, b) - p.V.max(0), p.V.min(0) - np.maximum(a, b)) < .004) for a, b in E], bool)] if len(E) else E
		d = seg_dist(P, near) if len(near) else np.full(R.h.shape, 9., np.float32); wn = noise3(P + seed, 45, 3) * .5 + .5
		if m == 'wood':
			wood(R, rgb('5e4029') if us else rgb('614831'), 2, .6)
			if getattr(p, 'tag', '') == 'disc' and k.endswith('_s'):  # sling slot and washer in the butt
				q = sd_box(f, y, -.215, -.040, .021, .0065, .006); R.mix(aa(q, .001), rgb('17120e')); e = np.exp(-((q - .002) / .002) ** 2); R.mul(1 - .3 * e); b = np.hypot(f + .165, y + .035) - .008; R.mix(aa(b, .001), rgb('70747a')); R.mul(1 - .5 * np.exp(-((b) / .0016) ** 2))
			hand = np.exp(-((f - .33) / .09) ** 2) + np.exp(-((f + .01) / .05) ** 2); R.mul(1 - .14 * hand); R.r -= .10 * hand  # darkened and polished by hands
			fig = noise3(P * [40, 40, 7] + seed, 1, 3); R.mul(1 + .09 * fig); pore = noise3(P * [900, 900, 28], 1, 1); R.mul(1 - .16 * smooth(.35, .8, pore)); R.h -= .00012 * smooth(.35, .8, pore)
			R.mul(1 + .24 * np.exp(-(d / .0022) ** 2)); k2 = smooth(.60, .72, wn) * np.exp(-(d / .0035) ** 2); R.mix(k2 * .35, rgb('8a6a4a'))
		elif m == 'bakelite':
			R.a[:] = rgb('30211a') if name in ('mp40', 'p38') else rgb('3d291c'); R.r[:] = .42; R.mul(1 + .10 * noise3(P * [1, 1, .4], 60, 3)); R.mul(1 + .4 * np.exp(-(d / .0022) ** 2))
			if getattr(p, 'tag', '') == 'grip': w_ = .0032 if name == 'p38' else .0065; q = np.sin(y / w_ * 6.28); R.h += .0005 * (w_ / .0065) * q; R.mul(1 + .13 * q)
		elif m == 'walnut':  # checkered grip with plain diamonds around the screws
			wood(R, rgb('4f3220'), 1, .5); sd = smooth(.7, .9, abs(N[..., 0])); cz = -.0055 + .185 * y; u, v = f - cz, y; ck = np.maximum(abs(np.sin((u + v) / .0026 * math.pi)), abs(np.sin((u - v) / .0026 * math.pi))); q = np.ones_like(f)
			for y0 in (.0045, -.0525): a = abs(f + .0055 - .185 * y0) / .0065 + abs(y - y0) / .0095; q = np.minimum(q, smooth(.95, 1.1, a))
			ed_ = smooth(.0012, .0022, d); q = q * sd * ed_; R.mul(1 - q * (.10 + .50 * smooth(.93, 1., ck))); R.h -= .0004 * q * smooth(.9, 1., ck); R.mul(1 + .35 * np.exp(-(d / .0011) ** 2))
			for y0 in (.0045, -.0525):
				r = np.hypot(f + .0055 - .185 * y0, y - y0) - .0030; k2 = aa(r, .0003) * sd; R.mix(k2, rgb('6b6e6a')); R.m[:] = np.maximum(R.m, k2 * .5); R.mix(aa(abs(y - y0 - (f + .0055 - .185 * y0) * .5) - .0005, .0003) * k2, rgb('161616')); R.mul(1 - .4 * np.exp(-((r - .0004) / .0005) ** 2) * sd)
		elif m in ('dark', 'inner'): R.a[:] = rgb('0f1011'); R.r[:] = .6
		elif m == 'glass': R.a[:] = rgb('1d2b38'); R.r[:] = .12; R.m[:] = .1; q = (P[..., 0] * .6 + y - y.mean()) / .01; R.mix(np.exp(-((q - .4) / .35) ** 2) * .5, rgb('7fa0b8'))
		else:
			c = base[m]; R.a[:] = c; R.r[:] = .46 if m != 'park' else .6; R.m[:] = .55 if m not in ('od', 'mk2', 'field', 'smoke', 'drum') else .1; f1 = noise3(P, 420, 1); R.mul(1 + .035 * f1 + .05 * noise3(P + seed, 16, 2)); R.h += f1 * .00006; R.r += .09 * noise3(P + 2, 50, 3)
			br = noise3(P * [1, 1, .06], 700, 2); R.mul(1 + .035 * br)
			if m == 'bright': R.m[:] = .8; R.r[:] = .34 + .05 * br; R.mul(1 + .06 * br)
			ew = .0008 if name in ('m1911a1', 'p38') else .0014; wf = noise3(P + seed, 150, 3) * .5 + .5; wear = np.clip(np.exp(-(d / ew) ** 1.3) * (.30 + .8 * wn) + .35 * smooth(.62, .8, wf) * np.exp(-(d / (ew * 3.5)) ** 2), 0, 1)
			metal = m not in ('od', 'mk2', 'field', 'smoke'); R.mix(wear * (.62 if metal else .5), rgb('a7a9a6') if metal else c * 1.6 + .06); R.m[:] = np.maximum(R.m, wear * .75 * metal); R.r[:] = R.r - .1 * wear
			ru = smooth(.68, .9, noise3(P + 11 + seed, 60, 4) * .5 + .5); R.mix(ru * .10, rgb('5a3d29')); R.r += .2 * ru
			if m == 'pist' and getattr(p, 'tag', '') == 'slide':
				sd = smooth(.75, .92, abs(N[..., 0])); a0, a1 = (-.041, -.012) if us else (-.047, -.036); a2, a3 = (0, 0) if us else (-.018, .002)
				if us: z = (f > a0) & (f < a1) & (y > .0355) & (y < .0555); t = np.sin(f / .0021 * 2 * np.pi)
				else: z = (f > a2) & (f < a3) & (y > .0375) & (y < .0560); t = np.sin(f / .0021 * 2 * np.pi)
				R.mul(1 + sd * z * (.42 * t - .10)); R.h += .0005 * t * z * sd
				b = abs(y - .0372) if us else abs(y - .0378); R.mul(1 - .4 * np.exp(-(b / .0005) ** 2) * sd * ~z)
			if m == 'pist' and getattr(p, 'tag', '') == 'frame':
				sd = smooth(.75, .92, abs(N[..., 0])); b = np.hypot(f - .036, y - .0285) - .0021; R.mul(1 - .45 * np.exp(-(b / .0005) ** 2) * sd)
			if m == 'mag':  # pressed ribs
				q = abs(((y * 1 + .2) / .034) % 1 - .5) * .034 - .0035; s = smooth(.6, .9, abs(N[..., 0])); R.h += .0010 * smooth(.0015, -.0015, q) * s; R.mul(1 + s * (.16 * np.exp(-((q) / .0012) ** 2) - .10 * (q < -.001)))
			if m == 'drum':
				R.a[:] = R.a; r = np.hypot(P[..., 0] + .088, y - .040); s = smooth(.8, .95, abs(N[..., 2]))
				for rr in (.022, .044): R.mul(1 + s * (.28 * np.exp(-((r - rr) / .0018) ** 2) - .3 * np.exp(-((r - rr - .004) / .0025) ** 2)))
				q = np.exp(-((f - .135) / .004) ** 2) * (1 - s); R.mul(1 + .25 * q); R.h += .001 * q
			if m == 'shroud':
				side = smooth(.75, .95, abs(N[..., 0])); top = smooth(.75, .95, abs(N[..., 1])); u = ((f - .285) / .062); i = np.floor(u); c0 = (u - i - .5) * .062; ok = (i >= 0) & (i < 7)
				q = np.minimum(sd_box(c0, y, 0, .063, .020, .0085, .0084), 9); h = aa(q, .0009) * side * ok; R.mix(h, rgb('0b0c0e')); R.h -= .003 * h; e = np.exp(-((q - .0014) / .0013) ** 2) * side * ok; R.mul(1 + .75 * e * np.where(y < .063, 1, .25)); R.m[:] = np.where(h > .5, 0, R.m)
				inn = aa(sd_box(c0, y, 0, .063, .022, .0040), .001) * h; R.mix(inn * .5, rgb('3b4045'))  # barrel seen inside
				q = sd_box(c0, P[..., 0], 0, 0, .018, .006, .006); h = aa(q, .0009) * top * ok; R.mix(h, rgb('0b0c0e')); R.mul(1 + .6 * np.exp(-((q - .0014) / .0013) ** 2) * top * ok)
			if getattr(p, 'tag', '') == 'grip': q = (np.sin((f + y) / .004 * 6.28) * np.sin((f - y) / .004 * 6.28)) * smooth(.7, .9, abs(N[..., 0])) * (y < .01); R.h += .0004 * q; R.mul(1 + .12 * q)
			if m == 'steel' and k.endswith('_s') and np.ptp(p.V[:, 2]) > .15:  # receiver: pins, seam lines
				zz = p.V[:, 2]; a0, a1 = -zz.max(), -zz.min(); ym = p.V[:, 1].mean()
				for q in (.12, .3, .82): b = np.hypot(f - a0 - (a1 - a0) * q, y - ym + .012) - .0032; R.mul(1 - .5 * np.exp(-(b / .0011) ** 2)); R.mix(aa(b, .0008) * .5, rgb('8b8e90'))
				b = abs(y - ym - .010); R.mul(1 - .35 * np.exp(-(b / .0009) ** 2) + .18 * np.exp(-((b - .0018) / .0009) ** 2))
			if m == 'mk2':
				an = np.arctan2(y, P[..., 0]); q = np.minimum(abs(((an / (2 * np.pi) * 8) % 1) - .5) * .020, abs(((f + .04) / .0105 % 1) - .5) * .0105); gr = np.exp(-((np.minimum(abs(((an / (2 * np.pi) * 8) % 1)), 1 - ((an / (2 * np.pi) * 8) % 1)) * .020) / .0018) ** 2); gb = (f + .04) / .0130 % 1; g2 = np.exp(-(np.minimum(gb, 1 - gb) * .0130 / .0016) ** 2) * (abs(f + .003) < .040); gr = gr * (abs(f + .003) < .038); G = np.maximum(gr, g2); R.mul(1 - .62 * G); R.h -= .003 * G; R.mix(aa(abs(f - .034) - .0025, .001) * .9, rgb('c2a63c'))
			if m == 'field': R.mix(aa(abs(f - .150) - .0015, .001) * .8, rgb('b9b39c')); R.mul(1 - .4 * np.exp(-((f - .190) / .0015) ** 2))
			if m == 'od' and name == 'rifle_grenade': R.mix(aa(abs(f - .046) - .004, .001) * .9, rgb('c2a63c')); R.mul(1 - .4 * np.exp(-((f - .010) / .0015) ** 2))
			if m == 'smoke': R.mix(aa(abs(f - .030) - .0075, .001) * .9, rgb('c8bf9f')); R.mix(aa(abs(f + .045) - .003, .001) * .9, rgb('4b7ea8') * .9); R.mul(1 - .4 * np.exp(-((abs(f + .002) - .054) / .0016) ** 2) * (1 - .5 * (f > 0)))
	finish(C, ao, .7, topl=.12); return C


def build(name, fn, size=(1024, 512)):
	g = fn(); at = Atlas(*size, pad=2)
	if getattr(g, 'up', 0): pass
	at.add(g.parts); os.makedirs(os.path.dirname(os.path.abspath(__file__)) + '/layouts', exist_ok=True); at.pack(os.path.dirname(os.path.abspath(__file__)) + '/layouts/%s.json' % name).raster(); ao = bake_ao(at, g.parts, step=8 if FAST else 4, rays=20 if FAST else 36, dist=.07); C = paint_gun(name, g, at, ao); im = outputs(C, ao, OUT + name)
	if getattr(g, 'up', 0): upright(g.parts)
	nodes = []
	for n in (None, 'MagMesh', 'BoltMesh'):
		ps = [p for p in g.parts if p.node == n]
		if not ps: continue
		pos = (0, 0, 0) if n is None else g.e['Mag'] if n == 'MagMesh' else tuple(np.mean([p.V.mean(0) for p in ps], 0))
		nodes.append({'name': n or 'Body', 'parts': ps, 'at': at, 'pos': pos})
	for k, v in g.e.items(): nodes.append({'name': k, 'pos': v})
	t = write_glb(OUT + name + '.glb', nodes, im); V = np.concatenate([p.V for p in g.parts]); print(name, t, 'tris', round(at.ppm), 'px/m', V.min(0).round(3), V.max(0).round(3), flush=True)


if __name__ == '__main__':
	os.makedirs(OUT, exist_ok=True); want = [a for a in sys.argv[1:] if not a.startswith('-')]
	for n, f in GUNS.items():
		if not want or n in want: build(n, f)
	for n, f in SMALL.items():
		if not want or n in want: build(n, f, (512, 256))
