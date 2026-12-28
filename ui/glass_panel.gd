class_name GlassPanel
extends MarginContainer
## Container on dark glass. Kinds: &"glass", &"deep" (more solid), &"bare" (nothing drawn).
var kind: StringName
static func make(k: StringName = &"glass", pad := 24, pad_y := -1) -> GlassPanel:
	var p := GlassPanel.new(); p.kind = k
	if pad_y < 0: pad_y = pad
	p.add_theme_constant_override(&"margin_left", pad); p.add_theme_constant_override(&"margin_right", pad)
	p.add_theme_constant_override(&"margin_top", pad_y); p.add_theme_constant_override(&"margin_bottom", pad_y)
	return p
func _draw() -> void:
	if kind != &"bare": UiKit.panel(self, Rect2(Vector2.ZERO, size), UiKit.DEEP if kind == &"deep" else UiKit.GLASS)
