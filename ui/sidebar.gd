class_name Sidebar
extends Control
## The command sidebar: supply, minimap, next soldier, and two tabs of sliders.
signal hq_pressed
signal menu_pressed
const WIDTH := 380.0
var minimap: Minimap
var _top: Control
var _strip: Control
var _next: Control
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _banks: Array[SliderBank] = []
var _picker: UpgradePicker
var _wait := 0.0
var _supply_shown := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE); offset_left = -WIDTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	var m := MarginContainer.new(); m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(m)
	for s in ["margin_left", "margin_right"]: m.add_theme_constant_override(s, 20)
	m.add_theme_constant_override(&"margin_top", 17); m.add_theme_constant_override(&"margin_bottom", 17)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 6); m.add_child(v)
	_top = _canvas(v, 46, _draw_top)
	var h := HBoxContainer.new(); v.add_child(h)
	_strip = Control.new(); _strip.custom_minimum_size = Vector2(26, 0); _strip.draw.connect(_draw_strip); h.add_child(_strip)
	var f := MetalPanel.make(&"inset", 6); f.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(f)
	minimap = Minimap.new(); minimap.custom_minimum_size = Vector2(296, 296); f.add_child(minimap)
	_next = _canvas(v, 52, _draw_next)
	var t := HBoxContainer.new(); t.add_theme_constant_override(&"separation", 4); v.add_child(t)
	var group := ButtonGroup.new()
	for i in 2:
		var b := UiKit.button(["Orders", "Army"][i], [&"flag", &"troops"][i], _tab.bind(i))
		b.toggle_mode = true; b.button_group = group; b.size_flags_horizontal = SIZE_EXPAND_FILL; b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 44; b.add_theme_stylebox_override(&"pressed", UiKit.box("btn_on", 14, 18, 8)); b.add_theme_stylebox_override(&"hover_pressed", UiKit.box("btn_on", 14, 18, 8))
		t.add_child(b); _tabs.append(b)
	for i in 2:
		var p := VBoxContainer.new(); p.add_theme_constant_override(&"separation", 2); p.size_flags_vertical = SIZE_EXPAND_FILL
		v.add_child(p); _pages.append(p)
	_heading(_pages[0], "Send men to"); _bank(_pages[0], &"lanes")
	_heading(_pages[0], "Fighting"); _bank(_pages[0], &"stance")
	_heading(_pages[0], "Base works on"); _bank(_pages[0], &"base")
	_heading(_pages[1], "Train more"); _bank(_pages[1], &"mix")
	_heading(_pages[1], "Upgrades"); _picker = UpgradePicker.make(); _pages[1].add_child(_picker)
	_tab(0); _tabs[0].button_pressed = true
	_no_focus(self)

## Keys pan the camera here, so sliders must not take the focus from them.
func _no_focus(n: Node) -> void:
	for c in n.get_children():
		if c is Control and not c is Label: c.focus_mode = Control.FOCUS_NONE
		_no_focus(c)

func _canvas(p: Control, h: float, cb: Callable) -> Control:
	var c := Control.new(); c.custom_minimum_size.y = h; c.draw.connect(cb); p.add_child(c)
	return c

func _heading(p: Control, s: String) -> void:
	var c := Control.new(); c.custom_minimum_size.y = 28; p.add_child(c)
	c.draw.connect(func() -> void:
		var w := UiKit.text(c, s, 4, 14, 20, UiKit.AMBER, 0, true)
		c.draw_rect(Rect2(w + 14, 13, c.size.x - w - 18, 2), Color(0, 0, 0, 0.45)); c.draw_rect(Rect2(w + 14, 15, c.size.x - w - 18, 1), Color(1, 1, 1, 0.16)))

func _bank(p: Control, k: StringName) -> void:
	var b := SliderBank.make(k); b.size_flags_vertical = SIZE_EXPAND_FILL; b.size_flags_stretch_ratio = 1.0 if k == &"stance" else 3.0; p.add_child(b); _banks.append(b)

func _tab(i: int) -> void:
	for k in 2: _pages[k].visible = k == i

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.1
	var st := UiKit.state()
	if st: _supply_shown = st.supply if absf(st.supply - _supply_shown) > 200 else lerpf(_supply_shown, st.supply, 0.4)
	_top.queue_redraw(); _strip.queue_redraw(); _next.queue_redraw()
	for b in _banks: b.refresh()
	_picker.refresh()

func _draw() -> void: UiKit.metal(self, Rect2(Vector2.ZERO, size), false, true, false)

static func income(side: int) -> float:
	var n := Defs.base_income(Match.player_side)
	for i in Defs.POINTS.size(): if Minimap.point_owner(i) == side: n += Defs.POINTS[i].income
	return n

func _draw_top() -> void:
	var w := _top.size.x; var st := UiKit.state()
	var a := Rect2(0, 0, w * 0.6 - 3, 46); var b := Rect2(w * 0.6 + 3, 0, w * 0.4 - 3, 46)
	UiKit.inset(_top, a); UiKit.inset(_top, b)
	if st == null: return
	UiKit.draw_icon(_top, &"supply", Vector2(24, 23), 28, UiKit.AMBER)
	var x := 46 + UiKit.text(_top, str(roundi(_supply_shown)), 44, 23, 28, UiKit.AMBER, 0, true)
	UiKit.text(_top, "+%d/min" % roundi(income(st.id)), x + 8, 24, 19, UiKit.DIM)
	var men := Match.living(st.id).size()
	UiKit.draw_icon(_top, &"men", Vector2(b.position.x + 24, 23), 26, UiKit.side_color(st.id))
	UiKit.text(_top, "%d / %d" % [men, Defs.MEN_CAP], b.end.x - 12, 23, 26, UiKit.CREAM if men < Defs.MEN_CAP else UiKit.GOOD, 2, true)

## Power-bar style strip: one light per man.
func _draw_strip() -> void:
	var r := Rect2(Vector2.ZERO, _strip.size); UiKit.inset(_strip, r)
	var n := Match.living(Match.player_side).size(); var h := (r.size.y - 14) / Defs.MEN_CAP
	for i in Defs.MEN_CAP:
		var c := UiKit.side_color(Match.player_side) if i < n else Color(1, 1, 1, 0.07)
		_strip.draw_rect(Rect2(7, r.end.y - 7 - (i + 1) * h + 1.5, r.size.x - 14, h - 3), c)

func _draw_next() -> void:
	var r := Rect2(Vector2.ZERO, _next.size); UiKit.inset(_next, r)
	var st := UiKit.state()
	if st == null: return
	var full := Match.living(st.id).size() >= Defs.MEN_CAP
	var total := 22.0 if &"drill" in st.upgrades else Defs.PRODUCE_TIME
	var t := clampf(1.0 - st.produce_left / total, 0, 1)
	var poor: bool = not full and st.produce_left <= 0.05 and st.supply < Defs.ROLE_COST[st.next_role]
	_next.draw_rect(Rect2(5, r.end.y - 11, (r.size.x - 10) * t, 6), Color(UiKit.AMBER, 0.9))
	UiKit.draw_icon(_next, st.next_role, Vector2(28, 22), 32, UiKit.CREAM)
	UiKit.text(_next, "Next: " + str(Defs.ROLE_NAME[st.next_role]), 52, 21, 20, UiKit.CREAM, 0, true)
	UiKit.text(_next, "Full" if full else ("Need supply" if poor else UiKit.clock(st.produce_left)), r.end.x - 12, 21, 20, UiKit.AMBER, 2, true)
