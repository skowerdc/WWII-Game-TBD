"""Writes the UI line icons as SVG: 24 grid, one 1.5 stroke, no fills. Tinted in code. Run: python3 make_icons.py"""
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
def c(x, y, r): return "M%g %g a%g %g 0 1 0 %g 0 a%g %g 0 1 0 %g 0" % (x - r, y, r, r, 2 * r, r, r, -2 * r)
DOT = lambda x, y: "M%g %g h0.01" % (x, y)
I = {
# roles
"rifleman": "M3 20 L6.5 16.5 L20.5 2.8 M6.5 16.5 L9.5 19.5 M10.5 12.6 L13 15 M3 20 L5 21.8 L9.5 19.5 L16 11",
"lmg": "M2 11 H16 M16 10 H22 M2 11 V14.5 L5 13.5 H9 M9 13.5 L10 17 H12.5 L13 13.5 M16 11 L14 20 M16 11 L19.5 20",
"grenadier": "M9 9.5 h6 a4 4 0 0 1 1.5 3 v3 a4.5 5 0 0 1 -9 0 v-3 a4 4 0 0 1 1.5 -3 M10 9.5 V6.5 H14 V9.5 M14 7 L18 8.5 V13 M7.6 14 H16.4",
"medic": "M9 3.5 H15 V9 H20.5 V15 H15 V20.5 H9 V15 H3.5 V9 H9 Z",
"sniper": c(12, 12, 7) + " M12 2 V9 M12 15 V22 M2 12 H9 M15 12 H22",
# state
"supply": "M3.5 7.5 L12 3.5 L20.5 7.5 V16.5 L12 20.5 L3.5 16.5 Z M3.5 7.5 L12 11.5 L20.5 7.5 M12 11.5 V20.5",
"men": "M4 13.5 C4 7.5 7.5 5 12 5 C16.5 5 20 7.5 20 13.5 L21.5 15.5 H2.5 Z M7 15.5 C7 19 9 20.5 12 20.5 C15 20.5 17 19 17 15.5",
"clock": c(12, 12, 8.5) + " M12 7 V12 L15.5 14",
"troops": c(12, 7, 3) + " M6 20 V17 C6 13.5 8.5 12.5 12 12.5 C15.5 12.5 18 13.5 18 17 V20 M4.5 6.5 a2.2 2.2 0 1 0 2 3.4 M19.5 6.5 a2.2 2.2 0 1 1 -2 3.4 M2 17 V15 C2 13.5 3 12.8 4.5 12.8 M22 17 V15 C22 13.5 21 12.8 19.5 12.8",
"defense": "M12 3 L19.5 5.8 V11.5 C19.5 16.2 16.2 19.3 12 21 C7.8 19.3 4.5 16.2 4.5 11.5 V5.8 Z",
"tech": "M14.5 6.5 a4.2 4.2 0 0 1 5.2 -2.6 L17 6.6 L17.4 9 L19.8 9.4 L21.5 7.2 a4.2 4.2 0 0 1 -5.6 4.4 L7.2 20.3 a2 2 0 0 1 -3 -3 L12.9 8.6 a4.2 4.2 0 0 1 1.6 -2.1",
"flag": "M6 3 V21.5 M6 4 H18.5 L16 8.2 L18.5 12.5 H6",
"home": "M3.5 11 L12 4 L20.5 11 M6 9 V20 H18 V9 M10 20 V14 H14 V20",
"check": "M5 12.5 L10 17.5 L19.5 7",
"warning": "M12 4 L21.5 20 H2.5 Z M12 10 V14.5 " + DOT(12, 17.2),
"radio": "M5 9 H16 V21 H5 Z M14 9 V2.5 M8 17.5 H13 " + c(10.5, 13, 1.7) + " M18 5 a4 4 0 0 1 0 5 M20.5 3 a7 7 0 0 1 0 9",
"optics": "M4 8.5 H9 L10.5 18.5 a3.7 2.3 0 0 1 -7.8 0 Z M20 8.5 H15 L13.5 18.5 a3.7 2.3 0 0 0 7.8 0 Z M9.7 12.5 H14.3 M5 5.5 H8.4 V8.5 M15.6 8.5 V5.5 H19",
"keys": "M3 6.5 H21 V17.5 H3 Z M7 14.3 H17 " + " ".join(DOT(x, 10) for x in (6.5, 10.2, 13.8, 17.5)),
"sound": "M4 9.5 H7.5 L12 5.5 V18.5 L7.5 14.5 H4 Z M15 9 a4.5 4.5 0 0 1 0 6 M17.8 6.5 a8.5 8.5 0 0 1 0 11",
"quit": "M13 4 H5 V20 H13 M10 12 H21 M17 8 L21 12 L17 16",
"play": "M7 4.5 L19 12 L7 19.5 Z",
# orders
"move": "M12 3 V21 M3 12 H21 M9 6 L12 3 L15 6 M9 18 L12 21 L15 18 M6 9 L3 12 L6 15 M18 9 L21 12 L18 15",
"attack": c(14, 10, 6.5) + " M14 1.5 V6 M22.5 10 H18 M14 18.5 V14 M3 21 L13 11 M3 21 V17 M3 21 H7",
"hold": "M8.5 3.5 H15.5 L20.5 8.5 V15.5 L15.5 20.5 H8.5 L3.5 15.5 V8.5 Z M8 12 H16",
"auto": "M19.5 9 A8 8 0 1 0 20 13.5 M20 3.8 V9 H14.8",
"control": "M5 16.5 C5 11.5 8 9.5 12 9.5 C16 9.5 19 11.5 19 16.5 L20.5 18.5 H3.5 Z M12 2 V6.5 M9.5 4.5 L12 7 L14.5 4.5 M8 18.5 C8 20.5 9.5 21.5 12 21.5 C14.5 21.5 16 20.5 16 18.5",
# skills
"adrenaline": "M13.5 2.5 L5.5 13.5 H11.5 L10.5 21.5 L18.5 10.5 H12.5 Z",
"bipod": "M2.5 7 H21.5 M12 7 L6 20 M12 7 L18 20 M4 20 H8 M16 20 H20",
"suppress": "M12 5 H16 L20.5 7 L16 9 H12 Z M4 7 H9 M7 10.5 H11 L15.5 12.5 L11 14.5 H7 Z M18 12.5 H21 M2.5 12.5 H4.5 M12 16 H16 L20.5 18 L16 20 H12 Z M4 18 H9",
"barrage": "M8 2.5 V8.5 M8 8.5 L6 6.2 M8 8.5 L10 6.2 M16 2.5 V8.5 M16 8.5 L14 6.2 M16 8.5 L18 6.2 M3 20.5 H21 M6 20.5 L5 16.5 L8.5 17.5 L10 13 L12 16 L14 13 L15.5 17.5 L19 16.5 L18 20.5",
"bandage": "M8 5.5 L18.5 16 a3 3 0 0 1 -4.2 4.2 L3.8 9.7 A3 3 0 0 1 8 5.5 M9.2 15.1 L13.4 10.9 " + DOT(11.2, 12.9),
"rally": "M6 3 V21.5 M6 4.5 C10 2.5 13 7 19 4.5 V13 C13 15.5 10 11 6 13",
"smoke": "M7 18.5 a4 4 0 0 1 -.6 -8 a5.5 5.5 0 0 1 10.4 -1.8 a4.9 4.9 0 0 1 .7 9.8 Z M8 21.5 H16",
"eagle_eye": "M2.5 12 C6.5 5.5 17.5 5.5 21.5 12 C17.5 18.5 6.5 18.5 2.5 12 Z " + c(12, 12, 3),
"rifle_grenade": "M13.5 5.5 L18.5 10.5 M13.5 5.5 C15.5 3.5 19 2.8 21 3 C21.2 5 20.5 8.5 18.5 10.5 M13.5 5.5 L12 9.5 L14.5 12 L18.5 10.5 M13.2 10.8 L6 18 M4 14.5 V20 H9.5 M4 20 L8.5 15.5",
}
I["frag"] = I["grenadier"]; I["grenadier"] = I["rifle_grenade"]
PARAMS = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=true
process/fix_alpha_border=true
process/premult_alpha=false
detect_3d/compress_to=0
svg/scale=4.0
"""
for k, d in I.items():
	f = os.path.join(OUT, k + ".svg")
	open(f, "w").write('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#fff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>\n' % d)
	if not os.path.exists(f + ".import"): open(f + ".import", "w").write(PARAMS)
# pictures that are drawn smaller than they are need mipmaps too
A = os.path.dirname(OUT)
for d in ("portraits", "weapons", "buildings", "."):
	for n in sorted(os.listdir(os.path.join(A, d))):
		if n.endswith((".png", ".jpg")):
			f = os.path.join(A, d, n) + ".import"
			t = open(f).read() if os.path.exists(f) else PARAMS.replace("svg/scale=4.0\n", "")
			open(f, "w").write(t.replace("mipmaps/generate=false", "mipmaps/generate=true"))
