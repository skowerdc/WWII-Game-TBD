class_name UiKit
## Shared look of the UI: colours, fonts, metal textures, icons, theme and small builders.
const AMBER := Color("ffb347")
const CREAM := Color("ece4c8")
const DIM := Color("b3b094")
const GOOD := Color("8fce5a")
const BAD := Color("e8452c")
const INK := Color("2b2618")
const TEX := "res://ui/art/tex/%s.png"
const ICON := "res://ui/art/icons/%s.svg"
const MAP_HALF := Defs.MAP_SIZE * 0.5
const SOUND := {&"click": &"ui_click", &"select": &"ui_tab", &"order": &"ui_click", &"radio_yes": &"ui_click", &"radio_no": &"ui_click", &"headshot": &"head"}
static var _cache := {}
static var _theme: Theme

static func tex(id: String) -> Texture2D:
	if not _cache.has(id): _cache[id] = load(TEX % id)
	return _cache[id]

static func icon(id: StringName) -> Texture2D:
	var k := "i_" + id
	if not _cache.has(k):
		var p := ICON % id
		_cache[k] = load(p) if ResourceLoader.exists(p) else load(ICON % "star")
	return _cache[k]

static func font(bold := false) -> Font:
	return _load_font("saira_condensed_700" if bold else "saira_condensed_500")

static func title_font() -> Font: return _load_font("black_ops_one")

static func _load_font(id: String) -> Font:
	var k := "f_" + id
	if not _cache.has(k): _cache[k] = load("res://ui/art/fonts/%s.woff2" % id)
	return _cache[k]

static func box(id: String, margin: float, pad_x := -1.0, pad_y := -1.0, tile := false) -> StyleBoxTexture:
	var k := "b_%s_%s_%s_%s" % [id, margin, pad_x, pad_y]
	if _cache.has(k): return _cache[k]
	var b := StyleBoxTexture.new()
	b.texture = tex(id)
	b.set_texture_margin_all(margin)
	b.content_margin_left = pad_x if pad_x >= 0 else margin
	b.content_margin_right = b.content_margin_left
	b.content_margin_top = pad_y if pad_y >= 0 else margin
	b.content_margin_bottom = b.content_margin_top
	if tile:
		b.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		b.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	_cache[k] = b
	return b

static func focus_box() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.draw_center = false; f.border_color = AMBER; f.set_border_width_all(3); f.set_corner_radius_all(7)
	f.set_expand_margin_all(2)
	return f

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font(); t.default_font_size = 20
	t.set_color(&"font_color", &"Label", CREAM)
	t.set_constant(&"outline_size", &"Label", 0)
	for s in [["normal", "btn"], ["hover", "btn_hover"], ["pressed", "btn_down"], ["hover_pressed", "btn_down"], ["disabled", "btn_off"]]:
		t.set_stylebox(s[0], &"Button", box(s[1], 14, 18, 8))
	t.set_stylebox(&"focus", &"Button", focus_box())
	t.set_font(&"font", &"Button", font(true)); t.set_font_size(&"font_size", &"Button", 22)
	for s in ["font_color", "font_focus_color"]: t.set_color(s, &"Button", CREAM)
	t.set_color(&"font_hover_color", &"Button", Color.WHITE)
	t.set_color(&"font_pressed_color", &"Button", AMBER); t.set_color(&"font_hover_pressed_color", &"Button", AMBER)
	t.set_color(&"font_disabled_color", &"Button", Color(DIM, 0.5))
	t.set_color(&"icon_normal_color", &"Button", CREAM); t.set_color(&"icon_pressed_color", &"Button", AMBER)
	t.set_color(&"icon_focus_color", &"Button", CREAM); t.set_color(&"icon_hover_pressed_color", &"Button", AMBER)
	t.set_color(&"icon_disabled_color", &"Button", Color(DIM, 0.4))
	t.set_constant(&"icon_max_width", &"Button", 30); t.set_constant(&"h_separation", &"Button", 10)
	t.set_constant(&"outline_size", &"Button", 0)
	for c in [&"VBoxContainer", &"HBoxContainer"]: t.set_constant(&"separation", c, 6)
	_theme = t
	return t

