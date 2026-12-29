class_name CommandView
extends Node3D
## Red Alert 2 style command camera, selection and orders. All decisions go through Match.issue().
signal pushed(text: String)
signal selection_changed
signal armed_changed(on: bool)
const PITCH := deg_to_rad(50.0)
const FOV := 30.0
const ZOOM_NEAR := 30.0
const ZOOM_FAR := 115.0
const PAN_SPEED := 0.95        ## screen heights per second
const EDGE := 4.0
const PICK_PX := 30.0
var camera: Camera3D
var active := false
var selected: Array = []
var armed := false             ## A was pressed, the next click is an attack move
var hovered = null
var sidebar_px := 0.0          ## screen width covered by the sidebar, set by Hud
var minimap: Minimap = null    ## set by Hud
var ui_open := false
var ordered_once := false
var overlay: CommandOverlay
var groups := {}
var _focus := Vector3.ZERO
var _goal := Vector3.ZERO
var _dist := 70.0
var _dist_goal := 70.0
var _ground := 0.0
var _drag_from := Vector2.INF
var _drag_now := Vector2.ZERO
var _boxing := false
var _panning := false
var _a_time := -1.0
var _last_alert := Vector3.INF
var _alert_at := 0
var _last_group := [0, 0.0]
var _map: Node = null
var _rings: MultiMeshInstance3D
var _slow := 0.0
var _last_view := Transform3D()
var _last_dist := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.fov = FOV; camera.near = 2.0; camera.far = 600.0; camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	overlay = CommandOverlay.new(); overlay.cv = self
	var layer := CanvasLayer.new(); layer.layer = 1; add_child(layer); layer.add_child(overlay)
	_make_rings()
	Events.soldier_died.connect(func(s: Object, _k: Variant, _z: StringName) -> void:
		if s in selected: selected.erase(s); selection_changed.emit())
	Events.alert.connect(func(_t: String, p: Vector3) -> void: _last_alert = p; _alert_at = Time.get_ticks_msec())
	Events.ui_blocking.connect(func(o: bool) -> void: ui_open = o; _cancel_drag())
	focus_on(Defs.BASE_POS[Match.player_side], true)
	_apply(); _show(false)

func set_active(on: bool) -> void:
	active = on
	_show(on)
	if on: camera.make_current(); _apply(); camera.reset_physics_interpolation()
	else: _cancel_drag(); _arm(false)

func _show(on: bool) -> void:
	overlay.visible = on; _rings.visible = on; set_process(on)

## Move the camera so that `pos` is in the middle of the free part of the screen.
func focus_on(pos: Vector3, instant := false) -> void:
	_goal = _clamped(pos)
	if instant or not active: _focus = _goal; _ground = height(_goal); _apply()

func camera_transform() -> Transform3D: return camera.global_transform

func _clamped(p: Vector3) -> Vector3:
	var m := Defs.MAP_SIZE * 0.5 - 14.0
	return Vector3(clampf(p.x, -m, m), 0, clampf(p.z, -m, m))

func height(p: Vector3) -> float:
	if not is_instance_valid(_map):
		_map = null
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			if n.has_method(&"height_at"): _map = n; break
	return _map.call(&"height_at", p.x, p.z) if _map else 0.0

func _view_width(d: float) -> float:
	var s := get_viewport().get_visible_rect().size
	return 2.0 * d * tan(deg_to_rad(FOV * 0.5)) * s.x / maxf(1.0, s.y)

