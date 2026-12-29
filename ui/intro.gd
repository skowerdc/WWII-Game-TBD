class_name Intro
extends CanvasLayer
## Start of the game: the studio logo, then the poster. Any key or click moves on.
signal done
const LOGO := 2.6
const POSTER := 7.0
var _a := TextureRect.new()
var _b := TextureRect.new()
var _hint: Label
var _t := 0.0
var _poster := false
var _over := false
## A poster.png or poster.jpg next to the game file replaces the built-in one.
static func poster() -> Texture2D:
	for f in ["poster.png", "poster.jpg", "poster.webp"]:
		var p := OS.get_executable_path().get_base_dir().path_join(f)
		if FileAccess.file_exists(p): var i := Image.load_from_file(p); if i and not i.is_empty(): return ImageTexture.create_from_image(i)
	return load("res://ui/art/start/poster.jpg")
static func picture(r: TextureRect, t: Texture2D) -> void:
	r.texture = t; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
func _ready() -> void:
	layer = 90; var back := ColorRect.new(); back.color = Color("0c0c0b"); back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(back)
	picture(_a, load("res://ui/art/start/logo.png")); picture(_b, poster()); _b.modulate.a = 0.0; add_child(_a); add_child(_b)
	_hint = UiKit.label("Press any key", 26, Color("f3e6bf"), 600); _hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); _hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN; _hint.grow_vertical = Control.GROW_DIRECTION_BEGIN; _hint.offset_right = -44; _hint.offset_bottom = -30; _hint.add_theme_constant_override(&"outline_size", 8); _hint.add_theme_color_override(&"font_outline_color", Color("150c0a")); _hint.visible = false; add_child(_hint)
func _process(dt: float) -> void:
	_t += minf(dt, .05)
	if not _poster:
		_a.modulate.a = 1.0 if _t < LOGO else 1.0 - (_t - LOGO) / .5
		if _t > LOGO + .5: _next()
	else:
		_a.modulate.a = 0.0; _b.modulate.a = minf(1.0, _t / .45); _b.pivot_offset = _b.size * .5; _b.scale = Vector2.ONE * (1.0 + .018 * _t / POSTER)
		_hint.visible = _t > 1.0; _hint.modulate.a = .65 + .35 * sin(_t * 4.0)
		if _t > POSTER: _next()
func _next() -> void:
	if not _poster: _poster = true; _t = 0.0; UiKit.sfx(&"capture"); return
	if _over: return
	_over = true; done.emit(); queue_free()
func _input(e: InputEvent) -> void:
	if (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) and e.is_pressed() and not e.is_echo(): _next(); get_viewport().set_input_as_handled()
