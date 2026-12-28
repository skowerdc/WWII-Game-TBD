class_name Minimap
extends Control
## Tactical map. The background is drawn once, dots at 10 Hz, the camera frame only when it moves.
signal picked(world: Vector3, button: int)     ## click or drag with the left button, click with the right
signal hovered_point(id: int)
var paper := false
var view := PackedVector3Array()               ## ground corners of the camera, set by CommandView
var _dots: Control
var _cam: Control
var _wait := 0.0
var _drag := false
static var terrain: Texture2D                  ## real top-down picture of the map, see bake()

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

func _curve(pts: Array) -> PackedVector2Array:
	var cur := Curve2D.new()
	for i in pts.size():
		var p := to_map(pts[i]); var prev := to_map(pts[maxi(0, i - 1)]); var nxt := to_map(pts[mini(pts.size() - 1, i + 1)])
		var slope := (nxt - prev) * 0.16
		cur.add_point(p, -slope, slope)
	return cur.tessellate_even_length(5, size.x / 60.0)

func _path(pts: Array, c: Color, w: float) -> void: draw_polyline(_curve(pts), c, w, true)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size); var k := size.x / 320.0
	if paper: draw_texture_rect(UiKit.tex("paper"), r, false)
	else: draw_rect(r, Color("39432c"))
	if terrain: draw_texture_rect(terrain, r, false, Color(1, 1, 1, 0.42) if paper else Color(0.86, 0.88, 0.8))
	elif not paper:
		var rng := RandomNumberGenerator.new(); rng.seed = 5
		for i in 46:
			var s := Vector2(rng.randf_range(18, 46), rng.randf_range(14, 34)) * k
			draw_rect(Rect2(Vector2(rng.randf(), rng.randf()) * size - s * 0.5, s), Color.from_hsv(rng.randf_range(0.17, 0.27), 0.42, rng.randf_range(0.24, 0.36), 0.6))
	for i in range(1, 5):
		var g := size.x * i / 5.0; var gc := Color(UiKit.INK, 0.22) if paper else Color(1, 1, 1, 0.06)
		draw_line(Vector2(g, 0), Vector2(g, size.y), gc, 1.0); draw_line(Vector2(0, g), Vector2(size.x, g), gc, 1.0)
	if not terrain or paper:
		var road := Color("7a6a4a", 0.55) if paper else Color("9a8a64")
		for c in Defs.CROSS: _path(c, Color(road, road.a * 0.7), 2.5 * k)
		for l in Defs.LANES: _path(l, road, 4.0 * k)

func _draw_dots() -> void:
	var k := clampf(size.x / 320.0, 1.0, 1.35)
	var side := Match.player_side
	if paper: _draw_lanes(side)
	for i in Defs.POINTS.size():
		var d: Dictionary = Defs.POINTS[i]; var who := point_owner(i); var p := to_map(d.pos); var rad := 9.0 * k
		_dots.draw_circle(p, rad + 2.5, Color(0.04, 0.05, 0.03), true, -1, true)
		_dots.draw_circle(p, rad, UiKit.side_color(who), true, -1, true)
		UiKit.draw_icon(_dots, &"flag", p + Vector2(1, 0), rad * 1.35, Color(0.05, 0.05, 0.04))
		var pr := point_progress(i)
		if who == -1 and absf(pr) > 0.02 or who == 0 and pr > -0.98 or who == 1 and pr < 0.98:
			_dots.draw_arc(p, rad + 5, -PI / 2, -PI / 2 + TAU * clampf(absf(pr), 0.04, 1), 24, UiKit.side_color(0 if pr < 0 else 1), 3.0, true)
		if paper: _tag(d.name, p + Vector2(0, rad + 15), 19)
	for t in Match.trucks:
		if not is_instance_valid(t) or t.get("alive") == false: continue
		var p := to_map(t.global_position); var z := Vector2(11, 7) * k
		_dots.draw_rect(Rect2(p - z * 0.5, z).grow(1.5), Color(0.04, 0.05, 0.03)); _dots.draw_rect(Rect2(p - z * 0.5, z), Color("ffe08a") if t.side == side else UiKit.side_color(t.side))
	var ps = Match.player_soldier if is_instance_valid(Match.player_soldier) else null
	for s in Match.soldiers:
		if not is_instance_valid(s) or not s.alive or (s.side != side and not seen(s)): continue
		var p := to_map(s.global_position)
		_dots.draw_rect(Rect2(p - Vector2(3.4, 3.4) * k, Vector2(6.8, 6.8) * k), Color(0.03, 0.03, 0.02))
		_dots.draw_rect(Rect2(p - Vector2(2.3, 2.3) * k, Vector2(4.6, 4.6) * k), UiKit.side_color(s.side).lightened(0.12))
	for s in 2:
		var b := to_map(Defs.BASE_POS[s]); var h := 13.0 * k
		_dots.draw_rect(Rect2(b - Vector2(h, h), Vector2(h, h) * 2), Color(0.04, 0.05, 0.03)); _dots.draw_rect(Rect2(b - Vector2(h, h), Vector2(h, h) * 2).grow(-2), UiKit.side_color(s).darkened(0.25))
		UiKit.emblem(_dots, s, b, h * 1.5)
	if ps:
		var p := to_map(ps.global_position); var f: Vector3 = ps.aim_point - ps.global_position; var a := Vector2(f.x, f.z).normalized()
		var q := PackedVector2Array([p + a * 11 * k, p - a * 6 * k + a.orthogonal() * 7 * k, p - a * 6 * k - a.orthogonal() * 7 * k])
		_dots.draw_colored_polygon(q, Color.WHITE); q.append(q[0]); _dots.draw_polyline(q, Color.BLACK, 1.5, true)

