class_name UnitPanel
extends Control
## Bottom left in command view: the selected soldiers and the four orders. A short tip while nobody is selected.
var cv: CommandView
var _btns: HBoxContainer
var _attack: UiButton
var _counts := {}
func _ready() -> void:
	custom_minimum_size = Vector2(664, 120); size = custom_minimum_size; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_btns = HBoxContainer.new(); _btns.position = Vector2(12, 72); _btns.size = Vector2(640, 36); add_child(_btns)
	_attack = _add("Attack to", &"attack", &"cmd_attack", "A", func() -> void: cv.arm_attack())
	_add("Hold", &"hold", &"cmd_hold", "H", func() -> void: cv.order(&"hold")); _add("Back to lane", &"auto", &"cmd_auto", "G", func() -> void: cv.order(&"auto"))
	_add("Take control", &"control", &"drop_in", "F", func() -> void: cv.take_control())
	Settings.changed.connect(func(k: StringName) -> void: if k == &"binds": _keys())
func bind(c: CommandView) -> void:
	cv = c; cv.selection_changed.connect(_update)
	cv.armed_changed.connect(func(on: bool) -> void: _attack.set_pressed_no_signal(on); _attack.queue_redraw())
	_update()
func _add(s: String, ic: StringName, action: StringName, normal: String, cb: Callable) -> UiButton:
	var b := UiButton.make(s, cb, &"box", ic, UiKit.key(action, normal)); b.set_meta(&"key", [action, normal]); b.focus_mode = Control.FOCUS_NONE; b.fs = 17; b.custom_minimum_size.y = 36
	b.size_flags_horizontal = SIZE_EXPAND_FILL; b.toggle_mode = action == &"cmd_attack"; _btns.add_child(b)
	return b
func _keys() -> void:
	for b: UiButton in _btns.get_children(): var k: Array = b.get_meta(&"key"); b.hint = UiKit.key(k[0], k[1]); b.queue_redraw()
	queue_redraw()
func _update() -> void:
	_counts.clear()
	if cv: for u in cv.selected: if is_instance_valid(u): _counts[u.role] = _counts.get(u.role, 0) + 1
	var on := not _counts.is_empty()
	_btns.visible = on; mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE; queue_redraw()
func _draw() -> void:
	if _counts.is_empty():
		if cv == null or not cv.ordered_once:
			UiKit.shade(self, Rect2(-80, 56, 640, 110), 0.55); UiKit.text(self, "Right click a flag to push it with the nearest men.  Drag to select.  %s takes control." % UiKit.key(&"drop_in", "F"), 12, 104, 18, UiKit.CREAM, 0, 500, true)
		return
	UiKit.panel(self, Rect2(Vector2.ZERO, size)); var x := 12.0; var n := 0
	for role in Defs.ROLES:
		if not _counts.has(role): continue
		n += _counts[role]; var p := Rect2(x, 12, 48, 48)
		draw_rect(p, Color(UiKit.CREAM, 0.06)); UiKit.picture(self, UiKit.portrait(Match.player_side, role), p); UiKit.frame(self, p)
		UiKit.number(self, str(_counts[role]), x + 56, 25, 20); x += 56 + maxf(16, UiKit.text(self, Defs.ROLE_NAME[role].replace(" gunner", ""), x + 56, 47, 16, UiKit.DIM)) + 14
	UiKit.caps(self, "%d selected" % n, size.x - 14, 25, UiKit.DIM, 2)
