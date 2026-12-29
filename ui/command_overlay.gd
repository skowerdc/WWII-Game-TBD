class_name CommandOverlay
extends Control
## 2D layer over the command view: health lines, order markers, drag box, attack cursor.
const KIND_COLOR := {&"move": Color("e6dfc6"), &"attack_move": Color("d4644c"), &"hold": Color("c2a366"), &"auto": Color("8fb2cc")}
var cv: CommandView
var _marks: Array = []       ## [kind, world pos, time left]
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
func mark(kind: StringName, pos: Vector3) -> void: if pos != Vector3.INF: _marks.append([kind, pos, 0.7])
func _process(dt: float) -> void:
	for m in _marks: m[2] -= dt
	while _marks and _marks[0][2] <= 0.0: _marks.pop_front()
## A push under way: dashed grease pencil line from the men to the place, with a ring that turns.
func _push_line(c: Dictionary, cam: Camera3D) -> void:
	if c.men.is_empty(): return
	var a := Vector3.ZERO; var n := 0
	for s in c.men: if is_instance_valid(s): a += s.global_position; n += 1
	if n == 0 or cam.is_position_behind(c.pos) or cam.is_position_behind(a / n): return
	# only the part on the screen: a dashed line to a far away point has millions of dashes and stops the game
	var p := cam.unproject_position(a / n); var q := cam.unproject_position(c.pos); var box := Rect2(Vector2.ZERO, size).grow(60.0)
	var col := Color("ffd21e"); var t := Time.get_ticks_msec() * .001; var v := q - p; var k0 := 0.0; var k1 := 1.0
	for ax in 2:
		if absf(v[ax]) < .01:
			if p[ax] < box.position[ax] or p[ax] > box.end[ax]: k1 = -1.0
			continue
		var e0 := (box.position[ax] - p[ax]) / v[ax]; var e1 := (box.end[ax] - p[ax]) / v[ax]; k0 = maxf(k0, minf(e0, e1)); k1 = minf(k1, maxf(e0, e1))
	if k1 > k0 and v.length() > 60.0:
		var a1 := p + v * k0; var b1 := p + v * k1 - (v.normalized() * 28.0 if k1 >= 1.0 else Vector2.ZERO)
		draw_dashed_line(a1, b1, Color(0, 0, 0, .5), 6.0, 14.0, true, true); draw_dashed_line(a1, b1, col, 3.0, 14.0, true, true)
	if box.has_point(q): draw_arc(q, 26, 0, TAU, 40, Color(0, 0, 0, .4), 6.0, true); for i in 3: draw_arc(q, 26, t + i * TAU / 3, t + i * TAU / 3 + 1.4, 16, col, 3.5, true)
	if box.has_point(p): UiKit.text(self, "%d" % n, p.x, p.y - 26, 20, UiKit.CREAM, 1, 600, true)
func _draw() -> void:
	if cv == null: return
	var cam := cv.camera
	for u in cv.selected: if is_instance_valid(u): _order_line(u, cam)
	var dir = Match.director[Match.player_side]
	if dir: for c in dir.calls: _push_line(c, cam)
	for m in _marks: _mark(cam.unproject_position(m[1]), KIND_COLOR[m[0]], m[2] / 0.7)
	var scr := Rect2(Vector2(-40, -40), size + Vector2(80, 80))
	for u in Match.soldiers:
		if not is_instance_valid(u) or not u.alive or (u.side != Match.player_side and not Minimap.seen(u)): continue
		var p := cv.screen_pos(u, 2.1)
		if scr.has_point(p): _bar(u, p)
	for t in Match.trucks:
		if is_instance_valid(t) and t.alive and t.hp < t.max_hp: _line(cv.screen_pos(t, 3.4), 44, t.hp / t.max_hp, UiKit.health_color(t.hp / t.max_hp) if t.side == Match.player_side else UiKit.side_color(t.side))
	if cv._boxing:
		var r := Rect2(cv._drag_from, Vector2.ZERO).expand(cv._drag_now)
		draw_rect(r, Color(UiKit.CREAM, 0.06)); UiKit.frame(self, r, Color(UiKit.CREAM, 0.65)); UiKit.ticks(self, r, Color.WHITE, minf(8, minf(r.size.x, r.size.y) * 0.5))
	if cv.armed: UiKit.draw_icon(self, &"attack", get_local_mouse_position() + Vector2(-3, 3), 34, Color(0, 0, 0, 0.6)); UiKit.draw_icon(self, &"attack", get_local_mouse_position() + Vector2(-4, 2), 34, KIND_COLOR[&"attack_move"])
func _line(p: Vector2, w: float, f: float, c: Color) -> void:
	p = p.round() - Vector2(w * 0.5, 0); draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, 5)), Color(0.03, 0.035, 0.025, 0.72)); draw_rect(Rect2(p, Vector2(maxf(1.0, w * clampf(f, 0, 1)), 3)), c)
func _bar(u: Object, p: Vector2) -> void:
	var sel: bool = u in cv.selected; var hot: bool = sel or u == cv.hovered; var f := clampf(u.hp / u.max_hp, 0.0, 1.0); var mine: bool = u.side == Match.player_side
	if hot or f < 0.995 or not mine: _line(p, 32.0 if hot else 24.0, f, UiKit.health_color(f) if mine else UiKit.side_color(u.side))
	if hot: UiKit.draw_icon(self, u.role, p + Vector2(0, -14), 20, Color(0, 0, 0, 0.5)); UiKit.draw_icon(self, u.role, p + Vector2(0, -15), 20, UiKit.CREAM)
	var g := cv.group_of(u) if mine else 0
	if g: UiKit.text(self, str(g), p.x + 24, p.y + 1, 16, UiKit.CREAM, 1, 600, true)
	if u == cv.hovered and not sel: UiKit.text(self, Defs.ROLE_NAME[u.role], p.x, p.y - 36, 17, UiKit.CREAM, 1, 500, true)
func _order_line(u: Object, cam: Camera3D) -> void:
	var o: Dictionary = u.order
	if not o.kind in [&"move", &"attack_move"]: return
	var to: Vector3 = o.pos
	if is_instance_valid(o.target) and o.target is Node3D: to = o.target.global_position
	if cam.is_position_behind(to): return
	var a := cv.screen_pos(u, 0.1); var b := cam.unproject_position(to); var c: Color = KIND_COLOR[o.kind]
	if a.distance_to(b) < 14.0: return
	draw_line(a, b, Color(0, 0, 0, 0.3), 3.6, true); draw_line(a, b, Color(c, 0.8), 1.6, true)
	draw_circle(b, 3.6, Color(0, 0, 0, 0.45), true, -1, true); draw_circle(b, 2.4, c, true, -1, true)
func _mark(p: Vector2, c: Color, t: float) -> void:
	var r := 9.0 + 16.0 * t * t; c.a = minf(1.0, t * 2.5); draw_set_transform(p, 0, Vector2(1, 0.76))
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(0, 0, 0, c.a * 0.4), 3.6, true); draw_arc(Vector2.ZERO, r, 0, TAU, 40, c, 1.6, true)
	for i in 4: var d := Vector2.from_angle(TAU * i / 4.0 + PI / 4); draw_line(d * (r + 3), d * (r + 9), c, 1.6, true)
	draw_set_transform(Vector2.ZERO)
