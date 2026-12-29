class_name UiKit
## Shared look of the UI. Dark olive glass, hairlines, cream text, one brass accent. Everything sits on an 8 px grid.
const GLASS := Color(0.042, 0.050, 0.036, 0.82)
const DEEP := Color(0.030, 0.036, 0.026, 0.94)
const CREAM := Color("d9d3bf")
const DIM := Color("a09c86")
const BRASS := Color("c2a366")
const LINE := Color(0.85, 0.82, 0.72, 0.16)
const LINE_HI := Color(0.85, 0.82, 0.72, 0.45)
const GOOD := Color("9db07a")
const BAD := Color("cf5a45")
const INK := Color("342e24")
const TEAM := [Color("7ea6c6"), Color("d0734a")]
const INK_TEAM := [Color("2d5475"), Color("a3401f")]
const FADE := 0.12
const SOUND := {&"click": &"ui_click", &"select": &"ui_tab", &"order": &"ui_click", &"radio_yes": &"ui_click", &"radio_no": &"ui_click", &"headshot": &"head"}
static var _cache := {}
static var _theme: Theme
static var hair := 1.0          ## width of one screen pixel in UI units, set by Hud and MainMenu

static func fit(c: Control) -> void:
	hair = maxf(1.0, roundf(c.get_viewport().get_final_transform().get_scale().x)) / maxf(0.1, c.get_viewport().get_final_transform().get_scale().x)

static func _load(path: String) -> Resource:
	if not _cache.has(path): _cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
static func tex(id: String) -> Texture2D: return _load("res://ui/art/tex/%s.png" % id)
static func icon(id: StringName) -> Texture2D: return _load("res://ui/art/icons/%s.svg" % id)
static func portrait(side: int, role: StringName) -> Texture2D: return _load("res://ui/art/portraits/%s_%s.png" % [["us", "de"][side], role])
static func gun(id: StringName) -> Texture2D: return _load("res://ui/art/weapons/%s.png" % id)
static func building(side: int, id: StringName) -> Texture2D: return _load("res://ui/art/buildings/%s_%s.png" % [["us", "de"][side], id])

static func font(weight := 500) -> Font: return _load("res://ui/art/fonts/saira_condensed_%d.woff2" % weight)
static func serif() -> Font: return _load("res://ui/art/fonts/eb_garamond_500.woff2")
static func comic() -> Font: return _load("res://ui/art/fonts/bangers.ttf")
static func typed() -> Font: return _load("res://ui/art/fonts/special_elite.ttf")
## Small caps: capitals, spaced a little.
static func caps_font() -> Font:
	if not _cache.has("caps"):
		var f := FontVariation.new(); f.base_font = font(600); f.spacing_glyph = 1; _cache["caps"] = f
	return _cache["caps"]

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font(); t.default_font_size = 18
	t.set_color(&"font_color", &"Label", CREAM)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]: t.set_stylebox(s, &"Button", StyleBoxEmpty.new())
	for c in [&"VBoxContainer", &"HBoxContainer"]: t.set_constant(&"separation", c, 8)
	_theme = t
	return t

static func label(s: String, size := 18, color := CREAM, weight := 500) -> Label:
	var l := Label.new()
	l.text = s; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size); l.add_theme_color_override(&"font_color", color)
	if weight != 500: l.add_theme_font_override(&"font", font(weight))
	return l
static func caps_label(s: String, color := DIM, size := 16) -> Label:
	var l := label(s.to_upper(), size, color); l.add_theme_font_override(&"font", caps_font())
	return l
static func title(s: String, size := 40) -> Label:
	var l := label(s, size); l.add_theme_font_override(&"font", serif())
	return l

# ---- drawing
static func hline(ci: CanvasItem, x: float, y: float, w: float, c := LINE) -> void: ci.draw_rect(Rect2(x, y, w, hair), c)
static func vline(ci: CanvasItem, x: float, y: float, h: float, c := LINE) -> void: ci.draw_rect(Rect2(x, y, hair, h), c)
static func frame(ci: CanvasItem, r: Rect2, c := LINE) -> void:
	hline(ci, r.position.x, r.position.y, r.size.x, c); hline(ci, r.position.x, r.end.y - hair, r.size.x, c)
	vline(ci, r.position.x, r.position.y + hair, r.size.y - hair * 2, c); vline(ci, r.end.x - hair, r.position.y + hair, r.size.y - hair * 2, c)
## Short bright strokes at the four corners.
static func ticks(ci: CanvasItem, r: Rect2, c := LINE_HI, n := 7.0) -> void:
	for x: float in [r.position.x, r.end.x - n]:
		hline(ci, x, r.position.y, n, c); hline(ci, x, r.end.y - hair, n, c)
	for x: float in [r.position.x, r.end.x - hair]:
		vline(ci, x, r.position.y, n, c); vline(ci, x, r.end.y - n, n, c)
static func panel(ci: CanvasItem, r: Rect2, fill := GLASS, marks := true) -> void:
	ci.draw_rect(r, fill); ci.draw_texture_rect(tex("grain"), r, true, Color(1, 1, 1, 0.35)); frame(ci, r)
	if marks: ticks(ci, r)
static func shade(ci: CanvasItem, r: Rect2, a := 0.5) -> void: ci.draw_texture_rect(tex("shade"), r, false, Color(1, 1, 1, a))

