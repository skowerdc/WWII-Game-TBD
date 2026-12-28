class_name SettingsPanel
extends Control
## All settings on four pages. Reads and writes core/settings.gd.
signal closed
const PAGES := [["Picture", &"optics"], ["Aiming", &"sniper"], ["Keys", &"tech"], ["Sound and feedback", &"radio"]]
const PAGE_SIZE := Vector2(1240, 866)
var _panel: MetalPanel
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _keys := {}                ## action -> Button
var _wait_for: StringName = &""
var _warn: Label
var _sync: Array[Callable] = []

func _ready() -> void:
	UiKit.setup_settings()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP; theme = UiKit.theme()
	_panel = MetalPanel.make(&"metal", 40, 32); _panel.size = PAGE_SIZE; add_child(_panel); resized.connect(_place)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 14); _panel.add_child(v)
	var h := HBoxContainer.new(); v.add_child(h)
	var t := UiKit.label("Settings", 36); t.add_theme_font_override(&"font", UiKit.title_font()); t.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(t)
	var tabs := HBoxContainer.new(); v.add_child(tabs); var group := ButtonGroup.new()
	for i in PAGES.size():
		var b := UiKit.button(PAGES[i][0], PAGES[i][1], show_page.bind(i)); b.toggle_mode = true; b.button_group = group
		b.size_flags_horizontal = SIZE_EXPAND_FILL; b.custom_minimum_size.y = 52
		for s in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(s, UiKit.box("btn_on", 14, 18, 8))
		tabs.add_child(b); _tabs.append(b)
	var holder := MetalPanel.make(&"strip", 22, 14); holder.size_flags_vertical = SIZE_EXPAND_FILL; v.add_child(holder)
	for i in PAGES.size():
		var p: Control = GridContainer.new() if i != 2 else VBoxContainer.new()
		if p is GridContainer: p.columns = 2; p.add_theme_constant_override(&"h_separation", 34); p.add_theme_constant_override(&"v_separation", 8)
		p.visible = i == 0; holder.add_child(p); _pages.append(p)
	_picture(_pages[0]); _aiming(_pages[1]); _keys_page(_pages[2]); _sound(_pages[3])
	var foot := HBoxContainer.new(); v.add_child(foot)
	_warn = UiKit.label("", 21, UiKit.AMBER, true); _warn.size_flags_horizontal = SIZE_EXPAND_FILL; foot.add_child(_warn)
	var back := UiKit.button("Back", &"", func() -> void: closed.emit()); back.custom_minimum_size = Vector2(200, 54); foot.add_child(back)
	_tabs[0].button_pressed = true
	visibility_changed.connect(_on_visible)
	_place(); sync()

func _on_visible() -> void:
	if is_visible_in_tree(): sync(); _tabs[0].grab_focus()
	else: _stop_wait()

func _place() -> void:
	var k := minf(1.0, minf((size.x - 24) / PAGE_SIZE.x, (size.y - 24) / PAGE_SIZE.y))
	_panel.size = PAGE_SIZE; _panel.pivot_offset = PAGE_SIZE * 0.5; _panel.scale = Vector2(k, k); _panel.position = (size - PAGE_SIZE) * 0.5

func show_page(i: int) -> void:
	_stop_wait()
	for k in _pages.size(): _pages[k].visible = k == i
	_tabs[i].button_pressed = true

func sync() -> void:
	for c in _sync: c.call()

## Live while dragging, saved to disk on release.
func _slider(p: Control, key: StringName, title: String, a: float, b: float, step: float, fmt: Callable) -> MetalSlider:
	var s := MetalSlider.make(title, &"", true)
	s.from = a; s.to = b; s.step = step; s.key_step = step; s.format = fmt; s.font_size = 21; s.custom_minimum_size = Vector2(520, 66)
	s.changed.connect(func(x: float) -> void: Settings.v[key] = _cast(key, x); Settings.changed.emit(key))
	s.released.connect(func(x: float) -> void: Settings.put(key, _cast(key, x)))
	_sync.append(func() -> void: s.show_value(float(Settings.g(key))))
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_child(s)
	return s

func _cast(key: StringName, x: float) -> Variant: return int(x) if Settings.v[key] is int else x

func _switch(p: Control, key: StringName, title: String, off := "Off", on := "On") -> void:
	var h := HBoxContainer.new(); h.custom_minimum_size = Vector2(520, 60); h.size_flags_horizontal = SIZE_EXPAND_FILL; p.add_child(h)
	var l := UiKit.label(title, 21, UiKit.CREAM, true); l.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(l)
	var g := ButtonGroup.new(); var bs: Array[Button] = []
	for i in 2:
		var b := UiKit.button([off, on][i], &"", func() -> void: Settings.put(key, i == 1))
		b.toggle_mode = true; b.button_group = g; b.custom_minimum_size = Vector2(104, 48); b.size_flags_vertical = SIZE_SHRINK_CENTER
		for s in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(s, UiKit.box("btn_on", 14, 18, 8))
		h.add_child(b); bs.append(b)
	_sync.append(func() -> void: bs[1 if Settings.g(key) else 0].button_pressed = true)

static func _pct(x: float) -> String: return "%d%%" % roundi(x * 100)
static func _times(x: float) -> String: return "%.2f" % x

