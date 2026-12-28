class_name UnitPanel
extends Control
## Bottom left in command view: who is selected and the four orders. Shows a short tip when nobody is.
var cv: CommandView
var _btns: HBoxContainer
var _tip: Label
var _attack: Button
var _counts := {}

func _ready() -> void:
	custom_minimum_size = Vector2(752, 104); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_btns = HBoxContainer.new(); _btns.position = Vector2(14, 48); _btns.size = Vector2(724, 44); add_child(_btns)
	_attack = _add("Attack to  [A]", &"attack", func() -> void: cv.arm_attack())
	_add("Hold  [H]", &"hold", func() -> void: cv.order(&"hold"))
	_add("Back to lane  [G]", &"auto", func() -> void: cv.order(&"auto"))
	_add("Take control  [%s]" % Settings.bind_text(&"drop_in"), &"control", func() -> void: cv.take_control())
	_tip = UiKit.label("Drag a box around soldiers to select them.  %s takes control of one." % Settings.bind_text(&"drop_in"), 20)
	_tip.position = Vector2(16, 68); _tip.add_theme_constant_override(&"outline_size", 6); _tip.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6)); add_child(_tip)

func bind(c: CommandView) -> void:
	cv = c; cv.selection_changed.connect(_update)
	cv.armed_changed.connect(func(on: bool) -> void: _attack.add_theme_stylebox_override(&"normal", UiKit.box("btn_on" if on else "btn", 14, 18, 8)))
	_update()

func _add(s: String, ic: StringName, cb: Callable) -> Button:
	var b := UiKit.button(s, ic, cb); b.focus_mode = Control.FOCUS_NONE; b.size_flags_horizontal = SIZE_EXPAND_FILL; b.add_theme_font_size_override(&"font_size", 19)
	b.add_theme_constant_override(&"icon_max_width", 24); b.add_theme_constant_override(&"h_separation", 6); b.custom_minimum_size.y = 44; _btns.add_child(b)
	return b

func _update() -> void:
	_counts.clear()
	if cv:
		for u in cv.selected: if is_instance_valid(u): _counts[u.role] = _counts.get(u.role, 0) + 1
	var on := not _counts.is_empty()
	_btns.visible = on; _tip.visible = not on and (cv == null or not cv.ordered_once); mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	if _counts.is_empty(): return
	var r := Rect2(Vector2.ZERO, size); UiKit.metal(self, r, true, false); draw_style_box(UiKit.box("frame_thin", 16), r)
	var x := 34.0; var n := 0
	for role in Defs.ROLES:
		if not _counts.has(role): continue
		n += _counts[role]
		UiKit.draw_icon(self, role, Vector2(x, 28), 28, UiKit.side_color(Match.player_side)); x += 20
		x += UiKit.text(self, "%d %s" % [_counts[role], Defs.ROLE_NAME[role].replace(" gunner", "")], x, 28, 20, UiKit.CREAM, 0, true) + 34
	UiKit.text(self, "%d selected" % n, size.x - 20, 28, 20, UiKit.AMBER, 2, true)
