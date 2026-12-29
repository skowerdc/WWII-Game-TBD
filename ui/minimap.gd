class_name Minimap
extends Control
## Printed recon map (ui/art/make_map.py). The background is drawn once, dots at 10 Hz, the camera frame only when it moves.
signal picked(world: Vector3, button: int)     ## click or drag with the left button, click with the right
signal hovered_point(id: int)
var paper := false
var field := false                              ## the small folded map a soldier carries: arrows and the next objective, no numbers
var view := PackedVector3Array()               ## ground corners of the camera, set by CommandView
var _dots: Control
var _cam: Control
var _wait := 0.0
var _drag := false

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	_dots = _layer(_draw_dots); _cam = _layer(_draw_cam)
	resized.connect(queue_redraw)

func _layer(cb: Callable) -> Control:
	var c := Control.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(cb); add_child(c)
	return c

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_wait -= dt
	if _wait <= 0.0: _wait = 0.1; _dots.queue_redraw()

func set_view(c: PackedVector3Array) -> void:
	view = c; _cam.queue_redraw()

func to_map(p: Vector3) -> Vector2: return Vector2(p.x / Defs.MAP_SIZE + 0.5, p.z / Defs.MAP_SIZE + 0.5) * size
func to_world(m: Vector2) -> Vector3:
	var u := (m / size).clamp(Vector2.ZERO, Vector2.ONE) - Vector2(0.5, 0.5)
	return Vector3(u.x * Defs.MAP_SIZE, 0, u.y * Defs.MAP_SIZE)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if e.button_index == MOUSE_BUTTON_LEFT: _drag = e.pressed
		if e.pressed: picked.emit(to_world(e.position), e.button_index)
		accept_event()
	elif e is InputEventMouseMotion and _drag: picked.emit(to_world(e.position), MOUSE_BUTTON_LEFT); accept_event()

## Same corner cutting as the road builder, so the arrows lie on the printed roads.
func _curve(pts: Array) -> PackedVector2Array:
	var a := PackedVector2Array()
	for p: Vector3 in pts: a.append(to_map(p))
	for n in 3:
		var q := PackedVector2Array([a[0]])
		for i in a.size() - 1: q.append(a[i].lerp(a[i + 1], 0.25)); q.append(a[i].lerp(a[i + 1], 0.75))
		q.append(a[a.size() - 1]); a = q
	var c := Curve2D.new()                             # even spacing, for the arrow heads
	for p in a: c.add_point(p)
	c.bake_interval = size.x / 80.0
	return c.get_baked_points()

func _draw() -> void:
	draw_texture_rect(UiKit._load("res://ui/art/map_print.jpg" if paper else "res://ui/art/map_mini.jpg"), Rect2(Vector2.ZERO, size), false, Color.WHITE if paper else Color(0.80, 0.80, 0.76))

func _draw_dots() -> void:
	var k := clampf(size.x / 320.0, 1.0, 1.5); var side := Match.player_side; var d := _dots
	if paper: _draw_lanes(side)
	for i in Defs.POINTS.size():
		var pt: Dictionary = Defs.POINTS[i]; var who := point_owner(i); var p := to_map(pt.pos); var rad := 7.0 * k; var pr := point_progress(i)
		var c := UiKit.INK_TEAM[who] as Color if who >= 0 else Color("efe6cc")
		d.draw_circle(p, rad + 2.0, Color("efe6cc", 0.92), true, -1, true); d.draw_circle(p, rad, c, true, -1, true)
		d.draw_arc(p, rad, 0, TAU, 32, UiKit.INK, 1.2, true)
		UiKit.text(d, String(pt.name)[0], p.x, p.y, roundi(11 * k) + 2, Color("efe6cc") if who >= 0 else UiKit.INK, 1, 600)
		if (who == -1 and absf(pr) > 0.02) or (who == 0 and pr > -0.98) or (who == 1 and pr < 0.98): d.draw_arc(p, rad + 4.0, -PI / 2, -PI / 2 + TAU * clampf(absf(pr), 0.04, 1), 32, UiKit.INK_TEAM[0 if pr < 0 else 1], 2.5, true)
		if paper and not field: _name(pt.name, p + Vector2(0, rad + 14))
	if field: _objective(side)
	for t in Match.trucks:
		if not is_instance_valid(t) or t.get("alive") == false: continue
		var p := to_map(t.global_position); var z := Vector2(8, 5) * k
		d.draw_rect(Rect2(p - z * 0.5, z).grow(1), Color("efe6cc")); d.draw_rect(Rect2(p - z * 0.5, z), UiKit.INK_TEAM[t.side])
	for s in Match.soldiers:
		if not is_instance_valid(s) or not s.alive or s.is_player or (s.side != side and not seen(s)): continue
		var p := to_map(s.global_position); d.draw_circle(p, 3.1 * k, Color("f3ecd6"), true, -1, true); d.draw_circle(p, 2.2 * k, UiKit.INK_TEAM[s.side], true, -1, true)
	for s in 2:
		var b := to_map(Defs.BASE_POS[s]); var h := 9.0 * k; var r := Rect2(b - Vector2(h, h), Vector2(h, h) * 2)
		d.draw_rect(r.grow(1.5), Color("efe6cc")); d.draw_rect(r, UiKit.INK_TEAM[s]); UiKit.emblem(d, s, b, h * 1.45, Color("efe6cc"))
	var ps = Match.player_soldier
	if is_instance_valid(ps) and ps.alive:
		var p := to_map(ps.global_position); var f: Vector3 = ps.aim_point - ps.global_position; var a := Vector2(f.x, f.z).normalized()
		var q := PackedVector2Array([p + a * 9 * k, p - a * 5 * k + a.orthogonal() * 5.5 * k, p - a * 2.5 * k, p - a * 5 * k - a.orthogonal() * 5.5 * k])
		d.draw_colored_polygon(q, UiKit.INK); q.append(q[0]); d.draw_polyline(q, Color("fbf5e2"), 1.5, true)