## Dark at one edge, clear at the other. side: SIDE_TOP, SIDE_LEFT or SIDE_BOTTOM is the dark edge.
static func gradient(ci: CanvasItem, r: Rect2, a: float, side := SIDE_TOP) -> void:
	var d := Color(0.02, 0.025, 0.015, a); var n := Color(0.02, 0.025, 0.015, 0); var steps := 6
	for i in steps:                                   # eased, so no hard edge shows
		var t0 := i / float(steps); var t1 := (i + 1) / float(steps); var c0 := d.lerp(n, smoothstep(0, 1, t0)); var c1 := d.lerp(n, smoothstep(0, 1, t1)); var q: PackedVector2Array
		if side == SIDE_LEFT: q = [r.position + Vector2(r.size.x * t0, 0), r.position + Vector2(r.size.x * t1, 0), r.position + Vector2(r.size.x * t1, r.size.y), r.position + Vector2(r.size.x * t0, r.size.y)]
		else:
			var y0 := r.position.y + r.size.y * (t0 if side == SIDE_TOP else 1.0 - t0); var y1 := r.position.y + r.size.y * (t1 if side == SIDE_TOP else 1.0 - t1)
			q = [Vector2(r.position.x, y0), Vector2(r.position.x, y1), Vector2(r.end.x, y1), Vector2(r.end.x, y0)]
		ci.draw_polygon(q, PackedColorArray([c0, c1, c1, c0]))

static func draw_icon(ci: CanvasItem, id: StringName, center: Vector2, size := 24.0, c := CREAM) -> void:
	var t := icon(id)
	if t: ci.draw_texture_rect(t, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)), false, c)
static func picture(ci: CanvasItem, t: Texture2D, r: Rect2, c := Color.WHITE) -> void:
	if t: ci.draw_texture_rect(t, r, false, c)
## Draws a picture inside a box without stretching it. align: 0 left, 1 centre, 2 right
static func picture_fit(ci: CanvasItem, t: Texture2D, r: Rect2, c := Color.WHITE, align := 1) -> void:
	if t == null: return
	var s := t.get_size(); var k := minf(r.size.x / s.x, r.size.y / s.y); var z := s * k
	ci.draw_texture_rect(t, Rect2(r.position + Vector2((r.size.x - z.x) * 0.5 * align, (r.size.y - z.y) * 0.5), z), false, c)

## Text with its middle at y. align: 0 left, 1 centre, 2 right of x. Returns the width.
static func text(ci: CanvasItem, s: String, x: float, y: float, size: int, c := CREAM, align := 0, weight := 500, shadow := false, f: Font = null) -> float:
	if f == null: f = font(weight)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(x - w * 0.5 * align, y + (f.get_ascent(size) - f.get_descent(size)) * 0.5)
	if shadow: ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.6 * c.a))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	return w
static func caps(ci: CanvasItem, s: String, x: float, y: float, c := DIM, align := 0, size := 16, shadow := false) -> float:
	return text(ci, s.to_upper(), x, y, size, c, align, 600, shadow, caps_font())
## Numbers keep their columns: every digit gets the same width.
static func number(ci: CanvasItem, s: String, x: float, y: float, size: int, c := CREAM, align := 0, weight := 500, shadow := false) -> float:
	var f := font(weight); var d := 0.0
	for i in 10: d = maxf(d, f.get_string_size(str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var w := 0.0
	for ch in s: w += d if ch.is_valid_int() else f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := x - w * 0.5 * align
	for ch in s:
		var cw := d if ch.is_valid_int() else f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		text(ci, ch, at + cw * 0.5, y, size, c, 1, weight, shadow); at += cw
	return w

static func emblem(ci: CanvasItem, side: int, center: Vector2, s: float, c := CREAM) -> void:
	if side == Defs.US:
		var p := PackedVector2Array()
		for i in 10: p.append(center + Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * s * (0.5 if i % 2 == 0 else 0.191))
		ci.draw_colored_polygon(p, c)
		return
	# Balkenkreuz: black bars with a light edge along their sides, open at the ends
	var a := 0.5 * s; var b := 0.21 * s; var i := 0.115 * s
	for w: Array in [[b, c], [i, Color("15150f")]]:
		ci.draw_rect(Rect2(center - Vector2(a, w[0]), Vector2(a, w[0]) * 2), w[1]); ci.draw_rect(Rect2(center - Vector2(w[0], a), Vector2(w[0], a) * 2), w[1])

static func side_color(side: int) -> Color: return TEAM[side] if side == 0 or side == 1 else Color("c9c3ae")
static func health_color(f: float) -> Color: return GOOD if f > 0.6 else (BRASS if f > 0.3 else BAD)

static func clock(t: float) -> String:
	var s := maxi(0, ceili(t))
	return "%d:%02d" % [s / 60, s % 60]

static func fade_in(c: CanvasItem) -> void:
	c.modulate.a = 0.0
	if c.is_inside_tree(): c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(c, ^"modulate:a", 1.0, FADE)

static func node(path: String) -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null(path) if t else null
static func sfx(id: StringName) -> void:
	var s := node("Sfx")
	if s and s.has_method(&"ui"): s.call(&"ui", SOUND.get(id, id))
static func state() -> Match.SideState: return Match.sides[Match.player_side] if Match.sides.size() == 2 else null

## Key name for an action, or a fallback while the action does not exist yet.
static func key(action: StringName, normal := "") -> String:
	if not Settings.binds.has(action): return normal
	return {"Left mouse": "LMB", "Right mouse": "RMB", "Middle mouse": "MMB", "Escape": "Esc"}.get(Settings.bind_text(action), Settings.bind_text(action))

## Settings the UI needs even if core does not list them yet. Kept in the same file as all others.
static func setup_settings() -> void:
	var c: ConfigFile = null
	for k: StringName in [&"ads_reticle", &"reticle_scale"]:
		if Settings.v.has(k): continue
		if c == null: c = ConfigFile.new(); c.load(Settings.PATH)
		Settings.v[k] = c.get_value("settings", k, true if k == &"ads_reticle" else 1.0)
