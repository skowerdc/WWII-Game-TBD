class_name MainMenu
extends CanvasLayer
## Title screen. Emits start(side, difficulty).
signal start(side: int, difficulty: int)
const LEVELS := ["Easy", "Normal", "Hard", "Brutal"]
const ABOUT := ["Accurate rifles. Eight shots to a clip.", "Heavy fire. The MG 42 covers a whole road."]
const TIPS := ["Fog hides you. It hides them too.", "Shoot the red fuel tanks. The truck does the rest.", "Go forward and the men around you go with you.", "In command view, right click a flag to push it.",
	"A machine gun that has been seen should move.", "Up, run three seconds, down. That is how you live.", "Leave a man in place and he holds it for almost three minutes.", "The Germans hit back fast. Dig in when you take a flag.", "A long firefight makes its own smoke. Use it."]
## A recruiting poster you can pick.
class SideCard extends Button:
	const INKS := [[Color("23405f"), Color("b3261c")], [Color("33383c"), Color("8f1a14")]]
	const HEAD := ["FIGHT FOR THE U.S.", "FIGHT FOR GERMANY"]
	var side := 0
	var _h := 0.0
	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; pivot_offset = custom_minimum_size * .5
		for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: s.connect(set_process.bind(true))
	func _process(dt: float) -> void:
		var t := 1.0 if is_hovered() or has_focus() else 0.0
		_h = move_toward(_h, t, dt / UiKit.FADE); queue_redraw()
		if _h == t: set_process(false)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size); var on := button_pressed; var k := 1.0 if on else .62 + .2 * _h; var w := size.x; var ink := Color("1a1210")
		draw_rect(Rect2(8, 10, size.x, size.y), Color(0, 0, 0, .55)); draw_rect(r, Color("ead9b0") * Color(k, k, k)); var pic := Rect2(14, 14, w - 28, 296); draw_rect(pic, INKS[side][0] * Color(k, k, k)); var c := pic.get_center() + Vector2(0, 40)
		for i in 14: var a0 := TAU * i / 14.0; draw_colored_polygon(PackedVector2Array([c, _edge(c, a0, pic), _edge(c, a0 + TAU / 28.0, pic)]), INKS[side][1] * Color(k, k, k))
		UiKit.picture(self, UiKit.portrait(side, &"rifleman"), Rect2((w - 290) * .5, 20, 290, 290), Color(k, k, k)); draw_rect(pic, ink, false, 4.0)
		UiKit.emblem(self, side, Vector2(52, 52), 34, Color("f6ead0") * Color(k, k, k))
		UiKit.text(self, HEAD[side], w * .5, 342, 40, INKS[side][1] * Color(k, k, k), 1, 500, false, UiKit.comic()); UiKit.text(self, ABOUT[side], w * .5, 376, 16, ink, 1, 500, false, UiKit.typed())
		UiKit.picture_fit(self, UiKit.gun([&"m1_garand", &"g43"][side]), Rect2(24, 390, w - 48, 44), Color(k * .9, k * .9, k * .9))
		if on: draw_rect(r.grow(5), Color("ffd21e"), false, 5.0)
	## Where a ray from the middle leaves the picture.
	func _edge(c: Vector2, a: float, r: Rect2) -> Vector2:
		var d := Vector2.from_angle(a); var tx := ((r.end.x if d.x > 0 else r.position.x) - c.x) / d.x if absf(d.x) > .001 else INF; var ty := ((r.end.y if d.y > 0 else r.position.y) - c.y) / d.y if absf(d.y) > .001 else INF
		return c + d * minf(tx, ty)
