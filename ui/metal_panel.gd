class_name MetalPanel
extends MarginContainer
## A container drawn as a steel plate, a dark inset screen or a bare tinted strip.
var kind: StringName
var riveted := true
static func make(k: StringName = &"metal", pad := 24, pad_y := -1) -> MetalPanel:
	var p := MetalPanel.new()
	p.kind = k
	p.add_theme_constant_override(&"margin_left", pad); p.add_theme_constant_override(&"margin_right", pad)
	if pad_y < 0: pad_y = pad
	p.add_theme_constant_override(&"margin_top", pad_y); p.add_theme_constant_override(&"margin_bottom", pad_y)
	return p
func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	match kind:
		&"metal": UiKit.metal(self, r, false, true, riveted)
		&"dark": UiKit.metal(self, r, true, true, riveted)
		&"inset": UiKit.inset(self, r)
		&"wood":
			draw_texture_rect(UiKit.tex("wood"), r.grow(-3), true, Color(0.85, 0.85, 0.85))
			draw_style_box(UiKit.box("frame", 28), r)
		&"strip": draw_rect(r, Color(0.05, 0.06, 0.04, 0.62))
