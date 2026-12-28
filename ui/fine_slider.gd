class_name FineSlider
extends Control
## Thin slider with a small handle and value ticks. One line, or stacked with the label above.
signal changed(value: float)
signal released(value: float)
var title := ""
var icon: StringName = &""
var value := 0.0
var from := 0.0
var to := 1.0
var step := 0.01
var key_step := 0.05
var stacked := false
var bare := false               ## only track and value
var label_w := 104.0
var value_w := 48.0
var font_size := 18
var ends := ["", ""]            ## small words under both ends, stacked only
var steps := 5                  ## number of ticks
var format := func(x: float) -> String: return "%d%%" % roundi(x * 100.0)
var dragging := false
var _h := 0.0

static func make(p_title: String, p_icon: StringName = &"", p_stacked := false) -> FineSlider:
	var s := FineSlider.new(); s.title = p_title; s.icon = p_icon; s.stacked = p_stacked
	return s
func _ready() -> void:
	focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if custom_minimum_size == Vector2.ZERO: custom_minimum_size = Vector2(160, (64 if ends[0] else 48) if stacked else 32)
	for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: s.connect(func() -> void: set_process(true))
	set_process(false)
func _process(dt: float) -> void:
	var t := 1.0 if dragging or has_focus() or get_viewport().gui_get_hovered_control() == self else 0.0
	_h = move_toward(_h, t, dt / UiKit.FADE); queue_redraw()
	if _h == t: set_process(false)
## Show a value without telling anyone.
func show_value(x: float) -> void:
	if dragging: return
	x = clampf(x, from, to)
	if absf(x - value) > 0.0001: value = x; queue_redraw()
func _track() -> Rect2:
	if stacked: return Rect2(4, 32, size.x - 8, 2)
	var a := 4.0 if bare else label_w
	return Rect2(a, roundf(size.y * 0.5) - 1, size.x - a - value_w - 12, 2)
func _set_user(x: float) -> void:
	x = clampf(snappedf(x, step), from, to)
	if is_equal_approx(x, value): return
	value = x; queue_redraw(); changed.emit(value)
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			dragging = true
			if focus_mode != Control.FOCUS_NONE: grab_focus()
			_at(e.position.x)
		elif dragging: dragging = false; released.emit(value); set_process(true)
		accept_event()
	elif e is InputEventMouseMotion and dragging: _at(e.position.x); accept_event()
	else:
		var d := 0.0
		if e.is_action_pressed(&"ui_left", true): d = -1.0
		elif e.is_action_pressed(&"ui_right", true): d = 1.0
		if d != 0.0: _set_user(value + d * maxf(key_step, step)); released.emit(value); accept_event()
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and dragging and not is_visible_in_tree(): dragging = false; released.emit(value)
func _at(x: float) -> void:
	var g := _track()
	_set_user(lerpf(from, to, clampf((x - g.position.x) / g.size.x, 0, 1)))
func _draw() -> void:
	var g := _track(); var t := inverse_lerp(from, to, value); var y := 12.0 if stacked else size.y * 0.5
	var ink := UiKit.CREAM.lerp(Color.WHITE, _h)
	if has_focus(): UiKit.ticks(self, Rect2(Vector2(-6, 0), size + Vector2(12, 0)), UiKit.BRASS, 6)
	if not bare:
		var x := 0.0
		if icon != &"": UiKit.draw_icon(self, icon, Vector2(9, y), 20, UiKit.DIM.lerp(UiKit.CREAM, _h)); x = 28.0
		UiKit.text(self, title, x, y, font_size, ink)
	var word: String = format.call(value)
	if word.is_empty() == false and (word[0].is_valid_int()): UiKit.number(self, word, size.x, y, font_size, ink, 2)
	else: UiKit.text(self, word, size.x, y, font_size, ink, 2)
	draw_rect(g, Color(UiKit.CREAM, 0.15)); draw_rect(Rect2(g.position, Vector2(g.size.x * t, g.size.y)), UiKit.BRASS)
	for i in steps: UiKit.vline(self, g.position.x + (g.size.x - UiKit.hair) * i / float(steps - 1), g.end.y + 5, 4, Color(UiKit.CREAM, 0.30))
	var c := Vector2(roundf(g.position.x + g.size.x * t), g.get_center().y); var hs := Vector2(4, 14 + 2 * _h)
	draw_rect(Rect2(c - hs * 0.5 - Vector2(2, 2), hs + Vector2(4, 4)), Color(0.03, 0.036, 0.026, 0.9)); draw_rect(Rect2(c - hs * 0.5, hs), ink)
	if ends[0]: UiKit.text(self, ends[0], 4, 54, 16, UiKit.DIM); UiKit.text(self, ends[1], size.x - 4, 54, 16, UiKit.DIM, 2)
