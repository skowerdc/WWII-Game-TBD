class_name PointBar
extends Control
## Match clock with the five points as small letters. Redraws five times a second.
var backing := 0.5            ## darkness behind it; the soldier view has its own
var _wait := 0.0
func _ready() -> void:
	custom_minimum_size = Vector2(240, 56); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0 and is_visible_in_tree(): _wait = 0.2; queue_redraw()
func _draw() -> void:
	var mid := size.x * 0.5; UiKit.shade(self, Rect2(mid - 210, -46, 420, 140), backing)
	UiKit.number(self, UiKit.clock(Match.time_left), mid, 14, 22, UiKit.BAD if Match.time_left < 120 else UiKit.CREAM, 1, 500, true)
	# points in the order you meet them on the way to the enemy
	var ids := [0, 3, 2, 1, 4]
	if Match.player_side == Defs.DE: ids.reverse()
	for i in 5:
		var id: int = ids[i]; var who := Minimap.point_owner(id); var pr := Minimap.point_progress(id); var x := mid + (i - 2) * 40.0
		UiKit.text(self, String(Defs.POINTS[id].name)[0], x, 39, 18, UiKit.side_color(who) if who >= 0 else UiKit.CREAM, 1, 600, true)
		draw_rect(Rect2(x - 13, 51, 26, 4), Color(0, 0, 0, 0.35)); draw_rect(Rect2(x - 12, 52, 24, 2), Color(UiKit.CREAM, 0.28))
		if absf(pr) > 0.02: draw_rect(Rect2(x - 12, 52, 24 * clampf(absf(pr), 0, 1), 2), UiKit.side_color(0 if pr < 0 else 1))
