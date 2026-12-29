class_name UiButton
extends Button
## Flat button that draws itself. Kinds: &"box" hairline box, &"menu" large plain line of text, &"tab" small caps with a rule below.
var kind: StringName = &"box"
var caption := ""
var pic: StringName = &""
var hint := ""                 ## key shown at the right end
var fs := 18
var left := false
var _h := 0.0

static func make(p_caption: String, cb: Callable, p_kind: StringName = &"box", p_pic: StringName = &"", p_hint := "") -> UiButton:
	var b := UiButton.new()
	b.caption = p_caption; b.kind = p_kind; b.pic = p_pic; b.hint = p_hint
	b.custom_minimum_size = Vector2(0, 40 if p_kind == &"box" else (56 if p_kind == &"menu" else 32))
	if p_kind == &"menu": b.fs = 28
	b.pressed.connect(func() -> void: UiKit.sfx(&"click"))
	if cb.is_valid(): b.pressed.connect(cb)
	return b

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]: s.connect(_wake)
	toggled.connect(func(_o: bool) -> void: _wake()); set_process(false)
func _wake() -> void: set_process(true); queue_redraw()
func say(s: String) -> void:
	if s != caption: caption = s; queue_redraw()

func _process(dt: float) -> void:
	var to := 1.0 if is_hovered() or (has_focus() and kind == &"menu") else 0.0
	_h = move_toward(_h, to, dt / UiKit.FADE); queue_redraw()
	if _h == to: set_process(false)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size); var y := size.y * 0.5; var on := button_pressed; var col := UiKit.CREAM
	if kind == &"menu":
		col = UiKit.CREAM.lerp(Color.WHITE, _h) if not disabled else UiKit.DIM
		if _h > 0.0: draw_rect(Rect2(0, y - 11, 2, 22), Color(UiKit.BRASS, _h))
		UiKit.text(self, caption, 4 + 14 * _h, y, fs, Color(col, 0.78 + 0.22 * _h), 0, 500, true)
		return
	if kind == &"war":        # the one big red button
		draw_colored_polygon(PackedVector2Array([Vector2(0, 5), Vector2(size.x, 0), Vector2(size.x - 9, size.y - 4), Vector2(7, size.y)]), Color("e0221a").lerp(Color("ff4a26"), _h)); if has_focus() or _h > 0.0: draw_polyline(PackedVector2Array([Vector2(0, 5), Vector2(size.x, 0), Vector2(size.x - 9, size.y - 4), Vector2(7, size.y), Vector2(0, 5)]), Color("ffd21e"), 3.0, true)
		UiKit.text(self, caption.to_upper(), size.x * .5, y, fs, Color("fff3d2"), 1, 500, true, UiKit.comic()); return
	if kind == &"tab":
		var c := UiKit.CREAM if on else UiKit.DIM.lerp(UiKit.CREAM, _h)
		if left:
			if on: draw_rect(Rect2(0, 6, 2, size.y - 12), UiKit.BRASS)
			UiKit.caps(self, caption, 16, y, c)
		else:
			UiKit.caps(self, caption, size.x * 0.5, y - 1, c, 1); UiKit.hline(self, 0, size.y - UiKit.hair, size.x)
			if on: draw_rect(Rect2(0, size.y - 2, size.x, 2), UiKit.BRASS)
		if has_focus(): UiKit.frame(self, r, UiKit.BRASS)
		return
	var down := is_pressed() or on
	draw_rect(r, Color(UiKit.BRASS, 0.17) if down else Color(UiKit.CREAM, 0.035 + 0.06 * _h))
	UiKit.frame(self, r, Color(UiKit.BRASS, 0.75) if down or has_focus() else UiKit.LINE.lerp(UiKit.LINE_HI, _h))
	if has_focus(): UiKit.ticks(self, r.grow(3), UiKit.BRASS, 6)
	col = Color(UiKit.DIM, 0.5) if disabled else (Color("efe2bd") if down else UiKit.CREAM)
	var f := UiKit.font(500); var tw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if caption else 0.0
	var iw := 28.0 if pic != &"" and caption else 0.0; var hw := UiKit.font(500).get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 10.0 if hint else 0.0
	var x := 14.0 if left else (size.x - tw - iw - hw) * 0.5
	if pic != &"":
		if caption: UiKit.draw_icon(self, pic, Vector2(x + 10, y), 22, col)
		else: UiKit.draw_icon(self, pic, Vector2(size.x * 0.5, y), 24, col)
	UiKit.text(self, caption, x + iw, y, fs, col)
	if hint: UiKit.text(self, hint, size.x - 14 if left else x + iw + tw + hw, y, 16, UiKit.DIM, 2)