static func label(text: String, size := 20, color := CREAM, bold := false) -> Label:
	var l := Label.new()
	l.text = text; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	if bold: l.add_theme_font_override(&"font", font(true))
	return l

static func button(text: String, id: StringName, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	if id != &"": b.icon = icon(id)
	b.pressed.connect(func() -> void: sfx(&"click"))
	b.pressed.connect(cb)
	return b

## Tiled painted steel, with or without the steel edge and rivets.
static func metal(ci: CanvasItem, r: Rect2, dark := false, frame := true, rivets := true) -> void:
	var rid := r.grow(-3) if frame else r
	ci.draw_texture_rect(tex("steel_dark" if dark else "steel_olive"), rid, true)
	if not frame: return
	ci.draw_style_box(box("frame", 28), r)
	if rivets:
		for p in [r.position + Vector2(25, 25), Vector2(r.end.x - 25, r.position.y + 25), Vector2(r.position.x + 25, r.end.y - 25), r.end - Vector2(25, 25)]: rivet(ci, p)

static func rivet(ci: CanvasItem, p: Vector2, s := 13.0) -> void:
	ci.draw_texture_rect(tex("rivet"), Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false)

static func lamp(ci: CanvasItem, p: Vector2, id: String, s := 18.0) -> void:
	if id != "off":
		var c: Color = {"amber": AMBER, "green": GOOD, "red": BAD}[id]
		ci.draw_texture_rect(tex("glow"), Rect2(p - Vector2(s, s) * 1.2, Vector2(s, s) * 2.4), false, Color(c, 0.4))
	ci.draw_texture_rect(tex("lamp_" + id), Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false)

static func inset(ci: CanvasItem, r: Rect2) -> void: ci.draw_style_box(box("inset", 16), r)

static func draw_icon(ci: CanvasItem, id: StringName, center: Vector2, size: float, c := CREAM) -> void:
	ci.draw_texture_rect(icon(id), Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)), false, c)

## Text with its middle at y. align: 0 left, 1 centre, 2 right of x.
static func text(ci: CanvasItem, s: String, x: float, y: float, size: int, c := CREAM, align := 0, bold := false, shadow := false) -> float:
	var f := font(bold)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(x - w * 0.5 * align, y + (f.get_ascent(size) - f.get_descent(size)) * 0.5)
	if shadow: ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.55 * c.a))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	return w

static func emblem(ci: CanvasItem, side: int, center: Vector2, s: float) -> void:
	if side == Defs.US:
		draw_icon(ci, &"star", center, s, Color("f2ecd8"))
		return
	for k in [[0.5, 0.36, Color("f2ecd8")], [0.5, 0.2, Color("15140f")]]:
		var a: float = k[0] * s; var b: float = k[1] * s * 0.5
		ci.draw_rect(Rect2(center - Vector2(a, b), Vector2(a, b) * 2.0), k[2])
		ci.draw_rect(Rect2(center - Vector2(b, a), Vector2(b, a) * 2.0), k[2])

static func side_color(side: int) -> Color: return Defs.SIDE_COLOR[side] if side == 0 or side == 1 else Color("d8d2b4")

static func clock(t: float) -> String:
	var s := maxi(0, ceili(t))
	return "%d:%02d" % [s / 60, s % 60]

static func node(path: String) -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null(path) if t else null

static func sfx(id: StringName) -> void:
	var s := node("Sfx")
	if s and s.has_method(&"ui"): s.call(&"ui", SOUND.get(id, id))

static func state() -> Match.SideState:
	return Match.sides[Match.player_side] if Match.sides.size() == 2 else null

## Settings the UI adds on its own. Kept in the same file as all others.
static func setup_settings() -> void:
	if Settings.v.has(&"ads_dot"): return
	var c := ConfigFile.new(); c.load(Settings.PATH)
	Settings.v[&"ads_dot"] = c.get_value("settings", &"ads_dot", false)
