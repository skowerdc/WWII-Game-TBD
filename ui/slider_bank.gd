class_name SliderBank
extends VBoxContainer
## A group of sliders tied to the player's side. Kinds: &"lanes", &"stance", &"base", &"mix".
const STANCE_WORD := ["Hold the line", "Careful", "Balanced", "Push", "All-out attack"]
var kind: StringName
var big := false
var _rows := {}

static func make(k: StringName, p_big := false) -> SliderBank:
	var b := SliderBank.new(); b.kind = k; b.big = p_big
	return b
func _ready() -> void:
	add_theme_constant_override(&"separation", 0)
	match kind:
		&"lanes": for i in 3: _row(i, Defs.LANE_NAME[i])
		&"stance":
			var s := _row(&"stance", "Stance", true)
			s.format = func(x: float) -> String: return STANCE_WORD[clampi(roundi(x * 4.0), 0, 4)]
			if big: s.ends = ["Hold", "Attack"]
			s.custom_minimum_size.y = 64 if big else 48
		&"base": for k in [[&"troops", "Troops"], [&"defense", "Defense"], [&"tech", "Tech"]]: _row(k[0], k[1])
		&"mix": for r in Defs.ROLES: _row(r, Defs.ROLE_NAME[r].replace(" gunner", ""))
	refresh()
func _row(key: Variant, title: String, stacked := false) -> FineSlider:
	var s := FineSlider.make(title, &"", stacked)
	s.label_w = 100.0
	if not stacked:
		s.custom_minimum_size = Vector2(160, 36 if big else 32)
		s.format = func(_x: float) -> String: return "%d%%" % roundi(_share(key) * 100.0)
	if kind == &"mix" and not big: s.bare = true
	s.changed.connect(_changed.bind(key)); _rows[key] = s
	add_child(s)
	return s
func _value(key: Variant) -> float:
	var st := UiKit.state()
	if st == null: return 0.5
	match kind:
		&"lanes": return st.lanes[key]
		&"stance": return st.stance
		&"base": return st.priorities[key]
	return st.mix[key]
func _share(key: Variant) -> float:
	var sum := 0.0
	for k in _rows: sum += _rows[k].value
	return _rows[key].value / sum if sum > 0.001 else 1.0 / _rows.size()
func _changed(x: float, key: Variant) -> void:
	var side := Match.player_side
	match kind:
		&"lanes": Match.issue(side, &"set_lane", {"lane": key, "value": x})
		&"stance": Match.issue(side, &"set_stance", {"value": x})
		&"base": Match.issue(side, &"set_priority", {"key": key, "value": x})
		&"mix": Match.issue(side, &"set_mix", {"role": key, "value": x})
	for k in _rows: _rows[k].queue_redraw()
func refresh() -> void:
	var dirty := false
	for k in _rows:
		var v := _value(k)
		if absf(v - _rows[k].value) > 0.0001: _rows[k].show_value(v); dirty = true
	if dirty:
		for k in _rows: _rows[k].queue_redraw()
func first() -> Control: return _rows.values()[0]
