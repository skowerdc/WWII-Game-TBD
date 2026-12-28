class_name PointBar
extends Control
## Match clock and the five points, top centre. Redraws five times a second.
var _wait := 0.0
func _ready() -> void:
	custom_minimum_size = Vector2(700, 62); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0 and is_visible_in_tree(): _wait = 0.2; queue_redraw()
func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UiKit.metal(self, r, true, false); draw_style_box(UiKit.box("frame_thin", 16), r)
	var mid := size.x * 0.5
	var box := Rect2(mid - 52, 9, 104, size.y - 18)
	UiKit.inset(self, box)
	UiKit.text(self, UiKit.clock(Match.time_left), mid, size.y * 0.5, 28, UiKit.BAD if Match.time_left < 120 else UiKit.AMBER, 1, true)
	for s in 2:
		var x := 32.0 if s == Match.player_side else size.x - 32.0
		draw_rect(Rect2(x - 19, 12, 38, size.y - 24), UiKit.side_color(s).darkened(0.35)); UiKit.emblem(self, s, Vector2(x, size.y * 0.5), 30)
	# points in the order a player meets them on the way to the enemy
	var ids := [0, 3, 2, 1, 4]
	if Match.player_side == Defs.DE: ids.reverse()
	var pos := [96.0, 164.0, 232.0, size.x - 232.0, size.x - 164.0]
	for i in 5:
		var id: int = ids[i]; var who := Minimap.point_owner(id); var pr := Minimap.point_progress(id); var c := Vector2(pos[i], size.y * 0.5)
		draw_circle(c, 21, Color(0.03, 0.04, 0.03), true, -1, true)
		draw_circle(c, 17, UiKit.side_color(who).darkened(0.12), true, -1, true)
		UiKit.text(self, String(Defs.POINTS[id].name)[0], c.x, c.y, 24, Color(0.06, 0.06, 0.05), 1, true)
		if (who == 0 and pr > -0.98) or (who == 1 and pr < 0.98) or (who == -1 and absf(pr) > 0.02):
			draw_arc(c, 23, -PI / 2, -PI / 2 + TAU * clampf(absf(pr), 0.04, 1), 32, UiKit.side_color(0 if pr < 0 else 1), 4, true)
