class_name CommandOverlay
extends Control
## 2D layer over the command view: health bars, order markers, drag box, attack cursor.
const KIND_COLOR := {&"move": Color("a8f070"), &"attack_move": Color("ff5a36"), &"hold": Color("ffb347"), &"auto": Color("7fb2dc")}
var cv: CommandView
var _marks: Array = []       ## [kind, world pos, time left]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func mark(kind: StringName, pos: Vector3) -> void:
	if pos != Vector3.INF: _marks.append([kind, pos, 0.9])

func _process(dt: float) -> void:
	for m in _marks: m[2] -= dt
	while _marks and _marks[0][2] <= 0.0: _marks.pop_front()

func _draw() -> void:
	if cv == null: return
	var cam := cv.camera
	for u in cv.selected:
		if is_instance_valid(u): _order_line(u, cam)
	for m in _marks: _mark(cam.unproject_position(m[1]), KIND_COLOR[m[0]], m[2] / 0.9)
	var scr := Rect2(Vector2(-40, -40), size + Vector2(80, 80))
	for u in Match.soldiers:
		if not is_instance_valid(u) or not u.alive: continue
		if u.side != Match.player_side and not Minimap.seen(u): continue
		var p := cv.screen_pos(u, 2.15)
		if scr.has_point(p): _bar(u, p)
	for t in Match.trucks:
		if is_instance_valid(t) and t.alive and t.hp < t.max_hp:
			var p := cv.screen_pos(t, 3.4).round(); var f: float = clampf(t.hp / t.max_hp, 0, 1)
			draw_rect(Rect2(p - Vector2(26, 4), Vector2(52, 8)), Color(0.03, 0.03, 0.02, 0.85)); draw_rect(Rect2(p - Vector2(24, 2), Vector2(48 * f, 4)), UiKit.AMBER if t.side == Match.player_side else UiKit.side_color(t.side))
	if cv._boxing:
		var r := Rect2(cv._drag_from, Vector2.ZERO).expand(cv._drag_now)
		draw_rect(r, Color(0.72, 1, 0.48, 0.1)); draw_rect(r, Color(0, 0, 0, 0.5), false, 4.0); draw_rect(r, Color("b8ff7a"), false, 2.0)
	if cv.armed:
		var m := get_local_mouse_position()
		UiKit.draw_icon(self, &"sniper", m, 46, Color(0, 0, 0, 0.6)); UiKit.draw_icon(self, &"sniper", m, 42, KIND_COLOR[&"attack_move"])

func _bar(u: Object, p: Vector2) -> void:
	var sel: bool = u in cv.selected; var hot: bool = sel or u == cv.hovered
	var f := clampf(u.hp / u.max_hp, 0.0, 1.0); var n := 8; var pip := 5.0 if hot else 4.0; var h := 7.0 if hot else 4.0
	var w := n * pip + 3
	p = p.round() - Vector2(w * 0.5, h)
	draw_rect(Rect2(p, Vector2(w, h + 2)), Color(0.03, 0.03, 0.02, 0.85))
	var c := (UiKit.GOOD if f > 0.6 else (UiKit.AMBER if f > 0.3 else UiKit.BAD)) if u.side == Match.player_side else UiKit.side_color(u.side)
	for i in maxi(1, ceili(f * n)): draw_rect(Rect2(p.x + 2 + i * pip, p.y + 1, pip - 1, h), c)
	if hot:
		UiKit.draw_icon(self, u.role, p + Vector2(w * 0.5, -14), 22, Color.BLACK); UiKit.draw_icon(self, u.role, p + Vector2(w * 0.5, -15), 20, Color.WHITE)
	var g := cv.group_of(u) if u.side == Match.player_side else 0
	if g: UiKit.text(self, str(g), p.x + w + 9, p.y + h * 0.5, 18, UiKit.CREAM, 1, true, true)
	if u == cv.hovered and not sel: UiKit.text(self, Defs.ROLE_NAME[u.role], p.x + w * 0.5, p.y - 38, 19, Color.WHITE, 1, true, true)

func _order_line(u: Object, cam: Camera3D) -> void:
	var o: Dictionary = u.order
	if not o.kind in [&"move", &"attack_move"]: return
	var to: Vector3 = o.pos
	if is_instance_valid(o.target) and o.target is Node3D: to = o.target.global_position
	if cam.is_position_behind(to): return
	var a := cv.screen_pos(u, 0.1); var b := cam.unproject_position(to); var c: Color = KIND_COLOR[o.kind]
	if a.distance_to(b) < 14.0: return
	draw_line(a, b, Color(0, 0, 0, 0.28), 4.0); draw_dashed_line(a, b, Color(c, 0.85), 2.0, 9.0); draw_circle(b, 6.0, Color(0, 0, 0, 0.6)); draw_circle(b, 4.0, c)

func _mark(p: Vector2, c: Color, t: float) -> void:
	var r := 12.0 + 26.0 * t * t; c.a = minf(1.0, t * 2.5)
	draw_set_transform(p, 0, Vector2(1, 0.76))
	draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(0, 0, 0, c.a * 0.5), 6.0, true); draw_arc(Vector2.ZERO, r, 0, TAU, 32, c, 3.0, true)
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0 + PI / 4)
		draw_colored_polygon(PackedVector2Array([d * (r - 9), d * (r + 5) + d.orthogonal() * 7, d * (r + 5) - d.orthogonal() * 7]), c)
	draw_set_transform(Vector2.ZERO)
