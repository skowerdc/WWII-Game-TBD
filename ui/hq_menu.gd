class_name HqMenu
extends Control
## Field HQ: a map table and a radio set, over the live fight. Tab opens and closes it.
const OPEN_TIME := 0.12
const PRESETS := [
	["Hold the line", &"defense", {"stance": 0.0, "troops": 0.5, "defense": 0.8, "tech": 0.2}],
	["Balanced", &"flag", {"stance": 0.55, "troops": 0.6, "defense": 0.2, "tech": 0.2}],
	["All-out push", &"attack", {"stance": 1.0, "troops": 1.0, "defense": 0.05, "tech": 0.1}],
]
signal opened(on: bool)
var is_open := false
var radio: RadioPanel          ## set by Hud, for the status line
var dim := 0.4                 ## darkness behind the table, set by Hud
var _t := 0.0
var _table: Control
var _status: Label
var _facts: Label
var _banks: Array[SliderBank] = []
var _picker: UpgradePicker
var _presets: Array[Button] = []
var _map: Minimap
var _wait := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	_table = Control.new(); _table.custom_minimum_size = Vector2(1500, 824); _table.size = _table.custom_minimum_size; add_child(_table)
	_table.draw.connect(_draw_table)
	resized.connect(_place)
	# left: the map on the table
	var title := UiKit.label("Field HQ", 34, UiKit.CREAM); title.add_theme_font_override(&"font", UiKit.title_font()); title.position = Vector2(48, 26); _table.add_child(title)
	_facts = UiKit.label("", 22, UiKit.CREAM, true); _facts.position = Vector2(262, 34); _facts.size = Vector2(310, 30); _facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _table.add_child(_facts)
	_map = Minimap.new(); _map.paper = true; _map.position = Vector2(50, 84); _map.size = Vector2(516, 516); _map.mouse_default_cursor_shape = Control.CURSOR_ARROW; _table.add_child(_map)
	var note := MetalPanel.make(&"dark", 24, 16); note.riveted = false; note.position = Vector2(42, 616); note.size = Vector2(532, 172); _table.add_child(note)
	var nb := VBoxContainer.new(); nb.add_theme_constant_override(&"separation", 2); note.add_child(nb)
	nb.add_child(UiKit.label("Lt. Commander", 20, UiKit.AMBER, true))
	_status = UiKit.label("", 22); _status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _status.size_flags_vertical = SIZE_EXPAND_FILL; _status.max_lines_visible = 3; _status.vertical_alignment = VERTICAL_ALIGNMENT_TOP; _status.add_theme_constant_override(&"line_spacing", -2); nb.add_child(_status)
	# right: the radio set
	var rig := MetalPanel.make(&"metal", 30, 26); rig.position = Vector2(592, 24); rig.size = Vector2(884, 776); _table.add_child(rig)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 10); rig.add_child(v)
	var row := HBoxContainer.new(); row.add_theme_constant_override(&"separation", 10); v.add_child(row)
	for p in PRESETS:
		var b := UiKit.button(p[0], p[1], _preset.bind(p[2])); b.custom_minimum_size.y = 60; b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override(&"font_size", 24); row.add_child(b); _presets.append(b)
	var x := UiKit.button("Close  [%s]" % Settings.bind_text(&"hq_menu"), &"", close); x.custom_minimum_size = Vector2(130, 60); row.add_child(x)
	Settings.changed.connect(func(k: StringName) -> void: if k == &"binds": x.text = "Close  [%s]" % Settings.bind_text(&"hq_menu"))
	var cols := HBoxContainer.new(); cols.add_theme_constant_override(&"separation", 14); cols.size_flags_vertical = SIZE_EXPAND_FILL; v.add_child(cols)
	var a := _col(cols); var c := _col(cols)
	_section(a, "How to fight", &"stance"); _section(a, "Where to send men", &"lanes"); _section(a, "What the base works on", &"base")
	_section(c, "Which soldiers to train", &"mix")
	var up := _box(c, "Upgrades"); _picker = UpgradePicker.make(true); up.add_child(_picker); up.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	visible = false

