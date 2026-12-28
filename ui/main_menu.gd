class_name MainMenu
extends CanvasLayer
## Title screen. Emits start(side, difficulty).
signal start(side: int, difficulty: int)
const LEVELS := ["Easy", "Normal", "Hard"]
class SidePlate extends Button:
	var side := 0
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 104)
		draw_rect(Rect2(14, 14, size.x - 28, size.y - 28), Color(UiKit.side_color(side).darkened(0.45), 0.55 if button_pressed else 0.25))
		UiKit.emblem(self, side, c, 128)
		UiKit.text(self, Defs.SIDE_NAME[side], c.x, 200, 28, UiKit.AMBER if button_pressed else UiKit.CREAM, 1, true)
		UiKit.text(self, ["M1 Garand, BAR", "Gewehr 43, MG 42"][side], c.x, 230, 20, UiKit.DIM, 1)
var side := Defs.US
var difficulty := 1
var root: Control
var _home: Control
var _play: Control
var _settings: SettingsPanel
var _first: Button
var _go: Button
var _plates: Array[SidePlate] = []

func _ready() -> void:
	layer = 6; process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.theme = UiKit.theme(); root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; add_child(root)
	var bg := TextureRect.new(); bg.texture = load("res://ui/art/menu_bg.jpg"); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; root.add_child(bg)
	_home = _build_home(); _play = _build_play(); _play.visible = false
	_settings = SettingsPanel.new(); _settings.visible = false; root.add_child(_settings); _settings.closed.connect(_show.bind(&"home"))
	visibility_changed.connect(func() -> void: if visible: _show(&"home"))
	_show(&"home")

func _title(p: Control, s: String, fs: int) -> Label:
	var l := UiKit.label(s, fs); l.add_theme_font_override(&"font", UiKit.title_font()); p.add_child(l)
	return l

func _build_home() -> Control:
	var row := MarginContainer.new(); row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); row.add_theme_constant_override(&"margin_left", 90); root.add_child(row)
	var m := MetalPanel.make(&"metal", 46, 44); m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; m.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(m)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 12); m.add_child(v)
	var t := _title(v, "Boots\nand Brass", 78); t.add_theme_constant_override(&"line_spacing", -14)
	var s := UiKit.label("Command the front. Then fight on it.", 24, UiKit.AMBER, true); v.add_child(s)
	var gap := Control.new(); gap.custom_minimum_size.y = 14; v.add_child(gap)
	_first = _big(v, "Play", &"flag", func() -> void: _show(&"play"))
	_big(v, "Settings", &"tech", func() -> void: _show(&"settings"))
	_big(v, "Quit", &"home", func() -> void: get_tree().quit())
	return row

func _big(p: Control, s: String, ic: StringName, cb: Callable) -> Button:
	var b := UiKit.button(s, ic, cb); b.custom_minimum_size = Vector2(400, 68); b.add_theme_font_size_override(&"font_size", 30); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; p.add_child(b)
	return b

func _build_play() -> Control:
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(c)
	var m := MetalPanel.make(&"metal", 50, 42); c.add_child(m)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 14); m.add_child(v)
	_title(v, "Choose your side", 40)
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 16); v.add_child(h); var g := ButtonGroup.new()
	for i in 2:
		var p := SidePlate.new(); p.side = i; p.toggle_mode = true; p.button_group = g; p.custom_minimum_size = Vector2(370, 260); p.button_pressed = i == 0
		p.pressed.connect(func() -> void: side = i; UiKit.sfx(&"click"); _plates[0].queue_redraw(); _plates[1].queue_redraw())
		h.add_child(p); _plates.append(p)
	v.add_child(UiKit.label("Enemy skill", 24, UiKit.AMBER, true))
	var d := HBoxContainer.new(); d.add_theme_constant_override(&"separation", 10); v.add_child(d); var dg := ButtonGroup.new()
	for i in 3:
		var b := UiKit.button(LEVELS[i], &"", func() -> void: difficulty = i); b.toggle_mode = true; b.button_group = dg; b.button_pressed = i == 1; b.custom_minimum_size.y = 58; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_font_size_override(&"font_size", 24)
		for s in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(s, UiKit.box("btn_on", 14, 18, 8))
		d.add_child(b)
	for p in _plates:
		for s in ["pressed", "hover_pressed"]: p.add_theme_stylebox_override(s, UiKit.box("btn_on", 14))
	var f := HBoxContainer.new(); f.add_theme_constant_override(&"separation", 10); v.add_child(f)
	var back := UiKit.button("Back", &"", _show.bind(&"home")); back.custom_minimum_size = Vector2(200, 66); f.add_child(back)
	_go = UiKit.button("Start the battle", &"attack", func() -> void: start.emit(side, difficulty)); _go.custom_minimum_size.y = 66; _go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _go.add_theme_font_size_override(&"font_size", 28); f.add_child(_go)
	return c

func _show(what: StringName) -> void:
	_home.visible = what == &"home"; _play.visible = what == &"play"; _settings.visible = what == &"settings"
	if what == &"home": _first.grab_focus()
	elif what == &"play": _go.grab_focus()

func _unhandled_input(e: InputEvent) -> void:
	if visible and _play.visible and e.is_action_pressed(&"ui_cancel"): _show(&"home"); get_viewport().set_input_as_handled()