## Menu line: comic lettering on a slab of ink that turns red under the cursor.
class Line extends Button:
	var words := ""
	var _h := 0.0
	func _ready() -> void:
		custom_minimum_size = Vector2(420, 76); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: grab_focus()); focus_entered.connect(func() -> void: UiKit.sfx(&"select"); set_process(true)); focus_exited.connect(set_process.bind(true)); pressed.connect(func() -> void: UiKit.sfx(&"click"))
	func _process(dt: float) -> void:
		var t := 1.0 if has_focus() else 0.0; _h = move_toward(_h, t, dt / .10); queue_redraw()
		if _h == t: set_process(false)
	func _draw() -> void:
		var e := 1.0 - pow(1.0 - _h, 3.0); var w := 250.0 + 120.0 * e; var fs := roundi(44 + 10 * e); var x := 26.0 + 14.0 * e
		var slab := func(o: Vector2, g: float) -> PackedVector2Array: return PackedVector2Array([Vector2(-g, 12 - g) + o, Vector2(w + 18 + g, 4 - g) + o, Vector2(w - 10 + g, 64 + g) + o, Vector2(6 - g, 70 + g) + o])
		if _h > 0.0: draw_colored_polygon(slab.call(Vector2(9, 9), 0.0), Color(.05, .02, .03, .8 * e)); draw_colored_polygon(slab.call(Vector2.ZERO, 5.0), Color(.07, .04, .04, e)); draw_colored_polygon(slab.call(Vector2.ZERO, 0.0), Color(.88, .13, .09, e))
		var f := UiKit.comic(); var at := Vector2(x, 38 + fs * .36); draw_string_outline(f, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color("120a0a")); draw_string(f, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f3e6bf").lerp(Color("ffe45a"), e))
var side := Defs.US
var difficulty := 1
var root: Control
var _home: Control
var _play: Control
var _settings: SettingsPanel
var _dim: ColorRect
var _first: Line
var _bg: TextureRect
var _glow: TextureRect
var _tip: Label
var _tip_t := 0.0
var _tip_i := randi() % TIPS.size()
var _t := 0.0
var _flash := 0.0
var _next := 3.0
var _go: UiButton
var _cards: Array[SideCard] = []

func _ready() -> void:
	layer = 6; process_mode = Node.PROCESS_MODE_ALWAYS; UiKit.setup_settings()
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.theme = UiKit.theme(); root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; add_child(root)
	_bg = TextureRect.new(); Intro.picture(_bg, load("res://ui/art/start/menu.jpg")); root.add_child(_bg)
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(.5, .5); g.fill_to = Vector2(.5, 0.0); g.gradient = Gradient.new(); g.gradient.set_color(0, Color(1, .55, .2, 1)); g.gradient.set_color(1, Color(1, .3, .05, 0))
	_glow = TextureRect.new(); _glow.texture = g; _glow.mouse_filter = Control.MOUSE_FILTER_IGNORE; var add := CanvasItemMaterial.new(); add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; _glow.material = add; _glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; root.add_child(_glow)
	_sparks(root)
	_dim = ColorRect.new(); _dim.color = Color(0.05, 0.02, 0.03, 0.72); _dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(_dim)
	UiKit.fit(root); root.resized.connect(UiKit.fit.bind(root))
	_home = _build_home(); _play = _build_play()
	_settings = SettingsPanel.new(); _settings.visible = false; root.add_child(_settings); _settings.closed.connect(_show.bind(&"home"))
	visibility_changed.connect(func() -> void: if visible: _show(&"home"))
	_show(&"home")

func _build_home() -> Control:
	var h := Control.new(); h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(h)
	var logo := TextureRect.new(); logo.texture = load("res://ui/art/start/title.png"); logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; logo.mouse_filter = Control.MOUSE_FILTER_IGNORE; logo.position = Vector2(64, 40); logo.size = Vector2(620, 420); h.add_child(logo)
	var s := UiKit.label("Normandy, 1944. Command the front, or fight on it.", 21, Color("e9d9b4")); s.add_theme_font_override(&"font", UiKit.typed()); s.position = Vector2(98, 470); h.add_child(s)
	var v := VBoxContainer.new(); v.position = Vector2(84, 520); v.add_theme_constant_override(&"separation", 2); h.add_child(v)
	_first = _line(v, "PLAY", func() -> void: _show(&"play")); _line(v, "SETTINGS", func() -> void: _show(&"settings")); _line(v, "QUIT", func() -> void: get_tree().quit())
	# a strip of typed paper with field advice
	var strip := Control.new(); strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); strip.position = Vector2(-20, -74); strip.offset_left = -20; strip.offset_top = -74; strip.offset_right = 640; strip.offset_bottom = -26; strip.rotation = -.012; strip.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(strip)
	strip.draw.connect(func() -> void:
		var z := strip.size; var p := PackedVector2Array([Vector2(0, 0), Vector2(z.x, 0)]); for i in 7: p.append(Vector2(z.x + (9 if i % 2 == 0 else -5), z.y * (i + .5) / 7.0))
		p.append_array([Vector2(z.x, z.y), Vector2(0, z.y)]); var q := p.duplicate(); for i in q.size(): q[i] += Vector2(6, 7)
		strip.draw_colored_polygon(q, Color(0, 0, 0, .5)); strip.draw_colored_polygon(p, Color("e6d6ac")); strip.draw_rect(Rect2(0, 0, 112, z.y), Color("b3261c")); UiKit.text(strip, "ADVICE", 68, z.y * .5, 26, Color("fff3d2"), 1, 500, false, UiKit.comic()))
	_tip = UiKit.label("", 20, Color("241a14")); _tip.add_theme_font_override(&"font", UiKit.typed()); _tip.position = Vector2(128, 12); strip.add_child(_tip); _new_tip()
	var ver := UiKit.label("v" + String(ProjectSettings.get_setting("application/config/version")), 16, Color(.95, .88, .7, .55)); ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); ver.offset_left = -84; ver.offset_top = -40; h.add_child(ver)
	return h
func _new_tip() -> void: _tip_i = (_tip_i + 1) % TIPS.size(); _tip.text = TIPS[_tip_i]; _tip.visible_characters = 0; _tip_t = 0.0
func _line(p: Control, s: String, cb: Callable) -> Line:
	var b := Line.new(); b.words = s; b.pressed.connect(cb); p.add_child(b)
	return b