func _col(p: Control) -> VBoxContainer:
	var c := VBoxContainer.new(); c.size_flags_horizontal = SIZE_EXPAND_FILL; c.add_theme_constant_override(&"separation", 10); p.add_child(c)
	return c

func _box(p: Control, title: String) -> VBoxContainer:
	var m := MetalPanel.make(&"strip", 14, 8); p.add_child(m)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 4); m.add_child(v)
	v.add_child(UiKit.label(title, 22, UiKit.AMBER, true))
	return v

func _section(p: Control, title: String, kind: StringName) -> void:
	var v := _box(p, title); var b := SliderBank.make(kind, true); v.add_child(b); _banks.append(b)
	if kind != &"stance": v.get_parent().size_flags_vertical = SIZE_EXPAND_FILL

func _place() -> void:
	var k := minf(1.0, minf((size.x - 24) / _table.size.x, (size.y - 24) / _table.size.y))
	_table.pivot_offset = _table.size * 0.5; _table.scale = Vector2(k, k); _table.position = (size - _table.size) * 0.5

func _preset(p: Dictionary) -> void:
	var s := Match.player_side
	Match.issue(s, &"set_stance", {"value": p.stance})
	for k: StringName in [&"troops", &"defense", &"tech"]: Match.issue(s, &"set_priority", {"key": k, "value": p[k]})
	_refresh()

func toggle() -> void:
	if is_open: close()
	else: open()

func open() -> void:
	if is_open: return
	is_open = true; visible = true; _place(); _refresh(); UiKit.sfx(&"radio"); opened.emit(true)
	_presets[1].grab_focus()

func close() -> void:
	if not is_open: return
	is_open = false; UiKit.sfx(&"click"); opened.emit(false)
	if get_viewport().gui_get_focus_owner(): get_viewport().gui_release_focus()

func _process(dt: float) -> void:
	if not visible: return
	_t = move_toward(_t, 1.0 if is_open else 0.0, dt / OPEN_TIME)
	modulate.a = _t; _table.position.y = (size.y - _table.size.y) * 0.5 + (1.0 - _t) * 40.0
	if _t <= 0.0: visible = false; return
	_wait -= dt
	if _wait <= 0.0: _wait = 0.2; _refresh()

func _refresh() -> void:
	for b in _banks: b.refresh()
	_picker.refresh()
	var st := UiKit.state()
	if st == null: return
	_facts.text = "%d supply    %d / %d men" % [roundi(st.supply), Match.living(st.id).size(), Defs.MEN_CAP]
	_status.text = (radio.last_text + "\n" if radio else "") + report(st)
	for i in 3:
		var p: Dictionary = PRESETS[i][2]
		var on: bool = absf(st.stance - p.stance) < 0.02 and absf(st.priorities[&"troops"] - p.troops) < 0.02 and absf(st.priorities[&"defense"] - p.defense) < 0.02
		_presets[i].add_theme_stylebox_override(&"normal", UiKit.box("btn_on" if on else "btn", 14, 18, 8))

## One plain sentence about how the battle stands.
static func report(st: Match.SideState) -> String:
	var mine := Match.points_held(st.id); var theirs := Match.points_held(1 - st.id)
	var s := "We hold %d of %d points, they hold %d." % [mine, Defs.POINTS.size(), theirs]
	if mine + theirs == 0: s = "Nobody holds a point yet."
	if Match.living(st.id).size() < 5: return s + " We need more men."
	if st.supply > 500: return s + " We have supply to spend."
	if mine + theirs == 0: return s + " Our men are moving up."
	if theirs > mine: return s + " We are losing ground."
	return s + " The line is holding."

func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.015, dim))

func _draw_table() -> void:
	var r := Rect2(Vector2.ZERO, _table.size)
	_table.draw_rect(Rect2(10, 14, r.size.x, r.size.y), Color(0, 0, 0, 0.35))
	_table.draw_texture_rect(UiKit.tex("wood"), r.grow(-3), true); _table.draw_style_box(UiKit.box("frame", 28), r)
	_table.draw_rect(Rect2(50 + 7, 84 + 8, 516, 516), Color(0, 0, 0, 0.4))
