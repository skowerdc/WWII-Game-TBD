class_name UpgradePicker
extends VBoxContainer
## Six buildings the base can put up. Click one to save for it. The picture is the real building.
class Tile extends Button:
	var id: StringName
	var progress := 0.0
	var lit := false
	var done := false
	var _h := 0.0
	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: s.connect(set_process.bind(true))
		set_process(false)
	func _process(dt: float) -> void:
		var t := 1.0 if is_hovered() or has_focus() else 0.0
		_h = move_toward(_h, t, dt / UiKit.FADE); queue_redraw()
		if _h == t: set_process(false)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size); var bar := 24.0
		draw_rect(r, Color(UiKit.CREAM, 0.035 + 0.05 * _h)); if lit: draw_rect(r, Color(UiKit.BRASS, 0.10))
		var a := 1.0 if done or lit else 0.85 + 0.15 * _h
		UiKit.picture_fit(self, UiKit.building(Match.player_side, id), Rect2(4, 2, size.x - 8, size.y - bar - 2), Color(a, a, a, 1.0 if done or lit else 0.85))
		UiKit.text(self, Defs.UPGRADES[id].name, size.x * 0.5, size.y - bar * 0.5 - 1, 16, UiKit.CREAM if done or lit or _h > 0.5 else UiKit.DIM, 1)
		UiKit.frame(self, r, Color(UiKit.BRASS, 0.8) if lit or has_focus() else UiKit.LINE.lerp(UiKit.LINE_HI, _h))
		if lit: draw_rect(Rect2(0, size.y - 2, size.x * progress, 2), UiKit.BRASS)
		if done: UiKit.draw_icon(self, &"check", Vector2(size.x - 14, 14), 18, UiKit.GOOD)
var columns := 3
var _tiles := {}
var _info: Control
var _over: StringName = &""
var _sig := ""

func _ready() -> void:
	var g := GridContainer.new(); g.columns = columns; g.size_flags_vertical = SIZE_EXPAND_FILL
	g.add_theme_constant_override(&"h_separation", 8); g.add_theme_constant_override(&"v_separation", 8); add_child(g)
	for id: StringName in Defs.UPGRADES:
		var t := Tile.new(); t.id = id; t.custom_minimum_size = Vector2(96, 92); t.size_flags_horizontal = SIZE_EXPAND_FILL; t.size_flags_vertical = SIZE_EXPAND_FILL
		t.pressed.connect(_pick.bind(id)); t.mouse_entered.connect(_hover.bind(id)); t.mouse_exited.connect(_hover.bind(&"")); t.focus_entered.connect(_hover.bind(id)); t.focus_exited.connect(_hover.bind(&""))
		g.add_child(t); _tiles[id] = t
	_info = Control.new(); _info.custom_minimum_size.y = 72; _info.draw.connect(_draw_info); add_child(_info)
	refresh()
func _pick(id: StringName) -> void: UiKit.sfx(&"click"); Match.issue(Match.player_side, &"choose_upgrade", {"id": id}); refresh()
func _hover(id: StringName) -> void: _over = id; refresh()
func _draw_info() -> void:
	var st := UiKit.state()
	if st == null: return
	var id: StringName = _over if _over != &"" else st.upgrade_target; var w := _info.size.x
	if id == &"":
		UiKit.text(_info, "Nothing being built", 0, 14, 18); UiKit.text(_info, "Pick a building. Tech pays for it over time.", 0, 38, 16, UiKit.DIM)
		return
	var u: Dictionary = Defs.UPGRADES[id]; UiKit.text(_info, u.name, 0, 14, 18)
	if id in st.upgrades: UiKit.text(_info, "Built", w, 14, 18, UiKit.GOOD, 2)
	elif id == st.upgrade_target: UiKit.number(_info, "%d / %d" % [roundi(st.upgrade_progress * u.cost), u.cost], w, 14, 18, UiKit.BRASS, 2)
	else: UiKit.number(_info, "%d supply" % u.cost, w, 14, 18, UiKit.DIM, 2)
	var f := UiKit.font(400); _info.draw_multiline_string(f, Vector2(0, 42), u.desc, HORIZONTAL_ALIGNMENT_LEFT, w, 16, 2, UiKit.DIM)
func refresh() -> void:
	var st := UiKit.state()
	if st == null: return
	for id in _tiles:
		var t: Tile = _tiles[id]; var lit: bool = st.upgrade_target == id and not id in st.upgrades; var done: bool = id in st.upgrades
		if lit != t.lit or done != t.done or (lit and absf(t.progress - st.upgrade_progress) > 0.003): t.lit = lit; t.done = done; t.progress = st.upgrade_progress; t.queue_redraw()
	var sig := "%s%s%d%d" % [_over, st.upgrade_target, roundi(st.upgrade_progress * 400.0), st.upgrades.size()]
	if sig != _sig: _sig = sig; _info.queue_redraw()