func _apply() -> void:
	if not is_inside_tree(): return
	var vw := get_viewport().get_visible_rect().size.x
	var side := _view_width(_dist) * sidebar_px / maxf(1.0, vw) * 0.5
	camera.global_transform = Transform3D(Basis(Vector3.RIGHT, -PITCH), Vector3(_focus.x + side, _ground + sin(PITCH) * _dist, _focus.z + cos(PITCH) * _dist))

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	var mouse := get_viewport().get_mouse_position()
	if not ui_open: _pan(dt, mouse)
	_focus = _focus.lerp(_goal, 1.0 - exp(-13.0 * dt)); _dist = lerpf(_dist, _dist_goal, 1.0 - exp(-11.0 * dt))
	_ground = lerpf(_ground, height(_focus), 1.0 - exp(-5.0 * dt))
	_apply()
	_slow -= dt
	if _slow <= 0.0: _slow = 0.1; _tick(mouse)
	_update_rings()
	overlay.queue_redraw()

func _pan(dt: float, mouse: Vector2) -> void:
	var d := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	# a short tap on A means attack move, so wait a moment before panning left with it
	if not selected.is_empty() and d.x < 0.0 and _a_time >= 0.0:
		_a_time += dt
		if _a_time < 0.18: d.x = 0.0
	var s := get_viewport().get_visible_rect().size
	if get_window().has_focus() and not _panning and Rect2(Vector2(-2, -2), s + Vector2(4, 4)).has_point(mouse):
		if mouse.x <= EDGE: d.x = -1
		elif mouse.x >= s.x - EDGE: d.x = 1
		if mouse.y <= EDGE: d.y = -1
		elif mouse.y >= s.y - EDGE: d.y = 1
	if d == Vector2.ZERO: return
	var speed: float = 2.0 * _dist * tan(deg_to_rad(FOV * 0.5)) * PAN_SPEED * Settings.g(&"sens_command")
	_goal = _clamped(_goal + Vector3(d.x, 0, d.y / sin(PITCH)) * speed * dt)

func _tick(mouse: Vector2) -> void:
	hovered = null
	if not ui_open and get_viewport().gui_get_hovered_control() == null: hovered = pick(mouse, -1)
	var n := selected.size()
	selected = selected.filter(func(u: Variant) -> bool: return is_instance_valid(u) and u.alive and not u.is_player)
	if n != selected.size(): selection_changed.emit()
	if minimap and (not _last_view.is_equal_approx(camera.global_transform)):
		_last_view = camera.global_transform
		minimap.set_view(view_corners())

func view_corners() -> PackedVector3Array:
	var s := get_viewport().get_visible_rect().size; var x := s.x - sidebar_px
	var out := PackedVector3Array()
	for p: Vector2 in [Vector2.ZERO, Vector2(x, 0), Vector2(x, s.y), Vector2(0, s.y)]: out.append(plane_at(p))
	return out

func plane_at(screen: Vector2) -> Vector3:
	var o := camera.project_ray_origin(screen); var d := camera.project_ray_normal(screen)
	return o + d * ((_ground - o.y) / minf(d.y, -0.01))

func ground_at(screen: Vector2) -> Vector3:
	var o := camera.project_ray_origin(screen); var d := camera.project_ray_normal(screen)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 400.0, Defs.L_WORLD)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if h else plane_at(screen)

func screen_pos(u: Node3D, up := 0.9) -> Vector2:
	var p := u.get_global_transform_interpolated().origin + Vector3.UP * up
	return camera.unproject_position(p)

## Nearest living unit to a screen position. side -1 means both.
func pick(at: Vector2, side: int, radius := PICK_PX) -> Object:
	var best: Object = null; var bd := maxf(radius, 1500.0 / _dist)
	for u in Match.soldiers:
		if not is_instance_valid(u) or not u.alive or (side >= 0 and u.side != side) or u.is_player: continue
		if u.side != Match.player_side and not Minimap.seen(u): continue
		var d := screen_pos(u).distance_to(at)
		if d < bd: bd = d; best = u
	return best

