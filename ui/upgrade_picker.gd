class_name UpgradePicker
extends VBoxContainer
## Six upgrade tiles, one line of words and a progress bar. Click a tile to save up for it.
class Tile extends Button:
	var id: StringName
	var progress := 0.0
	var lit := false
	var done := false
	var big := false
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5 - (16 if big else 0))
		var col := UiKit.GOOD if done else (UiKit.AMBER if lit else UiKit.CREAM)
		if lit and progress > 0.0:
			var h := (size.y - 12) * progress
			draw_rect(Rect2(6, size.y - 6 - h, size.x - 12, h), Color(UiKit.AMBER, 0.28))
		UiKit.draw_icon(self, id, c, 38 if big else 34, col)
		if done: UiKit.draw_icon(self, &"check", Vector2(size.x - 14, 14), 20, UiKit.GOOD)
		if big: UiKit.text(self, Defs.UPGRADES[id].name, c.x, size.y - 24, 18, col, 1, true)
var big := false
var _tiles := {}
var _name: Label
var _cost: Label
var _desc: Label
var _bar: Control
var _over: StringName = &""

static func make(p_big := false) -> UpgradePicker:
	var u := UpgradePicker.new(); u.big = p_big
	return u

func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	var g := GridContainer.new(); g.columns = 3 if big else 6
	g.add_theme_constant_override(&"h_separation", 4); g.add_theme_constant_override(&"v_separation", 4)
	add_child(g)
	for id: StringName in Defs.UPGRADES:
		var t := Tile.new(); t.id = id; t.big = big
		t.custom_minimum_size = Vector2(120, 84) if big else Vector2(50, 50)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.pressed.connect(_pick.bind(id))
		t.mouse_entered.connect(_hover.bind(id)); t.mouse_exited.connect(_hover.bind(&""))
		t.focus_entered.connect(_hover.bind(id)); t.focus_exited.connect(_hover.bind(&""))
		g.add_child(t); _tiles[id] = t
	var h := HBoxContainer.new(); add_child(h)
	_name = UiKit.label("", 19, UiKit.CREAM, true); _name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(_name)
	_cost = UiKit.label("", 19, UiKit.AMBER, true); h.add_child(_cost)
	_bar = Control.new(); _bar.custom_minimum_size.y = 16; _bar.draw.connect(_draw_bar); add_child(_bar)
	_desc = UiKit.label("", 18, UiKit.DIM); _desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size.y = 48; _desc.max_lines_visible = 2; add_child(_desc)
	_desc.add_theme_constant_override(&"line_spacing", -5)
	refresh()

func _pick(id: StringName) -> void:
	UiKit.sfx(&"click")
	Match.issue(Match.player_side, &"choose_upgrade", {"id": id}); refresh()

func _hover(id: StringName) -> void: _over = id; refresh()

func _progress() -> float:
	var st := UiKit.state()
	return st.upgrade_progress if st and st.upgrade_target != &"" else 0.0

func _draw_bar() -> void:
	var r := Rect2(Vector2.ZERO, _bar.size)
	_bar.draw_style_box(UiKit.box("groove", 7), r)
	_bar.draw_rect(Rect2(4, 4, (r.size.x - 8) * _progress(), r.size.y - 8), UiKit.AMBER)

func refresh() -> void:
	var st := UiKit.state()
	if st == null: return
	for id in _tiles:
		var t: Tile = _tiles[id]
		var lit: bool = st.upgrade_target == id; var done: bool = id in st.upgrades
		if lit != t.lit or done != t.done or (lit and absf(t.progress - st.upgrade_progress) > 0.004):
			t.lit = lit; t.done = done; t.progress = st.upgrade_progress
			var b := UiKit.box("btn_on" if lit else "btn", 14)
			t.add_theme_stylebox_override(&"normal", b); t.queue_redraw(); _bar.queue_redraw()
	var id: StringName = _over if _over != &"" else st.upgrade_target
	if id == &"":
		_name.text = "Pick an upgrade"; _cost.text = ""; _desc.text = "Tech pays for it over time."
		return
	var u: Dictionary = Defs.UPGRADES[id]
	_name.text = u.name; _desc.text = u.desc
	if id in st.upgrades: _cost.text = "Done"
	elif id == st.upgrade_target: _cost.text = "%d / %d" % [roundi(st.upgrade_progress * u.cost), u.cost]
	else: _cost.text = "%d supply" % u.cost
