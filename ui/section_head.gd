class_name SectionHead
extends Control
## Small caps heading with a hairline to the right edge.
var caption := ""
var note := ""
static func make(s: String, h := 24.0) -> SectionHead:
	var c := SectionHead.new(); c.caption = s; c.custom_minimum_size.y = h; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
func say(s: String) -> void:
	if s != note: note = s; queue_redraw()
func _draw() -> void:
	var y := size.y * 0.5; var w := UiKit.caps(self, caption, 0, y); var e := size.x
	if note: e -= UiKit.text(self, note, size.x, y, 16, UiKit.DIM, 2) + 12
	if e > w + 16: UiKit.hline(self, w + 12, roundf(y), e - w - 12)