## Anything hostile under the cursor: soldier, truck or commander.
func pick_enemy(at: Vector2) -> Object:
	var e := Match.enemy(Match.player_side)
	var u := pick(at, e)
	if u: return u
	var extra := Match.trucks.duplicate()
	if Match.sides.size() == 2: extra.append(Match.sides[e].commander)
	for t in extra:
		if is_instance_valid(t) and t is Node3D and t.get("side") == e and t.get("alive") != false and screen_pos(t, 1.2).distance_to(at) < maxf(40.0, 2600.0 / _dist): return t
	return null

func own_units() -> Array:
	return Match.soldiers.filter(func(u: Variant) -> bool: return is_instance_valid(u) and u.alive and u.side == Match.player_side and not u.is_player)

func select(units: Array, add := false) -> void:
	if not add: selected = []
	for u in units: if not u in selected: selected.append(u)
	selection_changed.emit()

func _cancel_drag() -> void: _drag_from = Vector2.INF; _boxing = false; _panning = false

func _arm(on: bool) -> void:
	on = on and not selected.is_empty()
	if armed == on: return
	armed = on; armed_changed.emit(on)

func arm_attack() -> void: _arm(true)

func _unhandled_input(e: InputEvent) -> void:
	if not active or ui_open: return
	if e is InputEventMouseButton: _button(e)
	elif e is InputEventMouseMotion:
		if _panning:
			var k := 2.0 * _dist * tan(deg_to_rad(FOV * 0.5)) / get_viewport().get_visible_rect().size.y
			_goal = _clamped(_goal - Vector3(e.relative.x, 0, e.relative.y / sin(PITCH)) * k); _focus = _goal
		elif _drag_from != Vector2.INF:
			_drag_now = e.position
			if _drag_from.distance_to(_drag_now) > 8.0: _boxing = true
	elif e is InputEventKey: _key(e)

func _button(e: InputEventMouseButton) -> void:
	match e.button_index:
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				if armed: order(&"attack_move", ground_at(e.position)); _arm(false); return
				if e.double_click: _same_role(e.position); return
				_drag_from = e.position; _drag_now = e.position; _boxing = false
			elif _drag_from != Vector2.INF:
				if _boxing: _box(Rect2(_drag_from, Vector2.ZERO).expand(_drag_now), e.shift_pressed)
				else: _click(e.position, e.shift_pressed)
				_drag_from = Vector2.INF; _boxing = false
		MOUSE_BUTTON_RIGHT:
			if not e.pressed: return
			if armed: _arm(false); return
			var foe := pick_enemy(e.position); var g := ground_at(e.position)
			if selected.is_empty(): push(foe.global_position if foe else g); return
			if foe == null and Match.director[Match.player_side].objective_at(g) != -9: push(g); return
			if foe: order(&"attack_move", foe.global_position, foe)
			else: order(&"move", ground_at(e.position))
		MOUSE_BUTTON_MIDDLE: _panning = e.pressed
		MOUSE_BUTTON_WHEEL_UP: if e.pressed: _zoom(0.87, e.position)
		MOUSE_BUTTON_WHEEL_DOWN: if e.pressed: _zoom(1.15, e.position)

func _zoom(k: float, at: Vector2) -> void:
	var old := _dist_goal
	_dist_goal = clampf(_dist_goal * k, ZOOM_NEAR, ZOOM_FAR)
	if _dist_goal < old: _goal = _clamped(_goal.lerp(plane_at(at), 1.0 - _dist_goal / old))

func _click(at: Vector2, add: bool) -> void:
	var u := pick(at, Match.player_side)
	if u == null:
		if not add: select([])
	elif add and u in selected: selected.erase(u); selection_changed.emit()
	else: select([u], add); UiKit.sfx(&"select")

func _box(r: Rect2, add: bool) -> void:
	var got := own_units().filter(func(u: Variant) -> bool: return r.has_point(screen_pos(u)))
	if got.is_empty() and add: return
	select(got, add)
	if got: UiKit.sfx(&"select")