func _picture(p: Control) -> void:
	var q := _slider(p, &"quality", "Graphics", 0, 4, 1, func(x: float) -> String: return Settings.QUALITY_NAME[int(x)])
	q.steps = 5; q.ends = ["Fastest", "Best looking"]; q.custom_minimum_size.y = 90
	_slider(p, &"fov", "Field of view", 55, 95, 1, func(x: float) -> String: return "%d degrees" % int(x))
	var caps := [0, 30, 40, 60, 90, 120, 144]
	var f := MetalSlider.make("Frame rate limit", &"", true)
	f.to = caps.size() - 1; f.step = 1; f.key_step = 1; f.steps = caps.size(); f.font_size = 21; f.custom_minimum_size = Vector2(520, 66)
	f.format = func(x: float) -> String: return "None" if x < 0.5 else "%d fps" % caps[int(x)]
	f.changed.connect(func(x: float) -> void: Settings.put(&"fps_cap", caps[int(x)]))
	_sync.append(func() -> void: f.show_value(maxi(0, caps.find(int(Settings.g(&"fps_cap")))))); p.add_child(f)
	_switch(p, &"fullscreen", "Screen", "Window", "Full")
	_switch(p, &"vsync", "Vsync"); _switch(p, &"show_fps", "Show frame rate"); _switch(p, &"gore", "Gore"); 

func _aiming(p: Control) -> void:
	for s in [[&"sens_hip", "Mouse speed, from the hip"], [&"sens_ads", "Mouse speed, down the sights"], [&"sens_scope", "Mouse speed, through a scope"], [&"sens_command", "Scroll speed, command view"]]:
		_slider(p, s[0], s[1], 0.1, 3.0, 0.05, _times)
	_switch(p, &"ads_toggle", "Aim", "Hold", "Toggle"); _switch(p, &"crouch_toggle", "Crouch", "Hold", "Toggle")
	_switch(p, &"sprint_toggle", "Sprint", "Hold", "Toggle"); _switch(p, &"invert_y", "Invert up and down")
	_switch(p, &"ads_dot", "Centre dot while aiming")

func _sound(p: Control) -> void:
	_slider(p, &"vol_master", "Main volume", 0, 1, 0.05, _pct); _slider(p, &"vol_sfx", "Battle volume", 0, 1, 0.05, _pct)
	_slider(p, &"vol_ui", "Radio and menu volume", 0, 1, 0.05, _pct); _slider(p, &"camera_shake", "Camera shake", 0, 1, 0.05, _pct)
	_switch(p, &"hit_markers", "Hit markers"); _switch(p, &"headshot_sound", "Headshot sound"); _switch(p, &"kill_feed", "Kill feed")

func _keys_page(p: Control) -> void:
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override(&"h_separation", 34); g.add_theme_constant_override(&"v_separation", 5); p.add_child(g)
	for a: StringName in Settings.ACTIONS:
		var h := HBoxContainer.new(); h.custom_minimum_size = Vector2(520, 44); h.size_flags_horizontal = SIZE_EXPAND_FILL; g.add_child(h)
		var l := UiKit.label(Settings.ACTIONS[a][0], 21); l.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(l)
		var b := UiKit.button("", &"", _start_wait.bind(a)); b.custom_minimum_size = Vector2(190, 44); h.add_child(b); _keys[a] = b
	var r := UiKit.button("Reset all keys", &"auto", func() -> void: _stop_wait(); Settings.reset_binds(); _show_keys()); r.custom_minimum_size.y = 44; g.add_child(r)
	_sync.append(_show_keys)

func _conflicts(a: StringName) -> Array:
	var out := []
	for o: StringName in Settings.binds:
		if o != a and typeof(Settings.binds[o]) == typeof(Settings.binds[a]) and Settings.binds[o] == Settings.binds[a]: out.append(o)
	return out

func _show_keys() -> void:
	var clash := ""
	for a: StringName in _keys:
		var b: Button = _keys[a]; var c := _conflicts(a)
		b.text = "Press a key" if a == _wait_for else Settings.bind_text(a)
		b.add_theme_color_override(&"font_color", UiKit.BAD if c else UiKit.CREAM)
		if c: clash = "%s is used for both %s and %s." % [Settings.bind_text(a), String(Settings.ACTIONS[a][0]).to_lower(), String(Settings.ACTIONS[c[0]][0]).to_lower()]
	_warn.text = "Press a key or mouse button. Escape cancels." if _wait_for != &"" else clash
	_warn.add_theme_color_override(&"font_color", UiKit.AMBER if _wait_for != &"" else UiKit.BAD)

func _start_wait(a: StringName) -> void: _wait_for = a; _show_keys()
func _stop_wait() -> void:
	if _wait_for != &"": _wait_for = &""; _show_keys()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if _wait_for != &"":
		var key: bool = e is InputEventKey and e.pressed and not e.echo
		if key or (e is InputEventMouseButton and e.pressed):
			get_viewport().set_input_as_handled()
			var a := _wait_for; _wait_for = &""
			if not (key and e.keycode == KEY_ESCAPE and a != &"pause"): Settings.rebind(a, e)
			_show_keys()
	elif e.is_action_pressed(&"ui_cancel"): get_viewport().set_input_as_handled(); closed.emit()