## Embers blowing over from the fires on the right.
func _sparks(p: Control) -> void:
	for k in 2:
		var c := CPUParticles2D.new(); c.amount = [46, 16][k]; c.lifetime = 7.0; c.preprocess = 7.0; c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE; c.emission_rect_extents = Vector2(700, 60); c.position = Vector2(1150, 940); c.direction = Vector2(-.35, -1); c.spread = 22.0; c.gravity = Vector2(-14, -12); c.initial_velocity_min = 50.0; c.initial_velocity_max = 150.0; c.scale_amount_min = [1.5, 4.0][k]; c.scale_amount_max = [3.5, 7.0][k]
		var dot := GradientTexture2D.new(); dot.width = 8; dot.height = 8; dot.fill = GradientTexture2D.FILL_RADIAL; dot.fill_from = Vector2(.5, .5); dot.fill_to = Vector2(.5, 0); dot.gradient = Gradient.new(); dot.gradient.set_color(0, Color.WHITE); dot.gradient.set_color(1, Color(1, 1, 1, 0)); c.texture = dot; c.scale_amount_min *= .3; c.scale_amount_max *= .35
		var g := Gradient.new(); g.set_color(0, Color(1, .85, .4, 0)); g.set_color(1, Color(.6, .05, .02, 0)); g.add_point(.12, Color(1, .8, .35, 1)); g.add_point(.7, Color(1, .3, .08, .8)); c.color_ramp = g; p.add_child(c)
## The picture breathes: a slow push in, a lean with the mouse, and shell flashes behind the houses.
func _process(dt: float) -> void:
	if not visible or _bg == null: return
	_t += dt; var z := root.size; var m := (root.get_local_mouse_position() / z - Vector2(.5, .5)).clamp(Vector2(-.5, -.5), Vector2(.5, .5)); var k := 1.045 + .02 * sin(_t * .10)
	_bg.pivot_offset = z * Vector2(.6, .55); _bg.scale = Vector2(k, k); _bg.position = _bg.position.lerp(-m * Vector2(26, 14), 1.0 - exp(-3.0 * dt))
	_next -= dt; if _next <= 0.0: _next = randf_range(2.5, 8.0); _flash = randf_range(.45, 1.0)
	_flash *= exp(-dt * 3.2); _glow.size = Vector2(1100, 800) * z.y / 900.0; _glow.position = z * Vector2(.50, .42) - _glow.size * .5; _glow.modulate = Color(1, 1, 1, .10 + .035 * sin(_t * 9.0) * sin(_t * 5.3) + .38 * _flash)
	_tip_t += dt; _tip.visible_characters = int(_tip_t * 34.0); if _tip_t > 9.0: _new_tip()

func _build_play() -> Control:
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(c)
	var m := GlassPanel.make(&"deep", 40, 32); c.add_child(m); var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 16); m.add_child(v)
	v.add_child(_big("PICK YOUR SIDE", 52))
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 24); v.add_child(h); var g := ButtonGroup.new()
	for i in 2:
		var p := SideCard.new(); p.side = i; p.toggle_mode = true; p.button_group = g; p.custom_minimum_size = Vector2(432, 440); p.button_pressed = i == 0
		p.pressed.connect(func() -> void: side = i; UiKit.sfx(&"click"); _cards[0].queue_redraw(); _cards[1].queue_redraw()); h.add_child(p); _cards.append(p)
	v.add_child(SectionHead.make("Enemy skill", 24))
	var d := HBoxContainer.new(); v.add_child(d); var dg := ButtonGroup.new()
	for i in 4:
		var b := UiButton.make(LEVELS[i], func() -> void: difficulty = i); b.toggle_mode = true; b.button_group = dg; b.button_pressed = i == 1; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; d.add_child(b)
	var f := HBoxContainer.new(); f.add_theme_constant_override(&"separation", 16); v.add_child(f)
	var back := UiButton.make("Back", _show.bind(&"home")); back.custom_minimum_size = Vector2(160, 56); f.add_child(back)
	_go = UiButton.make("Start the battle", func() -> void: start.emit(side, difficulty)); _go.custom_minimum_size.y = 56; _go.kind = &"war"; _go.fs = 34; _go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; f.add_child(_go)
	return c

static func _big(t: String, fs: int) -> Label:
	var l := UiKit.label(t, fs, Color("ffd21e")); l.add_theme_font_override(&"font", UiKit.comic()); l.add_theme_constant_override(&"outline_size", 14); l.add_theme_color_override(&"font_outline_color", Color("120a0a")); return l
func _show(what: StringName) -> void:
	_home.visible = what == &"home"; _play.visible = what == &"play"; _settings.visible = what == &"settings"; _dim.visible = what != &"home"
	if what == &"home": _first.grab_focus(); UiKit.fade_in(_home)
	elif what == &"play": _go.grab_focus(); UiKit.fade_in(_play)
func _unhandled_input(e: InputEvent) -> void:
	if visible and _play.visible and e.is_action_pressed(&"ui_cancel"): _show(&"home"); get_viewport().set_input_as_handled()
