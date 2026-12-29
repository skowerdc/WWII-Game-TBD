class_name AiField
## Shared, cheap facts for all brains: cached positions per side, lane geometry, budgets, spotted enemies.
static var _frame := -1
static var men := [[], []]                       ## living soldiers per side
static var pos: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
static var nav_left := 0
static var cover_left := 0
static var claims := {}                          ## soldier instance id -> cover position
static var spotted := {}                         ## enemy instance id -> time last seen by anyone on the other side
static var seen_at := {}                         ## enemy instance id -> where that was
static var skills := [0, 0]                      ## statistics for tests
static var _lane_d: Array = []                   ## cumulative distance per lane, US to DE
static var profile := false
static var usec := 0                             ## brain time, summed while profile is on
static var stuck_at: Array = []
static var stuck_events := 0                     ## statistics for tests
static func now() -> float: return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
static func reset() -> void:
	_frame = -1; men = [[], []]; pos = [PackedVector3Array(), PackedVector3Array()]
	claims.clear(); spotted.clear(); seen_at.clear(); skills = [0, 0]; Squad.total = {"flanks": 0, "assaults": 0, "withdrawals": 0}; blocks.clear(); stuck_events = 0; stuck_at.clear()
static func refresh() -> void:
	var f := Engine.get_physics_frames()
	if f == _frame: return
	_frame = f; nav_left = 2; cover_left = 1
	var a := []; var b := []; var pa := PackedVector3Array(); var pb := PackedVector3Array()
	for s in Match.soldiers:
		if not is_instance_valid(s) or not s.alive or not s.is_inside_tree(): continue
		if s.side == 0: a.append(s); pa.append(s.global_position)
		else: b.append(s); pb.append(s.global_position)
	men = [a, b]; pos = [pa, pb]
	if f % 15 == 0:
		if claims.size() > 60 or spotted.size() > 80:
			claims.clear(); spotted.clear(); seen_at.clear()
static func count_near(side: int, p: Vector3, r: float) -> int:
	var n := 0; var r2 := r * r
	for q in pos[side]:
		if q.distance_squared_to(p) < r2: n += 1
	return n
# lanes, parameter = metres along the lane from the US base
static func _build() -> void:
	for l in Defs.LANES:
		var acc := PackedFloat32Array([0.0]); var t := 0.0
		for i in range(1, l.size()): t += l[i].distance_to(l[i - 1]); acc.append(t)
		_lane_d.append(acc)
static func lane_len(lane: int) -> float:
	if _lane_d.is_empty(): _build()
	return _lane_d[lane][-1]
static func lane_at(lane: int, p: Vector3) -> float:
	if _lane_d.is_empty(): _build()
	var best := INF; var out := 0.0; var l: Array = Defs.LANES[lane]; var q := Vector3(p.x, 0, p.z)
	for i in range(1, l.size()):
		var c := Geometry3D.get_closest_point_to_segment(q, l[i - 1], l[i]); var d := c.distance_squared_to(q)
		if d < best: best = d; out = _lane_d[lane][i - 1] + c.distance_to(l[i - 1])
	return out
static func lane_point(lane: int, d: float, lateral := 0.0) -> Vector3:
	if _lane_d.is_empty(): _build()
	var l: Array = Defs.LANES[lane]; var acc: PackedFloat32Array = _lane_d[lane]
	d = clampf(d, 0.0, acc[-1])
	for i in range(1, l.size()):
		if d <= acc[i] or i == l.size() - 1:
			var dir: Vector3 = (l[i] - l[i - 1]).normalized()
			return l[i - 1] + dir * (d - acc[i - 1]) + Vector3(-dir.z, 0, dir.x) * lateral
	return l[-1]
static var blocks: Array = []                    ## [centre, radius, points through the door or null]: things built after the navmesh was baked
static func block(c: Vector3, r: float, door = null) -> void:
	for b in blocks: if b[0].distance_squared_to(c) < 1.0: return
	blocks.append([c, r, door])
## Moves a wanted position out of anything solid.
static func clear_of(p: Vector3) -> Vector3:
	for b in blocks:
		var d := Vector2(p.x - b[0].x, p.z - b[0].z)
		if d.length() < b[1]: d = (d if d.length() > 0.1 else Vector2(0, 1)).normalized() * (b[1] + 0.8); p = Vector3(b[0].x + d.x, p.y, b[0].z + d.y)
	return p
## Bends a path round blocks. Whoever is inside one leaves by its door; a goal inside is reached through it.
static func _bend(p: PackedVector3Array) -> PackedVector3Array:
	for b in blocks:
		if b[2] == null: continue
		var r: float = b[1] - 1.5; var c: Vector3 = b[0]
		var in_a := Vector2(p[0].x - c.x, p[0].z - c.z).length() < r; var in_b := Vector2(p[-1].x - c.x, p[-1].z - c.z).length() < r
		if in_a and not in_b: p = PackedVector3Array([p[0], b[2][1], b[2][0], p[-1]])
		elif in_b and not in_a: p.insert(p.size() - 1, b[2][0]); p.insert(p.size() - 1, b[2][1])
	for n in 2: for b in blocks:
		var c: Vector3 = b[0]; var r: float = b[1]; var i := 0
		while i < p.size() - 1:
			var a := Vector2(p[i].x - c.x, p[i].z - c.z); var e := Vector2(p[i + 1].x - c.x, p[i + 1].z - c.z)
			var q := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, e)
			if q.length() < r - 0.1 and a.length() > r and e.length() > r and p.size() < 80:
				var o := q.normalized() if q.length() > 0.05 else (e - a).orthogonal().normalized()
				p.insert(i + 1, Vector3(c.x + o.x * (r + 0.7), p[i].y, c.z + o.y * (r + 0.7))); i += 1
			i += 1
	return p
static func _flat(v: Vector3) -> Vector3: v.y = 0; return v.normalized()
static var _nq := NavigationPathQueryParameters3D.new()
static var _nr := NavigationPathQueryResult3D.new()
static func nav_path(world: World3D, from: Vector3, to: Vector3) -> PackedVector3Array:
	var m := world.navigation_map
	if NavigationServer3D.map_get_iteration_id(m) == 0: return PackedVector3Array([from, to])
	_nq.map = m; _nq.start_position = from; _nq.target_position = to
	_nq.path_search_max_polygons = 0                 # the default stops after 4096 polygons, short of far goals
	NavigationServer3D.query_path(_nq, _nr)
	var p := _nr.path
	return _bend(p if p.size() > 1 else PackedVector3Array([from, to]))
static func ground(world: World3D, p: Vector3, up := 3.0, down := 12.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * up, p + Vector3.DOWN * down, Defs.L_WORLD)
	var h := world.direct_space_state.intersect_ray(q)
	return h.position if h else p