func _same_role(at: Vector2) -> void:
	var u := pick(at, Match.player_side)
	if u == null: return
	var r := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size - Vector2(sidebar_px, 0))
	select(own_units().filter(func(o: Variant) -> bool: return o.role == u.role and r.has_point(screen_pos(o))))
	UiKit.sfx(&"select")

func _key(e: InputEventKey) -> void:
	if e.echo: return
	var k := e.physical_keycode if e.physical_keycode else e.keycode
	if _is(e, &"cmd_attack", KEY_A) and not e.ctrl_pressed:
		if e.pressed: _a_time = 0.0
		else:
			if _a_time >= 0.0 and _a_time < 0.18: _arm(true)
			_a_time = -1.0
		return
	if not e.pressed: return
	if e.is_action_pressed(&"drop_in"): take_control(); get_viewport().set_input_as_handled(); return
	if k >= KEY_1 and k <= KEY_9: _group(k - KEY_0, e.ctrl_pressed)
	elif _is(e, &"cmd_hold", KEY_H): order(&"hold")
	elif _is(e, &"cmd_auto", KEY_G): order(&"auto")
	elif Settings.binds.has(&"cmd_base") and _is(e, &"cmd_base", KEY_SPACE): focus_on(_last_alert if _last_alert != Vector3.INF and Time.get_ticks_msec() - _alert_at < 8000 else Defs.BASE_POS[Match.player_side])   # to a fresh alert first
	elif k == KEY_SPACE and _last_alert != Vector3.INF: focus_on(_last_alert)
	elif k == KEY_ESCAPE and (armed or not selected.is_empty()):
		if armed: _arm(false)
		else: select([])
		get_viewport().set_input_as_handled()

## Uses the action if core/settings.gd has it, else the usual key.
func _is(e: InputEventKey, action: StringName, normal: int) -> bool:
	return e.is_action(action) if InputMap.has_action(action) else (e.physical_keycode if e.physical_keycode else e.keycode) == normal

func _group(n: int, store: bool) -> void:
	if store: groups[n] = selected.duplicate(); selection_changed.emit(); return
	if not groups.has(n): return
	groups[n] = groups[n].filter(func(u: Variant) -> bool: return is_instance_valid(u) and u.alive)
	if groups[n].is_empty(): return
	select(groups[n])
	var now := Time.get_ticks_msec() * 0.001
	if _last_group[0] == n and now - _last_group[1] < 0.4:
		var c := Vector3.ZERO
		for u in groups[n]: c += u.global_position
		focus_on(c / groups[n].size())
	_last_group = [n, now]

func group_of(u: Object) -> int:
	for n in groups: if u in groups[n]: return n
	return 0

## Sends the selected units. Each man gets his own spot, in ranks facing the way they walk.
func order(kind: StringName, pos := Vector3.ZERO, target: Object = null) -> void:
	if selected.is_empty(): return
	ordered_once = true
	var side := Match.player_side
	if kind in [&"hold", &"auto"] or target:
		for u in selected: Match.issue(side, &"order", {"units": [u], "kind": kind, "pos": pos if target else u.global_position, "target": target})
	else:
		var c := Vector3.ZERO
		for u in selected: c += u.global_position
		c /= selected.size()
		var f := (pos - c) * Vector3(1, 0, 1); f = f.normalized() if f.length() > 1.0 else Vector3.FORWARD
		var right := f.cross(Vector3.UP); var wide := mini(5, maxi(1, ceili(sqrt(selected.size() * 1.6))))
		var men := selected.duplicate()
		men.sort_custom(func(a: Node3D, b: Node3D) -> bool: return (a.global_position - c).dot(right) < (b.global_position - c).dot(right))
		var ranks := ceili(men.size() / float(wide))
		for i in men.size():
			var row := i % ranks; var column := i / ranks
			var in_row := ceili((men.size() - row) / float(ranks))
			var p := pos + right * (column - (in_row - 1) * 0.5) * 2.4 - f * row * 2.4
			p.y = height(p)
			Match.issue(side, &"order", {"units": [men[i]], "kind": kind, "pos": p, "target": null})
	overlay.mark(kind if target == null else &"attack_move", pos if kind != &"hold" and kind != &"auto" else Vector3.INF)
	UiKit.sfx(&"order")

