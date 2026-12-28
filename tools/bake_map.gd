extends Node3D
## Packs tools/gen_layout.py output into world/map_data.res and bakes world/map_nav.res.
## Run: godot --headless --path . res://tools/bake_map.tscn        (add -- nonav to skip navigation)
const IN := "/tmp/bnb/"
func _ready() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(IN + "layout.json"))
	var d := MapData.new(); d.heights = FileAccess.get_file_as_bytes(IN + "heights.f32").to_float32_array()
	for k: String in j.inst: d.instances[StringName(k)] = PackedFloat32Array(j.inst[k])
	d.bridge = j.bridge; d.water = j.water
	for p: Array in j.stream: d.stream.append(Vector2(p[0], p[1]))
	for cz in 10: for cx in 10: d.terrain.append(_chunk(d.heights, cx * 50, cz * 50))
	print("save ", ResourceSaver.save(d, GameMap.DATA, ResourceSaver.FLAG_COMPRESS))
	if not "nonav" in OS.get_cmdline_user_args(): _nav()
	get_tree().quit()

func _chunk(h: PackedFloat32Array, x0: int, z0: int) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array(); const N := GameMap.N
	for z in range(z0, z0 + 51):
		for x in range(x0, x0 + 51):
			v.append(Vector3(x - 250.0, h[z * N + x], z - 250.0))
			n.append(Vector3(h[z * N + maxi(x - 1, 0)] - h[z * N + mini(x + 1, N - 1)], 2.0, h[maxi(z - 1, 0) * N + x] - h[mini(z + 1, N - 1) * N + x]).normalized())
	for z in 50: for x in 50:
		var i := z * 51 + x; ix.append_array([i, i + 1, i + 51, i + 1, i + 52, i + 51])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(25, 60, [])
	return im.get_mesh()

func _nav() -> void:
	var t0 := Time.get_ticks_msec(); var map := GameMap.new(); map.build_collision_only()
	var geo := NavigationMeshSourceGeometryData3D.new(); var faces := PackedVector3Array(); var h := map.data.heights; const N := GameMap.N
	for z in N - 1: for x in N - 1:
		var o := Vector3(x - 250.0, 0, z - 250.0); var i := z * N + x
		if maxf(absf(o.x), absf(o.z)) > GameMap.WALL: continue
		var a := o + Vector3(0, h[i], 0); var b := o + Vector3(1, h[i + 1], 0); var c := o + Vector3(0, h[i + N], 1); var e := o + Vector3(1, h[i + N + 1], 1)
		faces.append_array([a, b, c, b, e, c])
	geo.add_faces(faces, Transform3D.IDENTITY)
	for b in map.get_children():
		if not b is StaticBody3D or b.has_meta(&"invisible"): continue
		for o: int in b.get_shape_owners():
			var s: Shape3D = b.shape_owner_get_shape(o, 0)
			if s is HeightMapShape3D: continue
			geo.add_faces(_faces(s), b.shape_owner_get_transform(o))
	var nm := NavigationMesh.new()
	nm.cell_size = 0.25; nm.cell_height = 0.25; nm.agent_radius = 0.5; nm.agent_height = 1.75; nm.agent_max_climb = 0.5; nm.agent_max_slope = 40.0
	nm.region_min_size = 10; nm.edge_max_error = 1.8; nm.edge_max_length = 0.0; nm.region_merge_size = 60; nm.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_WATERSHED
	nm.filter_low_hanging_obstacles = true; nm.filter_ledge_spans = false; nm.filter_walkable_low_height_spans = true
	NavigationServer3D.bake_from_source_geometry_data(nm, geo)
	_clean(nm)
	print("nav polys ", nm.get_polygon_count(), " in ", Time.get_ticks_msec() - t0, " ms; save ", ResourceSaver.save(nm, GameMap.NAV, ResourceSaver.FLAG_COMPRESS)); map.free()

func _faces(s: Shape3D) -> PackedVector3Array:
	if s is ConcavePolygonShape3D: return s.get_faces()
	var bm: Mesh
	if s is BoxShape3D: bm = BoxMesh.new(); bm.size = s.size
	elif s is CylinderShape3D: bm = CylinderMesh.new(); bm.height = s.height; bm.top_radius = s.radius; bm.bottom_radius = s.radius; bm.radial_segments = 8; bm.rings = 0
	elif s is ConvexPolygonShape3D: return _hull(s.points)
	return bm.get_faces()

func _hull(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array(); var c := Vector3.ZERO
	for p in pts: c += p / pts.size()
	for i in pts.size(): for j in range(i + 1, pts.size()): for k in range(j + 1, pts.size()):
		var n := (pts[j] - pts[i]).cross(pts[k] - pts[i])
		if n.length() < 1e-6: continue
		n = n.normalized(); var d := n.dot(pts[i])
		if n.dot(c) > d: n = -n; d = -d
		var hull := true
		for q in pts: if n.dot(q) > d + 0.002: hull = false; break
		if not hull: continue
		out.append_array([pts[i], pts[k], pts[j]] if (pts[j] - pts[i]).cross(pts[k] - pts[i]).dot(n) > 0 else [pts[i], pts[j], pts[k]])
	return out

## Drops the tiny polygons that make more than two edges share one map cell (the server would warn on every load).
func _clean(nm: NavigationMesh) -> void:
	var v := nm.get_vertices(); var polys: Array = []; var dropped := 0
	for i in nm.get_polygon_count(): polys.append(nm.get_polygon(i))
	for turn in 8:
		var use := {}; var bad := {}
		for i in polys.size():
			var p: PackedInt32Array = polys[i]
			for k in p.size():
				var a := Vector3i((v[p[k]] / 0.25).floor()); var b := Vector3i((v[p[(k + 1) % p.size()]] / 0.25).floor())
				var key := [a, b] if a < b else [b, a]
				if not use.has(key): use[key] = []
				use[key].append(i)
		for key: Array in use:
			if use[key].size() < 3: continue
			var best := -1; var area := INF
			for i: int in use[key]:
				var p: PackedInt32Array = polys[i]; var s := 0.0
				for k in range(1, p.size() - 1): s += (v[p[k]] - v[p[0]]).cross(v[p[k + 1]] - v[p[0]]).length()
				if s < area: area = s; best = i
			bad[best] = true
		if bad.is_empty(): break
		dropped += bad.size(); var keep: Array = []
		for i in polys.size(): if not bad.has(i): keep.append(polys[i])
		polys = keep
	nm.clear_polygons()
	for p: PackedInt32Array in polys: nm.add_polygon(p)
	print("cleaned ", dropped)
