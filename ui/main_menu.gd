class_name MainMenu
extends CanvasLayer
## Title screen. Emits start(side, difficulty).
signal start(side: int, difficulty: int)
const LEVELS := ["Easy", "Normal", "Hard"]
const ABOUT := ["Steady, accurate rifles. Eight shots before a reload.", "Heavy fire. The MG 42 covers a whole road."]
class SideCard extends Button:
	var side := 0
	var _h := 0.0
	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: s.connect(set_process.bind(true))
	func _process(dt: float) -> void:
		var t := 1.0 if is_hovered() or has_focus() else 0.0
		_h = move_toward(_h, t, dt / UiKit.FADE); queue_redraw()
		if _h == t: set_process(false)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size); var on := button_pressed; var a := 1.0 if on else 0.5 + 0.25 * _h
		draw_rect(r, Color(UiKit.CREAM, 0.05 if on else 0.02)); UiKit.shade(self, Rect2(40, 0, size.x - 80, 330), 0.5)
		UiKit.picture(self, UiKit.portrait(side, &"rifleman"), Rect2((size.x - 256) * 0.5, 16, 256, 256), Color(a, a, a))
		UiKit.hline(self, 0, 272, size.x)
		draw_rect(Rect2(24, 295, 26, 26), Color(UiKit.INK_TEAM[side], a)); UiKit.emblem(self, side, Vector2(37, 308), 19, Color(UiKit.CREAM, a)); UiKit.text(self, Defs.SIDE_NAME[side], 60, 308, 28, Color(UiKit.CREAM, a), 0, 500, false, UiKit.serif())
		UiKit.text(self, ABOUT[side], 24, 344, 17, Color(UiKit.DIM, maxf(a, 0.7)))
		UiKit.picture_fit(self, UiKit.gun([&"m1_garand", &"g43"][side]), Rect2(24, 362, size.x - 48, 60), Color(a, a, a))
		UiKit.frame(self, r, UiKit.BRASS if on or has_focus() else UiKit.LINE.lerp(UiKit.LINE_HI, _h))
		if on: UiKit.ticks(self, r.grow(4), UiKit.BRASS, 8)
var side := Defs.US
var difficulty := 1
var root: Control
var _home: Control
var _play: Control
var _settings: SettingsPanel
var _dim: ColorRect
var _first: UiButton
var _go: UiButton
var _cards: Array[SideCard] = []

func _ready() -> void:
	layer = 6; process_mode = Node.PROCESS_MODE_ALWAYS; UiKit.setup_settings()
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.theme = UiKit.theme(); root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; add_child(root)
	var bg := TextureRect.new(); bg.texture = load("res://ui/art/menu_bg.jpg"); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; root.add_child(bg)
	var left := Control.new(); left.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); left.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(left)
	left.draw.connect(func() -> void: UiKit.gradient(left, Rect2(0, 0, left.size.x * 0.72, left.size.y), 0.92, SIDE_LEFT); UiKit.gradient(left, Rect2(0, left.size.y * 0.6, left.size.x, left.size.y * 0.4), 0.45, SIDE_BOTTOM))
	_dim = ColorRect.new(); _dim.color = Color(0.02, 0.025, 0.015, 0.6); _dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(_dim)
	UiKit.fit(root); root.resized.connect(UiKit.fit.bind(root))
	_home = _build_home(); _play = _build_play()
	_settings = SettingsPanel.new(); _settings.visible = false; root.add_child(_settings); _settings.closed.connect(_show.bind(&"home"))
	visibility_changed.connect(func() -> void: if visible: _show(&"home"))
	_show(&"home")

func _build_home() -> Control:
	var row := MarginContainer.new(); row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); row.add_theme_constant_override(&"margin_left", 120); root.add_child(row)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.size_flags_vertical = Control.SIZE_SHRINK_CENTER; v.add_theme_constant_override(&"separation", 0); row.add_child(v)
	v.add_child(UiKit.title("Boots and Brass", 84))
	var s := UiKit.label("Normandy, 1944. Command the front, or fight on it.", 20, UiKit.DIM); v.add_child(s)
	v.add_child(SectionHead.make("", 56))
	_first = _line(v, "Play", func() -> void: _show(&"play")); _line(v, "Settings", func() -> void: _show(&"settings")); _line(v, "Quit", func() -> void: get_tree().quit())
	return row
func _line(p: Control, s: String, cb: Callable) -> UiButton:
	var b := UiButton.make(s, cb, &"menu"); b.custom_minimum_size.x = 320; p.add_child(b)
	return b

func _build_play() -> Control:
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(c)
	var m := GlassPanel.make(&"deep", 40, 32); c.add_child(m); var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 16); m.add_child(v)
	v.add_child(UiKit.title("Choose your side", 40))
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 24); v.add_child(h); var g := ButtonGroup.new()
	for i in 2:
		var p := SideCard.new(); p.side = i; p.toggle_mode = true; p.button_group = g; p.custom_minimum_size = Vector2(432, 440); p.button_pressed = i == 0
		p.pressed.connect(func() -> void: side = i; UiKit.sfx(&"click"); _cards[0].queue_redraw(); _cards[1].queue_redraw()); h.add_child(p); _cards.append(p)
	v.add_child(SectionHead.make("Enemy skill", 24))
	var d := HBoxContainer.new(); v.add_child(d); var dg := ButtonGroup.new()
	for i in 3:
		var b := UiButton.make(LEVELS[i], func() -> void: difficulty = i); b.toggle_mode = true; b.button_group = dg; b.button_pressed = i == 1; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; d.add_child(b)
	var f := HBoxContainer.new(); f.add_theme_constant_override(&"separation", 16); v.add_child(f)
	var back := UiButton.make("Back", _show.bind(&"home")); back.custom_minimum_size = Vector2(160, 56); f.add_child(back)
	_go = UiButton.make("Start the battle", func() -> void: start.emit(side, difficulty)); _go.custom_minimum_size.y = 56; _go.fs = 22; _go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; f.add_child(_go)
	return c

func _show(what: StringName) -> void:
	_home.visible = what == &"home"; _play.visible = what == &"play"; _settings.visible = what == &"settings"; _dim.visible = what != &"home"
	if what == &"home": _first.grab_focus(); UiKit.fade_in(_home)
	elif what == &"play": _go.grab_focus(); UiKit.fade_in(_play)
func _unhandled_input(e: InputEvent) -> void:
	if visible and _play.visible and e.is_action_pressed(&"ui_cancel"): _show(&"home"); get_viewport().set_input_as_handled()
