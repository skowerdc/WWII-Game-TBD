class_name SettingsPanel
extends Control
## All settings on four pages. Reads and writes core/settings.gd.
signal closed
const PAGES := ["Picture", "Aiming", "Keys", "Sound and feedback"]
const PAGE_SIZE := Vector2(1184, 784)
const SHARED: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"hq_menu", &"drop_in", &"radio_yes", &"radio_no", &"pause", &"help"]
var _panel: Control
var _pages: Array[Control] = []
var _tabs: Array[UiButton] = []
var _keys := {}                ## action -> UiButton
var _wait_for: StringName = &""
var _warn: Label
var _sync: Array[Callable] = []

func _ready() -> void:
	UiKit.setup_settings()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP; theme = UiKit.theme()
	_panel = Control.new(); _panel.size = PAGE_SIZE; add_child(_panel); resized.connect(_place)
	_panel.draw.connect(func() -> void: UiKit.panel(_panel, Rect2(Vector2.ZERO, PAGE_SIZE), UiKit.DEEP); UiKit.vline(_panel, 264, 32, PAGE_SIZE.y - 64))
	var side := VBoxContainer.new(); side.position = Vector2(32, 32); side.size = Vector2(200, PAGE_SIZE.y - 64); side.add_theme_constant_override(&"separation", 0); _panel.add_child(side)
	side.add_child(UiKit.title("Settings", 40)); var gap := Control.new(); gap.custom_minimum_size.y = 24; side.add_child(gap)
	var group := ButtonGroup.new()
	for i in PAGES.size():
		var b := UiButton.make(PAGES[i], show_page.bind(i), &"tab"); b.left = true; b.toggle_mode = true; b.button_group = group; b.custom_minimum_size.y = 40; side.add_child(b); _tabs.append(b)
	var fill := Control.new(); fill.size_flags_vertical = SIZE_EXPAND_FILL; side.add_child(fill)
	side.add_child(UiButton.make("Back", func() -> void: closed.emit(), &"box", &"", "Esc"))
	for i in PAGES.size():
		var p := VBoxContainer.new(); p.position = Vector2(296, 32); p.size = Vector2(856, PAGE_SIZE.y - 64); p.add_theme_constant_override(&"separation", 0); p.visible = i == 0; _panel.add_child(p); _pages.append(p)
	_picture(_pages[0]); _aiming(_pages[1]); _keys_page(_pages[2]); _sound(_pages[3])
	_warn = UiKit.label("", 18); _warn.position = Vector2(296, PAGE_SIZE.y - 56); _warn.size = Vector2(856, 24); _panel.add_child(_warn)
	_tabs[0].button_pressed = true; visibility_changed.connect(_on_visible)
	_place(); sync()
func _on_visible() -> void:
	if is_visible_in_tree(): sync(); _tabs[0].grab_focus(); UiKit.fade_in(self)
	else: _stop_wait()
func _place() -> void:
	var k := minf(1.0, minf((size.x - 32) / PAGE_SIZE.x, (size.y - 32) / PAGE_SIZE.y)); _panel.scale = Vector2(k, k); _panel.position = ((size - PAGE_SIZE * k) * 0.5).round()
func show_page(i: int) -> void:
	_stop_wait()
	for k in _pages.size(): _pages[k].visible = k == i
	_tabs[i].button_pressed = true; UiKit.fade_in(_pages[i])
func sync() -> void: for c in _sync: c.call()

## One line: name on the left, control on the right, a hairline below.
func _row(p: Control, title: String, note := "") -> Control:
	var r := Control.new(); r.custom_minimum_size = Vector2(856, 48); p.add_child(r)
	r.draw.connect(func() -> void:
		var w := UiKit.text(r, title, 0, 23, 19); UiKit.hline(r, 0, 47, r.size.x, Color(UiKit.CREAM, 0.09))
		if note: UiKit.text(r, note, w + 14, 24, 16, UiKit.DIM))
	return r
func _head(p: Control, s: String) -> void: p.add_child(SectionHead.make(s, 48))

## Live while dragging, saved to disk on release.
func _slider(p: Control, key: StringName, title: String, a: float, b: float, step: float, fmt: Callable, ticks := 5) -> FineSlider:
	var s := FineSlider.make(""); s.bare = true; s.from = a; s.to = b; s.step = step; s.key_step = step; s.format = fmt; s.font_size = 19; s.value_w = 96; s.steps = ticks
	var r := _row(p, title); r.add_child(s); s.position = Vector2(416, 7); s.size = Vector2(440, 32); s.custom_minimum_size = Vector2(440, 32)
	s.changed.connect(func(x: float) -> void: Settings.v[key] = _cast(key, x); Settings.changed.emit(key))
	s.released.connect(func(x: float) -> void: Settings.put(key, _cast(key, x)))
	_sync.append(func() -> void: s.show_value(float(Settings.g(key))))
	return s
