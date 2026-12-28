class_name Sidebar
extends Control
## The command sidebar: supply and men, recon map, next soldier, and three tabs below.
const WIDTH := 360.0
const TABS := ["Orders", "Army", "Build"]
var minimap: Minimap
var _top: Control
var _next: Control
var _pages: Array[Control] = []
var _tabs: Array[UiButton] = []
var _banks: Array[Control] = []
var _wait := 0.0
var _supply := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE); offset_left = -WIDTH; mouse_filter = Control.MOUSE_FILTER_STOP
	var m := MarginContainer.new(); m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(m)
	for s in ["margin_left", "margin_right"]: m.add_theme_constant_override(s, 20)
	for s in ["margin_top", "margin_bottom"]: m.add_theme_constant_override(s, 16)
	var v := VBoxContainer.new(); m.add_child(v)
	_top = _canvas(v, 56, _draw_top)
	minimap = Minimap.new(); minimap.custom_minimum_size = Vector2(320, 320); v.add_child(minimap)
	var edge := Control.new(); edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); edge.mouse_filter = Control.MOUSE_FILTER_IGNORE; minimap.add_child(edge)
	edge.draw.connect(func() -> void: UiKit.frame(edge, Rect2(Vector2.ZERO, edge.size), Color(0, 0, 0, 0.6)); UiKit.ticks(edge, Rect2(Vector2.ZERO, edge.size), UiKit.CREAM, 8))
	_next = _canvas(v, 64, _draw_next)
	var t := HBoxContainer.new(); t.add_theme_constant_override(&"separation", 0); v.add_child(t); var group := ButtonGroup.new()
	for i in TABS.size():
		var b := UiButton.make(TABS[i], show_tab.bind(i), &"tab"); b.toggle_mode = true; b.button_group = group; b.size_flags_horizontal = SIZE_EXPAND_FILL; t.add_child(b); _tabs.append(b)
		var p := VBoxContainer.new(); p.add_theme_constant_override(&"separation", 0); p.size_flags_vertical = SIZE_EXPAND_FILL; _pages.append(p)
	for p in _pages: v.add_child(p)
	_pages[0].add_child(SectionHead.make("Send men to", 32)); _bank(_pages[0], SliderBank.make(&"lanes"), 3)
	_pages[0].add_child(SectionHead.make("How to fight", 32)); _bank(_pages[0], SliderBank.make(&"stance"), 0)
	_pages[0].add_child(SectionHead.make("The base works on", 32)); _bank(_pages[0], SliderBank.make(&"base"), 3)
	var h1 := SectionHead.make("Train", 32); h1.say("In the field"); _pages[1].add_child(h1); _bank(_pages[1], UnitRows.new(), 1)
	_pages[2].add_child(SectionHead.make("Buildings", 32)); _bank(_pages[2], UpgradePicker.new(), 1)
	show_tab(0); _no_focus(self)

## Keys pan the camera here, so controls must not take the focus from them.
func _no_focus(n: Node) -> void:
	for c in n.get_children():
		if c is Control and not c is Label: c.focus_mode = Control.FOCUS_NONE
		_no_focus(c)
func _canvas(p: Control, h: float, cb: Callable) -> Control:
	var c := Control.new(); c.custom_minimum_size.y = h; c.draw.connect(cb.bind(c)); p.add_child(c)
	return c
func _bank(p: Control, b: Control, grow: int) -> void:
	if grow: b.size_flags_vertical = SIZE_EXPAND_FILL
	if grow == 3: b.size_flags_vertical = SIZE_FILL
	p.add_child(b); _banks.append(b)
func show_tab(i: int) -> void:
	for k in _pages.size(): _pages[k].visible = k == i
	_tabs[i].button_pressed = true; UiKit.fade_in(_pages[i])

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.1
	var st := UiKit.state()
	if st: _supply = st.supply if absf(st.supply - _supply) > 200 else lerpf(_supply, st.supply, 0.4)
	_top.queue_redraw(); _next.queue_redraw()
	for b in _banks: if b.is_visible_in_tree(): b.call(&"refresh")

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size); draw_rect(r, UiKit.DEEP); draw_texture_rect(UiKit.tex("grain"), r, true, Color(1, 1, 1, 0.35))
	UiKit.vline(self, 0, 0, size.y, UiKit.LINE_HI)

static func income(side: int) -> float:
	var n := Defs.BASE_INCOME
	for i in Defs.POINTS.size(): if Minimap.point_owner(i) == side: n += Defs.POINTS[i].income
	return n

func _draw_top(c: Control) -> void:
	var w := c.size.x; var st := UiKit.state()
	if st == null: return
	UiKit.caps(c, "Supply", 0, 8); var x := UiKit.number(c, str(roundi(_supply)), 0, 34, 32, UiKit.CREAM)
	UiKit.number(c, "+%d a minute" % roundi(income(st.id)), x + 10, 38, 16, UiKit.DIM)
	var men := Match.living(st.id).size()
	UiKit.caps(c, "Men", w, 8, UiKit.DIM, 2)
	x = UiKit.number(c, " / %d" % Defs.MEN_CAP, w, 38, 18, UiKit.DIM, 2); UiKit.number(c, str(men), w - x, 34, 32, UiKit.CREAM, 2)
	var pw := 120.0 / Defs.MEN_CAP                       # one mark per man
	for i in Defs.MEN_CAP: c.draw_rect(Rect2(w - 120 + i * pw + 1, 53, pw - 2, 2), Color(UiKit.CREAM, 0.85 if i < men else 0.18))

func _draw_next(c: Control) -> void:
	var st := UiKit.state(); var w := c.size.x
	if st == null: return
	var full := Match.living(st.id).size() >= Defs.MEN_CAP; var total := 22.0 if &"drill" in st.upgrades else Defs.PRODUCE_TIME
	var t := clampf(1.0 - st.produce_left / total, 0, 1); var poor: bool = not full and st.produce_left <= 0.05 and st.supply < Defs.ROLE_COST[st.next_role]
	var p := Rect2(0, 0, 64, 64); c.draw_rect(p, Color(UiKit.CREAM, 0.06)); UiKit.picture(c, UiKit.portrait(st.id, st.next_role), p); UiKit.frame(c, p)
	UiKit.caps(c, "Next soldier", 76, 9); UiKit.text(c, Defs.ROLE_NAME[st.next_role], 76, 33, 22)
	UiKit.picture_fit(c, UiKit.gun(Defs.LOADOUT[st.id][st.next_role]), Rect2(w - 104, 18, 104, 28), Color.WHITE, 2)
	UiKit.text(c, "Full" if full else ("Needs supply" if poor else UiKit.clock(st.produce_left)), w, 9, 17, UiKit.BAD if poor else UiKit.CREAM, 2)
	c.draw_rect(Rect2(76, 58, w - 76, 2), Color(UiKit.CREAM, 0.15)); c.draw_rect(Rect2(76, 58, (w - 76) * t, 2), UiKit.BRASS)
