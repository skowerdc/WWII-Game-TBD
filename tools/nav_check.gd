extends Node3D
## Checks that every lane and cross path is walkable on the baked navigation mesh, both bases and all points.
func _ready() -> void:
	var map := GameMap.new(); add_child(map); map.build()
	for i in 3: await get_tree().physics_frame
	var rid := get_world_3d().navigation_map; var bad := 0
	var paths: Array = Defs.LANES + Defs.CROSS + [[Defs.BASE_POS[0], Defs.BASE_POS[1]], [Defs.BASE_POS[1], Defs.BASE_POS[0]]]
	for p: Dictionary in Defs.POINTS: for b: Vector3 in Defs.BASE_POS: paths.append([b, p.pos])
	for l: Array in paths:
		var line := 0.0; var walked := 0.0; var worst := 0.0
		for i in l.size() - 1:
			var a: Vector3 = l[i]; var b: Vector3 = l[i + 1]; a.y = map.height_at(a.x, a.z); b.y = map.height_at(b.x, b.z)
			var q := NavigationPathQueryParameters3D.new(); q.map = rid; q.start_position = a; q.target_position = b; q.path_search_max_polygons = 0
			var res := NavigationPathQueryResult3D.new(); NavigationServer3D.query_path(q, res); var r := res.path; line += a.distance_to(b)
			for k in r.size() - 1: walked += r[k].distance_to(r[k + 1])
			worst = maxf(worst, r[-1].distance_to(b) if r.size() else 999.0)
		var ok := worst < 1.5 and walked < line * 1.35
		if not ok: bad += 1
		print("%s %d pts line %.0f walked %.0f end miss %.2f" % ["OK " if ok else "BAD", l.size(), line, walked, worst])
	for id: StringName in [&"house_b", &"house_c", &"church", &"barn", &"ruin_a", &"ruin_b", &"mill"]:    # inside of open buildings, from the village
		var a: PackedFloat32Array = map.data.instances[id]; var inside := 0; @warning_ignore("integer_division") var n := a.size() / 5
		for i in n:
			var o := Vector3(a[i * 5], a[i * 5 + 1] + 0.1, a[i * 5 + 2]); var fwd := Basis(Vector3.UP, a[i * 5 + 3])
			if id == &"church": o += fwd * Vector3(3.4, 0, 0)
			var r := NavigationServer3D.map_get_path(rid, o + fwd * Vector3(0, 0, -9.0), o, true); if "v" in OS.get_cmdline_user_args(): print(id, " o ", o, " closest ", NavigationServer3D.map_get_closest_point(rid, o), " start ", r[0] if r.size() else null, " end ", r[-1] if r.size() else null)
			inside += int(r.size() > 0 and r[-1].distance_to(o) < 1.6)
		print("inside reachable ", id, " ", inside, "/", n)
	for q in [0, 4, 2]: Settings.v[&"quality"] = q; Settings.changed.emit(&"quality"); await get_tree().process_frame
	print("RESULT bad paths: ", bad); get_tree().quit(bad)