func _cast(key: StringName, x: float) -> Variant: return int(x) if Settings.v[key] is int else x

func _switch(p: Control, key: StringName, title: String, off := "Off", on := "On", note := "") -> void:
	var r := _row(p, title, note); var g := ButtonGroup.new(); var bs: Array[UiButton] = []
	for i in 2:
		var b := UiButton.make([off, on][i], func() -> void: Settings.put(key, i == 1)); b.toggle_mode = true; b.button_group = g; b.custom_minimum_size = Vector2(92, 32)
		r.add_child(b); b.position = Vector2(672 + i * 92, 7); b.set_deferred(&"size", Vector2(92, 32)); bs.append(b)
	_sync.append(func() -> void: bs[1 if Settings.g(key) else 0].button_pressed = true)

static func _pct(x: float) -> String: return "%d%%" % roundi(x * 100)
static func _times(x: float) -> String: return "%.2f" % x

func _picture(p: Control) -> void:
	_head(p, "Quality")
	_slider(p, &"quality", "Graphics", 0, 4, 1, func(x: float) -> String: return Settings.QUALITY_NAME[int(x)])
	_slider(p, &"resolution", "Resolution", 0.4, 1.5, 0.05, func(x: float) -> String:
		var z: Vector2 = Vector2(DisplayServer.window_get_size()) * x * Atmosphere.SCALE[clampi(Settings.g(&"quality"), 0, 4)]; return "%d x %d" % [roundi(z.x), roundi(z.y)])
	_slider(p, &"fov", "Field of view", 55, 95, 1, func(x: float) -> String: return "%d°" % int(x))
	_switch(p, &"gore", "Gore")
	_slider(p, &"ink", "Ink lines", 0.0, 1.4, 0.1, func(x: float) -> String: return "Off" if x < .05 else "%d%%" % roundi(x * 100))
	_head(p, "World")
	_slider(p, &"daytime", "Time of day", 0, 4, 1, func(x: float) -> String: return ["Changing", "Evening sun", "Dusk", "Night", "Dawn"][int(x)])
	_slider(p, &"weather", "Weather", 0, 4, 1, func(x: float) -> String: return ["Changing", "Clear", "Fog", "Rain", "Storm"][int(x)])
	_head(p, "Screen")
	_switch(p, &"fullscreen", "Display", "Window", "Full")
	_switch(p, &"vsync", "Vsync")
	var caps := [0, 30, 40, 60, 90, 120, 144]; var f := FineSlider.make(""); f.bare = true; f.to = caps.size() - 1; f.step = 1; f.key_step = 1; f.steps = caps.size(); f.font_size = 19; f.value_w = 96
	f.format = func(x: float) -> String: return "None" if x < 0.5 else "%d fps" % caps[int(x)]
	var r := _row(p, "Frame rate limit"); r.add_child(f); f.position = Vector2(416, 7); f.size = Vector2(440, 32); f.custom_minimum_size = Vector2(440, 32)
	f.changed.connect(func(x: float) -> void: Settings.put(&"fps_cap", caps[int(x)])); _sync.append(func() -> void: f.show_value(maxi(0, caps.find(int(Settings.g(&"fps_cap"))))))
	_switch(p, &"show_fps", "Show frame rate"); _switch(p, &"auto_update", "Update the game at startup")

func _aiming(p: Control) -> void:
	_head(p, "Mouse speed")
	for s in [[&"sens_hip", "From the hip"], [&"sens_ads", "Down the sights"], [&"sens_scope", "Through a scope"], [&"sens_command", "Scrolling in command view"]]: _slider(p, s[0], s[1], 0.1, 3.0, 0.05, _times)
	_switch(p, &"invert_y", "Invert up and down")
	_head(p, "Reticle"); _switch(p, &"ads_reticle", "Reticle while aiming"); _slider(p, &"reticle_scale", "Reticle size", 0.75, 1.5, 0.05, _pct, 4)
	_head(p, "Controls")
	_switch(p, &"ads_toggle", "Aim", "Hold", "Toggle"); _switch(p, &"crouch_toggle", "Crouch", "Hold", "Toggle"); _switch(p, &"sprint_toggle", "Sprint", "Hold", "Toggle")

