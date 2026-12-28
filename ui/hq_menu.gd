class_name HqMenu
extends Control
## Field HQ: a map table and a radio set, over the live fight. Tab opens and closes it.
const OPEN_TIME := 0.12
const MAP := Rect2(56, 56, 624, 624)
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
var _presets: Array[UiButton] = []
var _map: Minimap
var _wait := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	_table = Control.new(); _table.custom_minimum_size = Vector2(1504, 832); _table.size = _table.custom_minimum_size; add_child(_table)
	_table.draw.connect(_draw_table); resized.connect(_place)
	_map = Minimap.new(); _map.paper = true; _map.position = MAP.position; _map.size = MAP.size; _map.mouse_default_cursor_shape = Control.CURSOR_ARROW; _table.add_child(_map)
	_status = UiKit.label("", 18); _status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _status.position = Vector2(120, 746); _status.size = Vector2(556, 70); _status.max_lines_visible = 3
	_status.add_theme_constant_override(&"line_spacing", -2); _table.add_child(_status)
	var v := VBoxContainer.new(); v.position = Vector2(760, 24); v.size = Vector2(712, 784); v.add_theme_constant_override(&"separation", 16); _table.add_child(v)
	var head := HBoxContainer.new(); v.add_child(head)
	var t := UiKit.title("Field headquarters", 36); t.size_flags_horizontal = SIZE_EXPAND_FILL; head.add_child(t)
	_facts = UiKit.label("", 18, UiKit.DIM); _facts.size_flags_vertical = SIZE_SHRINK_CENTER; head.add_child(_facts)
	var row := HBoxContainer.new(); v.add_child(row)
	for p in PRESETS:
		var b := UiButton.make(p[0], _preset.bind(p[2]), &"box", p[1]); b.toggle_mode = true; b.custom_minimum_size.y = 48; b.fs = 20; b.size_flags_horizontal = SIZE_EXPAND_FILL; row.add_child(b); _presets.append(b)
	var x := UiButton.make("Close", close, &"box", &"", UiKit.key(&"hq_menu")); x.custom_minimum_size = Vector2(128, 48); row.add_child(x)
	Settings.changed.connect(func(k: StringName) -> void: if k == &"binds": x.hint = UiKit.key(&"hq_menu"); x.queue_redraw())
	var cols := HBoxContainer.new(); cols.add_theme_constant_override(&"separation", 40); cols.size_flags_vertical = SIZE_EXPAND_FILL; v.add_child(cols)
	var a := _col(cols); var c := _col(cols)
	_section(a, "How to fight", &"stance"); _section(a, "Send men to", &"lanes"); _section(a, "The base works on", &"base"); _section(a, "Soldiers to train", &"mix")
	c.add_child(SectionHead.make("Buildings", 24)); _picker = UpgradePicker.new(); _picker.columns = 2; _picker.size_flags_vertical = SIZE_EXPAND_FILL; c.add_child(_picker)
	visible = false

func _col(p: Control) -> VBoxContainer:
	var c := VBoxContainer.new(); c.size_flags_horizontal = SIZE_EXPAND_FILL; c.add_theme_constant_override(&"separation", 8); p.add_child(c)
	return c

func _section(p: Control, caption: String, kind: StringName) -> void:
	p.add_child(SectionHead.make(caption, 24)); var b := SliderBank.make(kind, true); p.add_child(b); _banks.append(b)
	if kind != &"mix": var g := Control.new(); g.custom_minimum_size.y = 4; p.add_child(g)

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
	modulate.a = _t; _table.position.y = (size.y - _table.size.y) * 0.5 + (1.0 - _t) * 16.0
	if _t <= 0.0: visible = false; return
	_wait -= dt
	if _wait <= 0.0: _wait = 0.2; _refresh()

func _refresh() -> void:
	for b in _banks: b.refresh()
	_picker.refresh()
	var st := UiKit.state()
	if st == null: return
	_facts.text = "%d supply     %d of %d men" % [roundi(st.supply), Match.living(st.id).size(), Defs.MEN_CAP]
	_status.text = (radio.last_text + "\n" if radio else "") + report(st)
	for i in 3:
		var p: Dictionary = PRESETS[i][2]
		var on: bool = absf(st.stance - p.stance) < 0.02 and absf(st.priorities[&"troops"] - p.troops) < 0.02 and absf(st.priorities[&"defense"] - p.defense) < 0.02
		_presets[i].set_pressed_no_signal(on); _presets[i].queue_redraw()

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
	var t := _table; var r := Rect2(Vector2.ZERO, t.size)
	UiKit.panel(t, r, UiKit.DEEP); UiKit.vline(t, 728, 24, r.size.y - 48)
	# the sheet: white margin, soft shadow, grid letters, title block
	var s := MAP.grow(32); s.size.y += 6
	UiKit.shade(t, Rect2(s.position - Vector2(70, 50), s.size + Vector2(140, 130)), 0.8)
	t.draw_rect(s, Color("cfc5a6")); t.draw_texture_rect(UiKit.tex("paper"), s, false, Color(1, 1, 1, 0.35)); UiKit.frame(t, s, Color(0, 0, 0, 0.35)); UiKit.frame(t, MAP.grow(3), Color(UiKit.INK, 0.9)); UiKit.frame(t, MAP.grow(1), UiKit.INK)
	for i in 5:
		var m := MAP.size.x * (i + 0.5) / 5.0
		for side in 2:
			UiKit.text(t, "ABCDE"[i], MAP.position.x + m, MAP.position.y - 17, 16, UiKit.INK, 1) if side == 0 else 0.0; UiKit.text(t, str(i + 1), MAP.position.x - 17 if side == 0 else MAP.end.x + 17, MAP.position.y + m, 16, UiKit.INK, 1)
	var f := UiKit.serif(); t.draw_string(f, Vector2(MAP.position.x, MAP.end.y + 31), "Sheet 7, Normandy", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.INK)
	var bx := MAP.end.x - 125.0; var by := MAP.end.y + 27                                  # 100 m scale bar
	for i in 4: t.draw_rect(Rect2(bx + i * 31.2, by, 31.2, 4), UiKit.INK if i % 2 == 0 else Color("efe6cc")); UiKit.frame(t, Rect2(bx + i * 31.2, by, 31.2, 4), UiKit.INK)
	UiKit.text(t, "100 m", bx - 8, by + 1, 16, UiKit.INK, 2)
	# the Lt. below the map
	var p := Rect2(24, 744, 72, 72); t.draw_rect(p, Color(UiKit.CREAM, 0.06)); UiKit.picture(t, UiKit.portrait(Match.player_side, &"rifleman"), p); UiKit.frame(t, p)
	UiKit.caps(t, "Lt. Commander", 120, 734, UiKit.BRASS)