## Take this place. With nobody selected the nearest free men go, otherwise the selected ones.
func push(at: Vector3) -> void:
	ordered_once = true; var side := Match.player_side; var d = Match.director[side]
	if d == null: return
	var units := selected.duplicate(); Match.issue(side, &"push", {"pos": at, "units": units})
	var n := 0; var id: int = d.objective_at(at)
	for c in d.calls: if not c.mine and c.pos.distance_to(at if id == -9 else d.objective_pos(id)) < 12.0: n = c.men.size()
	overlay.mark(&"attack_move", at); UiKit.sfx(&"order"); pushed.emit("%d men pushing to %s" % [n, d.objective_name(id)] if n else "No free men near there")

## Take over the selected soldier, else the one nearest to the cursor or the screen centre.
func take_control() -> void:
	var own := own_units()
	if own.is_empty(): return
	var from: Array = selected if not selected.is_empty() else own
	var at := get_viewport().get_mouse_position(); var s := get_viewport().get_visible_rect().size
	if at.x > s.x - sidebar_px: at = Vector2((s.x - sidebar_px) * 0.5, s.y * 0.5)
	var best: Object = from[0]; var bd := INF
	for u in from:
		var d := screen_pos(u).distance_to(at)
		if d < bd: bd = d; best = u
	_arm(false)
	Match.issue(Match.player_side, &"possess", {"unit": best})

func from_minimap(world: Vector3, button: int) -> void:
	world.y = height(world)
	if button == MOUSE_BUTTON_RIGHT and (selected.is_empty() or Match.director[Match.player_side].objective_at(world) != -9): push(world)
	elif button == MOUSE_BUTTON_RIGHT: order(&"move", world)
	elif armed: order(&"attack_move", world); _arm(false)
	else: focus_on(world)

func _make_rings() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 28:
		var a := TAU * i / 28.0; var b := TAU * (i + 1) / 28.0
		var pa := Vector3(cos(a), 0, sin(a)); var pb := Vector3(cos(b), 0, sin(b))
		# bright ring with a dark edge on both sides, so it reads on any ground
		for band in [[0.80, 0.76, Color(0, 0, 0, 0.45)], [0.76, 0.67, Color.WHITE], [0.67, 0.63, Color(0, 0, 0, 0.45)]]:
			var o: float = band[0]; var n: float = band[1]; st.set_color(band[2])
			for v: Vector3 in [pa * o, pa * n, pb * n, pa * o, pb * n, pb * o]: st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true
	st.set_material(m)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = st.commit(); mm.instance_count = 64; mm.visible_instance_count = 0
	_rings = MultiMeshInstance3D.new(); _rings.multimesh = mm; _rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rings.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rings.custom_aabb = AABB(Vector3(-300, -50, -300), Vector3(600, 100, 600))
	add_child(_rings)

func _update_rings() -> void:
	var n := 0; var mm := _rings.multimesh
	for u in Match.soldiers:
		if n >= 64: break
		if not is_instance_valid(u) or not u.alive: continue
		var mine: bool = u.side == Match.player_side
		if not mine and not Minimap.seen(u): continue
		var on: bool = mine and u in selected
		var c := UiKit.side_color(u.side); var k := 1.0
		if on: c = Color("f2ead0"); k = 1.2
		elif u == hovered: c = c.lightened(0.4)
		else: c.a = 0.7; k = 0.85
		var p: Vector3 = u.get_global_transform_interpolated().origin
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(k, 1, k)), p + Vector3.UP * 0.12)); mm.set_instance_color(n, c)
		n += 1
	mm.visible_instance_count = n