func _sound(p: Control) -> void:
	_head(p, "Volume"); _slider(p, &"vol_master", "Main", 0, 1, 0.05, _pct); _slider(p, &"vol_sfx", "Battle", 0, 1, 0.05, _pct); _slider(p, &"vol_music", "Film score", 0, 1, 0.05, _pct); _slider(p, &"vol_ui", "Radio and menus", 0, 1, 0.05, _pct)
	_head(p, "Feedback"); _slider(p, &"camera_shake", "Camera shake", 0, 1, 0.05, _pct)
	_switch(p, &"hit_markers", "Hit markers"); _switch(p, &"headshot_sound", "Headshot sound"); _switch(p, &"kill_feed", "Kill feed")

func _keys_page(p: Control) -> void:
	var cols := HBoxContainer.new(); cols.add_theme_constant_override(&"separation", 40); p.add_child(cols); var col: Array[VBoxContainer] = []
	for i in 2: var c := VBoxContainer.new(); c.add_theme_constant_override(&"separation", 0); c.custom_minimum_size.x = 408; cols.add_child(c); col.append(c)
	var sets := {"Both views": [], "Command view": [], "Soldier": []}
	for a: StringName in Settings.ACTIONS: sets[["Both views", "Command view", "Soldier"][_group(a)]].append(a)
	for s: String in sets:
		if sets[s].is_empty(): continue
		var c := col[1 if s == "Soldier" else 0]; c.add_child(SectionHead.make(s, 40))
		for a: StringName in sets[s]:
			var r := Control.new(); r.custom_minimum_size = Vector2(408, 38); c.add_child(r)
			var words: String = String(Settings.ACTIONS[a][0]).trim_prefix("Command: ")
			words = words.left(1).to_upper() + words.substr(1)
			r.draw.connect(func() -> void: UiKit.text(r, words, 0, 19, 18); UiKit.hline(r, 0, 37, r.size.x, Color(UiKit.CREAM, 0.09)))
			var b := UiButton.make("", _start_wait.bind(a)); b.custom_minimum_size = Vector2(136, 31); r.add_child(b); b.position = Vector2(272, 3); b.set_deferred(&"size", Vector2(136, 31)); _keys[a] = b
	var gap := Control.new(); gap.custom_minimum_size.y = 12; col[0].add_child(gap)
	col[0].add_child(UiButton.make("Reset all keys", func() -> void: _stop_wait(); Settings.reset_binds(); _show_keys())); _sync.append(_show_keys)

## 0 both views, 1 command view only, 2 soldier only
static func _group(a: StringName) -> int: return 1 if String(a).begins_with("cmd_") else (0 if a in SHARED else 2)
## The same key may be used once per view. A tap on the attack key and holding "move left" also live together.
func _conflicts(a: StringName) -> Array:
	var out := []
	for o: StringName in Settings.binds:
		if o == a or typeof(Settings.binds[o]) != typeof(Settings.binds[a]) or Settings.binds[o] != Settings.binds[a]: continue
		if _group(a) + _group(o) == 3 or (a in [&"cmd_attack", &"move_left"] and o in [&"cmd_attack", &"move_left"]): continue
		out.append(o)
	return out
func _show_keys() -> void:
	if _warn == null: return
	var clash := ""
	for a: StringName in _keys:
		var b: UiButton = _keys[a]; var c := _conflicts(a); b.modulate = Color(1.0, 0.55, 0.45) if c else Color.WHITE
		b.set_pressed_no_signal(false); b.say("Press a key" if a == _wait_for else Settings.bind_text(a)); b.queue_redraw()
		if c: clash = "%s is used for both %s and %s." % [Settings.bind_text(a), String(Settings.ACTIONS[a][0]).to_lower(), String(Settings.ACTIONS[c[0]][0]).to_lower()]
	_warn.text = "Press a key or mouse button. Escape cancels." if _wait_for != &"" else clash
	_warn.add_theme_color_override(&"font_color", UiKit.BRASS if _wait_for != &"" else UiKit.BAD)
func _start_wait(a: StringName) -> void: _wait_for = a; _show_keys()
func _stop_wait() -> void:
	if _wait_for != &"": _wait_for = &""; _show_keys()
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if _wait_for != &"":
		var key: bool = e is InputEventKey and e.pressed and not e.echo
		if key or (e is InputEventMouseButton and e.pressed):
			get_viewport().set_input_as_handled(); var a := _wait_for; _wait_for = &""
			if not (key and e.keycode == KEY_ESCAPE and a != &"pause"): Settings.rebind(a, e)
			_show_keys()
	elif e.is_action_pressed(&"ui_cancel"): get_viewport().set_input_as_handled(); closed.emit()
