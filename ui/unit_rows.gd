class_name UnitRows
extends VBoxContainer
## One row per soldier type: portrait, weapon, men in the field and the training slider.
const ROW := 60.0
var _bank := {}
var _count := {}
func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	for r: StringName in Defs.ROLES:
		var c := Control.new(); c.custom_minimum_size = Vector2(320, ROW); c.size_flags_vertical = SIZE_EXPAND_FILL; c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.draw.connect(_row.bind(c, r)); add_child(c); _count[r] = 0
		var s := FineSlider.make(""); s.bare = true; s.format = func(_x: float) -> String: return "%d%%" % roundi(_share(r) * 100.0)
		s.custom_minimum_size = Vector2(100, 28); c.add_child(s); s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); s.offset_left = 68; s.offset_top = 0; s.offset_right = -8
		s.set_anchors_preset(Control.PRESET_CENTER_LEFT); s.anchor_right = 1.0; s.offset_left = 68; s.offset_right = -8; s.offset_top = 1; s.offset_bottom = 29
		s.changed.connect(func(x: float) -> void: Match.issue(Match.player_side, &"set_mix", {"role": r, "value": x}); _redraw()); _bank[r] = s
	refresh()
func _share(r: StringName) -> float:
	var sum := 0.0
	for k in _bank: sum += _bank[k].value
	return _bank[r].value / sum if sum > 0.001 else 1.0 / _bank.size()
func _redraw() -> void:
	for k in _bank: _bank[k].queue_redraw()
func _row(c: Control, r: StringName) -> void:
	var side := Match.player_side; var h := c.size.y
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(UiKit.CREAM, 0.03))
	var p := Rect2(0, roundf((h - ROW) * 0.5), ROW, ROW); c.draw_rect(p, Color(UiKit.CREAM, 0.06)); UiKit.picture(c, UiKit.portrait(side, r), p); UiKit.frame(c, p)
	UiKit.text(c, Defs.ROLE_NAME[r], 72, h * 0.5 - 13, 18)
	UiKit.picture_fit(c, UiKit.gun(Defs.LOADOUT[side][r]), Rect2(c.size.x - 118, h * 0.5 - 25, 84, 24), Color(1, 1, 1, 0.9), 2)
	UiKit.number(c, str(_count[r]), c.size.x - 8, h * 0.5 - 13, 18, UiKit.CREAM if _count[r] else UiKit.DIM, 2)
func refresh() -> void:
	var st := UiKit.state()
	if st == null: return
	var n := {}
	for s in Match.soldiers: if is_instance_valid(s) and s.alive and s.side == st.id: n[s.role] = n.get(s.role, 0) + 1
	var dirty := false
	for r in _bank:
		if absf(st.mix[r] - _bank[r].value) > 0.0001: _bank[r].show_value(st.mix[r]); dirty = true
		if n.get(r, 0) != _count[r]: _count[r] = n.get(r, 0); _bank[r].get_parent().queue_redraw()
	if dirty: _redraw()
