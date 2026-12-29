class_name KeyCap
extends Control
## A drawn keyboard key, or a mouse with one button lit. "LMB", "RMB", "MMB", "Drag" and "Wheel" draw the mouse.
var text := ""
const H := 34.0
static func make(s: String) -> KeyCap:
	var k := KeyCap.new(); k.text = {"Left mouse": "LMB", "Right mouse": "RMB", "Middle mouse": "MMB"}.get(s, s); k.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.size_flags_vertical = SIZE_SHRINK_CENTER
	k.custom_minimum_size = Vector2(maxf(H, UiKit.font(600).get_string_size(k.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 20) if not k._mouse() else 28.0, H); return k
func _mouse() -> bool: return text in ["LMB", "RMB", "MMB", "Drag", "Wheel"]
func _draw() -> void:
	var paper := Color("e2d6b4")
	if not _mouse():
		var b := StyleBoxFlat.new(); b.bg_color = Color("8d8263"); b.set_corner_radius_all(6); draw_style_box(b, Rect2(0, 2, size.x, H - 2))
		var t := StyleBoxFlat.new(); t.bg_color = paper; t.set_corner_radius_all(5); t.border_color = Color("fbf3da"); t.border_width_top = 1; draw_style_box(t, Rect2(1, 0, size.x - 2, H - 6)); UiKit.text(self, text, size.x * .5, (H - 6) * .5, 18, UiKit.INK, 1, 600); return
	var body := StyleBoxFlat.new(); body.bg_color = paper; body.set_corner_radius_all(12); draw_style_box(body, Rect2(2, 0, 24, H)); var red := Color("a32a1a")
	var lit := StyleBoxFlat.new(); lit.bg_color = red
	if text in ["LMB", "Drag"]: lit.corner_radius_top_left = 12; draw_style_box(lit, Rect2(2, 0, 12, 14))
	elif text == "RMB": lit.corner_radius_top_right = 12; draw_style_box(lit, Rect2(14, 0, 12, 14))
	draw_line(Vector2(2, 14), Vector2(26, 14), UiKit.INK, 1.2); draw_line(Vector2(14, 0), Vector2(14, 14), UiKit.INK, 1.2)
	var w := StyleBoxFlat.new(); w.bg_color = red if text in ["MMB", "Wheel"] else UiKit.INK; w.set_corner_radius_all(2); draw_style_box(w, Rect2(12, 4, 4, 8))