## Place names are printed on the paper: dark serif letters with a pale halo.
func _name(s: String, p: Vector2) -> void:
	var f := UiKit.serif(); var fs := 21; var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	p.x = clampf(p.x, w * 0.5 + 8, size.x - w * 0.5 - 8); var at := Vector2(p.x - w * 0.5, p.y + 6)
	_dots.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color("e4d9b8", 0.85)); _dots.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.INK)

## Grease pencil arrows: the wider the line, the more men go that way.
var _arrows := {}
func _draw_lanes(side: int) -> void:
	var st := UiKit.state()
	if st == null: return
	var sum: float = maxf(0.001, st.lanes[0] + st.lanes[1] + st.lanes[2])
	for l in 3:
		var share: float = st.lanes[l] / sum; var a := _arrow(l, side); var last := a.size() - 1
		var w := lerpf(1.5, 11.0, share) * (.55 if field else 1.0); var c := Color(UiKit.INK_TEAM[side], 0.70 if share > 0.02 else 0.25)
		_dots.draw_polyline(a, c, w, true)
		var e := a[last]; var d := (e - a[last - 3]).normalized(); var h := w + 7.0
		_dots.draw_polyline(PackedVector2Array([e - d * h + d.orthogonal() * h * 0.8, e + d * 2, e - d * h - d.orthogonal() * h * 0.8]), c, maxf(2.5, w * 0.55), true)
		if field: continue
		var m := a[int(last * [0.36, 0.30, 0.42][l])]; var s := "%d%%" % roundi(share * 100)
		_dots.draw_circle(m, 15, Color("efe6cc", 0.94), true, -1, true); _dots.draw_arc(m, 15, 0, TAU, 32, Color(UiKit.INK_TEAM[side], 0.9), 1.3, true); UiKit.text(_dots, s, m.x, m.y, 16, UiKit.INK, 1, 600)
## Grease pencil: a dashed line from you to the next objective, with a ring around it.
func _objective(side: int) -> void:
	var me = Match.player_soldier
	if not is_instance_valid(me) or not me.alive: return
	var g := SoldierHud.goal_point(me)
	if g < -1: return
	var a := to_map(me.global_position); var b := to_map(SoldierHud.goal_pos(g, side)); var c := Color("8e1c12"); var t := Time.get_ticks_msec() * .001
	_dots.draw_dashed_line(a, b.move_toward(a, 13), c, 2.2, 6.0, true, true)
	for i in 2: _dots.draw_arc(b, 12.5 + i * 2.0 + sin(t * 4.0) * 1.2, .5 + i, .5 + i + TAU * .93, 28, c, 2.0, true)
## Lane curve in map pixels, cut short before the enemy base. Kept until the size or side changes.
func _arrow(l: int, side: int) -> PackedVector2Array:
	var k := [l, side, size]
	if not _arrows.has(k):
		var a := _curve(Defs.lane_path(l, side)); var end := a[a.size() - 1]
		while a.size() > 6 and a[a.size() - 1].distance_to(end) < size.x * 0.075: a.remove_at(a.size() - 1)
		_arrows[k] = a
	return _arrows[k]

func _draw_cam() -> void:
	if view.size() < 4 or paper: return
	var a := PackedVector2Array()
	for p in view: a.append(to_map(p))
	a.append(a[0]); _cam.draw_polyline(a, Color(0.95, 0.92, 0.82, 0.55), 3.5, true); _cam.draw_polyline(a, UiKit.INK, 1.5, true)

static func seen(s: Object) -> bool:
	var v: Variant = s.get(&"spotted")
	return v if v is bool else true

static func point_node(id: int) -> Object:
	for p in Match.points: if is_instance_valid(p) and p.id == id: return p
	return null
static func point_owner(id: int) -> int:
	var p := point_node(id); return p.owner_side if p else -1
static func point_progress(id: int) -> float:
	var p := point_node(id); return p.progress if p else 0.0