func _tag(s: String, p: Vector2, fs: int) -> void:
	var w := UiKit.font(true).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10
	p.x = clampf(p.x, w * 0.5 + 4, size.x - w * 0.5 - 4)
	_dots.draw_rect(Rect2(p - Vector2(w * 0.5, 11), Vector2(w, 22)), Color("e2d8b4", 0.88))
	UiKit.text(_dots, s, p.x, p.y, fs, UiKit.INK, 1, true)

## Paper map: thick arrows show how many men go down each lane.
func _draw_lanes(side: int) -> void:
	var st := UiKit.state()
	if st == null: return
	var sum: float = maxf(0.001, st.lanes[0] + st.lanes[1] + st.lanes[2])
	for l in 3:
		var share: float = st.lanes[l] / sum
		var a := _arrow(l, side); var last := a.size() - 1
		var d := (a[last] - a[last - 4]).normalized(); var w := lerpf(2.0, 17.0, share); var c := Color("2f5f8f" if side == 0 else "b4481c", 0.62)
		if share < 0.02: c.a = 0.2
		_dots.draw_polyline(a, c, w, true)
		var h := w * 1.3 + 5
		_dots.draw_colored_polygon(PackedVector2Array([a[last] + d * h * 1.3, a[last] + d.orthogonal() * h, a[last] - d.orthogonal() * h]), c)

## Lane curve in map pixels, cut short before the enemy base. Kept until the size or side changes.
var _arrows := {}
func _arrow(l: int, side: int) -> PackedVector2Array:
	var k := [l, side, size]
	if not _arrows.has(k):
		var a := _curve(Defs.lane_path(l, side)); var end := a[a.size() - 1]
		while a.size() > 6 and a[a.size() - 1].distance_to(end) < size.x * 0.085: a.remove_at(a.size() - 1)
		_arrows[k] = a
	return _arrows[k]

func _draw_cam() -> void:
	if view.size() < 4 or paper: return
	var a := PackedVector2Array()
	for p in view: a.append(to_map(p))
	a.append(a[0])
	_cam.draw_polyline(a, Color(0, 0, 0, 0.6), 4.0); _cam.draw_polyline(a, Color.WHITE, 2.0)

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

## Renders the real world from above, once. `host` is any node in the 3D world's viewport.
static func bake(host: Node3D, px := 640) -> void:
	if DisplayServer.get_name() == "headless": return
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px); vp.render_target_update_mode = SubViewport.UPDATE_ONCE; vp.world_3d = host.get_world_3d(); vp.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = Defs.MAP_SIZE; cam.near = 1.0; cam.far = 500.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("39432c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("c8ccc0"); env.ambient_light_energy = 0.9
	cam.environment = env
	vp.add_child(cam); host.add_child(vp)
	cam.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 250, 0)); cam.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp): return
	var img := vp.get_texture().get_image()
	if img and not img.is_empty(): img.adjust_bcs(0.66, 1.05, 0.55); img.generate_mipmaps(); terrain = ImageTexture.create_from_image(img)
	vp.queue_free()
	if host.is_inside_tree(): host.get_tree().call_group(&"minimaps", &"queue_redraw")
func _enter_tree() -> void: add_to_group(&"minimaps")
