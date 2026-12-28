class_name MetalSlider
extends Control
## Chunky fader. One line (label, groove, value) or stacked (label above the groove).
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
var label_w := 118.0
var value_w := 58.0
var font_size := 19
var ends := ["", ""]            ## small words under both ends, stacked only
var steps := 0                  ## number of notches with a tick each, 0 = smooth
var format := func(x: float) -> String: return "%d%%" % roundi(x * 100.0)
var dragging := false
var _hover := false

static func make(p_title: String, p_icon: StringName = &"", big := false) -> MetalSlider:
	var s := MetalSlider.new()
	s.title = p_title; s.icon = p_icon; s.stacked = big
	return s

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if custom_minimum_size == Vector2.ZERO: custom_minimum_size = Vector2(200, (82 if ends[0] else 62) if stacked else 36)
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())
	focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)

## Show a value without telling anyone.
func show_value(x: float) -> void:
	if dragging: return
	x = clampf(x, from, to)
	if absf(x - value) > 0.0001: value = x; queue_redraw()

func _groove() -> Rect2:
	if stacked: return Rect2(18, font_size + 20, size.x - 36, 20)
	return Rect2(label_w + 14, size.y * 0.5 - 9, size.x - label_w - value_w - 28, 18)

func _set_user(x: float) -> void:
	x = clampf(snappedf(x, step), from, to)
	if is_equal_approx(x, value): return
	value = x; queue_redraw(); changed.emit(value)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: dragging = true; _focus_me(); _at(e.position.x)
		elif dragging: dragging = false; released.emit(value); queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion and dragging: _at(e.position.x); accept_event()
	else:
		var d := 0.0
		if e.is_action_pressed(&"ui_left", true): d = -1.0
		elif e.is_action_pressed(&"ui_right", true): d = 1.0
		if d != 0.0: _set_user(value + d * maxf(key_step, step)); released.emit(value); accept_event()

func _focus_me() -> void:
	if focus_mode != Control.FOCUS_NONE: grab_focus()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and dragging and not is_visible_in_tree(): dragging = false; released.emit(value)

func _at(x: float) -> void:
	var g := _groove()
	_set_user(lerpf(from, to, clampf((x - g.position.x) / g.size.x, 0, 1)))

func _draw() -> void:
	var g := _groove(); var t := inverse_lerp(from, to, value)
	var hot := _hover or dragging or has_focus()
	var y := size.y * 0.5 if not stacked else font_size * 0.5 + 4.0
	var x := 6.0
	if has_focus(): draw_rect(Rect2(1, 1, size.x - 2, size.y - 2), Color(UiKit.AMBER, 0.75), false, 2.0)
	if icon != &"": UiKit.draw_icon(self, icon, Vector2(x + 12, y), 24, UiKit.CREAM); x += 32
	UiKit.text(self, title, x, y, font_size, Color.WHITE if hot else UiKit.CREAM, 0, stacked)
	UiKit.text(self, format.call(value), size.x - (12 if stacked else 6), y, font_size, UiKit.AMBER, 2, true)
	draw_style_box(UiKit.box("groove", 9), g)
	var fill := Rect2(g.position + Vector2(4, 5), Vector2(maxf(0, (g.size.x - 8) * t), g.size.y - 10))
	draw_rect(fill, Color(UiKit.AMBER, 0.85)); draw_rect(Rect2(fill.position, Vector2(fill.size.x, 2)), Color(1, 0.93, 0.7, 0.8))
	var n := steps - 1 if steps > 1 else 4
	for i in n + 1:
		var tx := g.position.x + g.size.x * i / float(n)
		draw_rect(Rect2(tx - 1, g.end.y + 2, 2, 5), Color(0.05, 0.05, 0.03, 0.8))
	var h := Vector2(26, 38) if stacked else Vector2(20, 30)
	var c := Vector2(g.position.x + g.size.x * t, g.get_center().y)
	draw_rect(Rect2(c - h * 0.5 + Vector2(3, 4), h), Color(0, 0, 0, 0.35))
	draw_texture_rect(UiKit.tex("handle_hot" if hot else "handle"), Rect2(c - h * 0.5, h), false)
	if ends[0]:
		UiKit.text(self, ends[0], 12, size.y - 12, 18, UiKit.DIM); UiKit.text(self, ends[1], size.x - 12, size.y - 12, 18, UiKit.DIM, 2)
