"""Writes the white UI icons as SVG (48 x 48). They are tinted in code. Run: python3 make_icons.py"""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
S = 'fill="none" stroke="#fff" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"'
def p(d): return '<path d="%s" fill="#fff"/>' % d
def s(d, w=4): return '<path d="%s" %s/>' % (d, S % w)
def c(x, y, r): return '<circle cx="%s" cy="%s" r="%s" fill="#fff"/>' % (x, y, r)
def o(x, y, r, w=4): return '<circle cx="%s" cy="%s" r="%s" %s/>' % (x, y, r, S % w)
def r(x, y, w, h, a=1): return '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#fff"/>' % (x, y, w, h, a)
def g(t, inner): return '<g transform="%s">%s</g>' % (t, inner)
RIFLE = p("M1 27 L3 21 L15 21 L18 19 L30 19 L31 20.4 L47 20.4 L47 22.4 L33 22.6 L33 24 L20 24.4 L18 28 L15 28 L15 25 L9 26 L3 30 Z")
MG = p("M1 28 L2 20 L10 19 L12 17 L27 17 L28 18.5 L47 18.5 L47 21.5 L28 22 L27 24 L17 24 L16 29 L13 29 L13 24 L8 25 L4 29 Z") + r(18, 24, 6, 8) + s("M35 22 L30 35 M35 22 L41 35", 2.6)
STAR = "M24 5 L29.4 17.8 L43 18.8 L32.6 27.8 L35.8 41.2 L24 34 L12.2 41.2 L15.4 27.8 L5 18.8 L18.6 17.8 Z"
I = {
"rifleman": g("rotate(-38 24 24) translate(-2.5 -3) scale(1.1)", RIFLE),
"lmg": g("translate(-1 -2) scale(1.04)", MG),
"grenadier": r(19, 8, 10, 6) + s("M29 9 L36 13 L36 24", 3) + p("M14 21 C14 15 34 15 34 21 L35 32 C35 41 30 44 24 44 C18 44 13 41 13 32 Z") ,
"medic": p("M18 6 H30 V18 H42 V30 H30 V42 H18 V30 H6 V18 H18 Z"),
"sniper": o(24, 24, 14, 3.6) + s("M24 3 V17 M24 31 V45 M3 24 H17 M31 24 H45", 3.4) + c(24, 24, 2.4),
"supply": p("M6 16 L24 8 L42 16 L24 24 Z M5 19 L22.4 27 V42 L5 34 Z M43 19 L25.6 27 V42 L43 34 Z"),
"men": p("M8 22 C8 11 15 6 24 6 C33 6 40 11 40 22 L43 25 V28 H5 V25 Z") + p("M12 31 H36 C36 39 31 44 24 44 C17 44 12 39 12 31 Z"),
"clock": o(24, 24, 18, 4) + s("M24 13 V24 L32 29", 4),
"troops": c(24, 12, 7) + p("M12 42 V30 C12 23 17 21 24 21 C31 21 36 23 36 30 V42 Z") + c(8, 17, 4.6) + c(40, 17, 4.6) + p("M1 40 V29 C1 25 4 23.5 9 23.5 C9 26 9 38 9 40 Z M47 40 V29 C47 25 44 23.5 39 23.5 C39 26 39 38 39 40 Z"),
"defense": p("M24 4 L42 10 V23 C42 34 34 41 24 45 C14 41 6 34 6 23 V10 Z"),
"tech": g("rotate(45 24 24)", p("M20 20 H28 V44 C28 47 20 47 20 44 Z M14 4 V13 L19 18 H29 L34 13 V4 L29 8 V12 H19 V8 Z")),
"rifles": g("translate(0 -8)", RIFLE) + g("translate(0 12)", RIFLE),
"vests": p("M12 6 H18 C19 12 29 12 30 6 H36 L38 18 L42 22 V43 H6 V22 L10 18 Z") + '<path d="M24 18 V43 M12 28 H19 M29 28 H36" stroke="#000" stroke-width="2.6" fill="none"/>',
"trucks": p("M2 12 H28 V33 H2 Z M30 18 H39 L46 26 V33 H30 Z") + '<circle cx="11" cy="36" r="6.5" fill="#fff" stroke="#000" stroke-width="2.4"/><circle cx="37" cy="36" r="6.5" fill="#fff" stroke="#000" stroke-width="2.4"/>',
"fortify": "".join(r(x, y, 13, 9, 4) for x, y in [(2, 33), (17, 33), (32, 33), (9.5, 22.5), (24.5, 22.5), (17, 12)]),
"drill": s("M6 40 L24 26 L42 40", 6) + s("M6 27 L24 13 L42 27", 6),
"optics": p("M9 14 H19 L22 38 C22 44 4 44 4 38 Z M39 14 H29 L26 38 C26 44 44 44 44 38 Z") + r(20, 18, 8, 8) + r(10, 7, 8, 6) + r(30, 7, 8, 6),
"adrenaline": p("M28 2 L10 27 H21 L17 46 L38 19 H26 Z"),
"bipod": s("M4 14 H44", 5) + s("M26 16 L12 42 M26 16 L40 42", 4.4) + s("M8 42 H16 M36 42 H44", 4),
"suppress": "".join(p("M%d %d h13 c4 0 7 3 8 4 c-1 1 -4 4 -8 4 h-13 z" % (x, y)) for x, y in [(4, 8), (20, 20), (4, 32)]) + s("M30 12 H42 M4 24 H14 M30 36 H42", 3),
"rifle_grenade": g("rotate(-45 24 24)", p("M26 15 H36 C42 15 47 21 47 24 C47 27 42 33 36 33 H26 Z") + r(4, 21.5, 24, 5) + p("M2 14 H9 L15 21 V27 L9 34 H2 Z")),
"barrage": p("M14 3 h6 v10 l-3 6 l-3 -6 z M28 3 h6 v10 l-3 6 l-3 -6 z") + p("M24 20 L27 30 L37 24 L33 33 L46 36 L36 40 L42 46 H6 L12 40 L2 36 L15 33 L11 24 L21 30 Z"),
"bandage": g("rotate(-45 24 24)", p("M10 15 H38 C50 15 50 33 38 33 H10 C-2 33 -2 15 10 15 Z") + '<rect x="17" y="17" width="14" height="14" fill="#000" fill-opacity=".55"/>'),
"rally": p("M8 4 H13 V45 H8 Z") + p("M15 6 C24 2 32 12 43 7 V28 C32 33 24 23 15 27 Z"),
"smoke": c(16, 30, 11) + c(30, 32, 12) + c(26, 18, 11) + c(38, 24, 7) + c(10, 20, 6),
"eagle_eye": '<path d="M2 24 C10 11 38 11 46 24 C38 37 10 37 2 24 Z" %s/>' % (S % 4) + c(24, 24, 7),
"move": p("M24 3 L33 14 H27.5 V20.5 H34 V15 L45 24 L34 33 V27.5 H27.5 V34 H33 L24 45 L15 34 H20.5 V27.5 H14 V33 L3 24 L14 15 V20.5 H20.5 V14 H15 Z"),
"attack": s("M4 44 L22 26 M12 24 H24 V36", 5.4) + p("M33 3 L35.5 10 L43 6 L40 13.5 L47 17 L39.5 19 L42 27 L34.5 22.5 L30 28 L29 20 L21 19 L27.5 14 L24 7 L31 10 Z"),
"hold": p("M15 3 H33 L45 15 V33 L33 45 H15 L3 33 V15 Z") + '<path d="M13 21 H35 V27 H13 Z" fill="#000"/>',
"auto": s("M39 17 A17 17 0 1 0 41 27", 5) + p("M44 6 V21 H29 Z"),
"control": p("M10 26 C10 14 38 14 38 26 L40 30 H8 Z") + p("M14 33 H34 C34 40 30 44 24 44 C18 44 14 40 14 33 Z") + p("M20 2 H28 V7 H33 L24 14 L15 7 H20 Z"),
"flag": p("M9 4 H14 V45 H9 Z M16 6 H43 L35 15 L43 24 H16 Z"),
"radio": r(8, 18, 26, 27, 3) + s("M29 18 V3", 4) + '<circle cx="21" cy="28" r="6" fill="#000"/><path d="M14 39 H28" stroke="#000" stroke-width="3"/>' + s("M36 6 C40 9 40 14 36 17 M41 2 C48 8 48 15 41 21", 3),
"skull": p("M24 4 C12 4 6 12 6 21 C6 28 10 31 13 33 V40 H35 V33 C38 31 42 28 42 21 C42 12 36 4 24 4 Z") + '<circle cx="16.5" cy="22" r="5" fill="#000"/><circle cx="31.5" cy="22" r="5" fill="#000"/><path d="M24 27 L21 33 H27 Z M20 36 V41 M24 36 V41 M28 36 V41" fill="#000" stroke="#000" stroke-width="1.6"/>',
"heart": p("M24 43 C8 31 3 24 3 16 C3 5 18 3 24 13 C30 3 45 5 45 16 C45 24 40 31 24 43 Z"),
"check": s("M8 26 L19 37 L41 12", 7),
"star": p(STAR), "warning": p("M24 4 L46 43 H2 Z") + '<path d="M24 17 V30 M24 36 V36.5" stroke="#000" stroke-width="5" stroke-linecap="round"/>',
"home": p("M24 5 L45 22 L41 26 L24 12 L7 26 L3 22 Z M10 27 L24 16 L38 27 V43 H28 V31 H20 V43 H10 Z"),
}
I["frag"] = I["grenadier"] + '<path d="M14 28 H34 M14 35 H34 M21 18 V43 M27.5 18 V43" stroke="#000" stroke-width="1.8" fill="none"/>'
I["grenadier"] = I["rifle_grenade"]
PARAMS = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=true
process/fix_alpha_border=true
process/premult_alpha=false
detect_3d/compress_to=0
svg/scale=2.0
"""
for k, v in I.items():
	f = os.path.join(OUT, k + ".svg")
	open(f, "w").write('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">%s</svg>\n' % v)
	if not os.path.exists(f + ".import"): open(f + ".import", "w").write(PARAMS)
