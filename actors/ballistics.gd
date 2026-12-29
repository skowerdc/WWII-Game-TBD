class_name Ballistics
extends RefCounted
## Bullets, explosions, sight lines and smoke. Hit zones follow the visible pose when there is one.
static var smokes: Array = []      ## {pos, r, until}
static func space() -> PhysicsDirectSpaceState3D:
	return Match.get_viewport().find_world_3d().direct_space_state
static func ray(a: Vector3, b: Vector3, mask: int, skip: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, skip)
	return space().intersect_ray(q)
static func now() -> float: return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
static func add_smoke(p: Vector3, r: float, secs: float) -> void: smokes.append({"pos": p, "r": r, "until": now() + secs})
static func in_smoke(a: Vector3, b: Vector3) -> bool:
	if smokes.is_empty(): return false
	var t := now()
	smokes = smokes.filter(func(s): return s.until > t)
	for s in smokes:
		var c := Geometry3D.get_closest_point_to_segment(s.pos, a, b)
		if c.distance_to(s.pos) < s.r * 0.8: return true
	return false
static func clear_line(a: Vector3, b: Vector3) -> bool:
	return not Weather.hides(a, b) and ray(a, b, Defs.L_WORLD).is_empty() and not in_smoke(a, b)

## Nearest zone of one soldier crossed by the ray: {t, zone, pos} or empty.
static func hit_soldier(s: Soldier, from: Vector3, dir: Vector3, reach: float) -> Dictionary:
	var c := s.global_position + Vector3.UP * 0.95
	var t0 := clampf((c - from).dot(dir), 0.0, reach)
	if (from + dir * t0).distance_squared_to(c) > 1.7: return {}
	var best := {}; var bt := reach
	for z in s.rig.zones() if s.rig and s.rig.posed else flat_zones(s):
		var pts := Geometry3D.get_closest_points_between_segments(from, from + dir * reach, z[1], z[2])
		if pts[0].distance_to(pts[1]) <= z[3]:
			var t: float = (pts[0] - from).dot(dir) - z[3] * 0.5
			if t < bt: bt = t; best = {"t": t, "zone": z[0], "pos": from + dir * maxf(t, 0.0)}
	return best
## Used when nothing is drawn (headless): [zone, a, b, radius]
static func flat_zones(s: Soldier) -> Array:
	var p := s.global_position; var e := s.eye_height(); var r := s.facing().cross(Vector3.UP) * 0.22
	var up := Vector3.UP
	return [[&"head", p + up * (e + 0.02), p + up * (e + 0.08), 0.12], [&"torso", p + up * (e - 0.65), p + up * (e - 0.28), 0.19],
		[&"arm_r", p + r + up * (e - 0.2), p + r + up * (e - 0.55), 0.07], [&"arm_l", p - r + up * (e - 0.2), p - r + up * (e - 0.55), 0.07],
		[&"leg_r", p + r * 0.5 + up * 0.1, p + r * 0.5 + up * (e - 0.7), 0.09], [&"leg_l", p - r * 0.5 + up * 0.1, p - r * 0.5 + up * (e - 0.7), 0.09]]

static func fire(shooter: Soldier, from: Vector3, muzzle: Vector3, dir: Vector3) -> void:
	var w := shooter.wpn; var reach: float = w.range
	var skip: Array[RID] = [shooter.get_rid()]
	var hit := ray(from, from + dir * reach, Defs.L_WORLD, skip)
	var stop: float = from.distance_to(hit.position) if hit else reach
	var victim: Soldier = null; var vh := {}
	for s in Match.soldiers:
		if s == shooter or not s.alive: continue
		var h := hit_soldier(s, from, dir, stop)
		if h and h.t < stop: stop = h.t; victim = s; vh = h
		elif s.side != shooter.side:
			var c := Geometry3D.get_closest_point_to_segment(s.chest_pos(), from, from + dir * stop)
			var miss := c.distance_to(s.chest_pos())
			if miss < 2.2: s.suppression = minf(1.0, s.suppression + (2.2 - miss) * 0.09 * (2.6 if shooter.power_on(&"suppress") else 1.0) * (1.4 if w.model == "lmg" else 1.0)); if s.is_player: Sfx.play(&"whiz", c)
	var end := from + dir * stop
	Fx.shot(shooter, muzzle, end); Weather.add_powder(muzzle, {"lmg": .055, "smg": .035, "sniper": .13, "pistol": .04}.get(w.model, .085))
	if victim:
		var z: StringName = vh.zone
		var dmg: float = w.head if z == &"head" else (w.body if z == &"torso" else w.limb)
		if w.model == "smg": dmg *= lerpf(1.0, 0.6, smoothstep(35.0, 100.0, stop))
		Fx.blood(vh.pos, dir, dmg, victim)
		victim.take_damage(dmg, z, from, shooter)
	elif hit:
		var col = hit.collider
		var n: Node = col
		while n and not n.has_method(&"take_damage"): n = n.get_parent()
		if n: n.take_damage(w.body, &"torso", from, shooter)
		Fx.impact(end, hit.normal, col)

static func explode(pos: Vector3, radius: float, dmg: float, owner_soldier) -> void:
	Fx.explosion(pos, radius); for i in 5: Weather.add_powder(pos + Vector3(randf_range(-4, 4), 1.4, randf_range(-4, 4)), .45)
	for s in Match.soldiers.duplicate():
		if not is_instance_valid(s) or not s.alive: continue
		var d: float = s.chest_pos().distance_to(pos)
		if d > radius * 1.9: continue
		if d < radius * 1.9: s.suppression = 1.0
		if d > radius: continue
		var open := ray(pos + Vector3.UP * 0.25, s.chest_pos(), Defs.L_WORLD).is_empty() or ray(pos + Vector3.UP * 0.25, s.eye_pos(), Defs.L_WORLD).is_empty()
		if not open and d > 1.0: continue
		var k := 1.0 - smoothstep(radius * 0.35, radius, d)
		var a := dmg * maxf(k, 0.12)
		Fx.blood(s.chest_pos(), (s.chest_pos() - pos).normalized(), a, s)
		s.take_damage(a, &"torso", pos, owner_soldier if is_instance_valid(owner_soldier) else null, true)
	for g in [&"trucks", &"destructible", &"commanders"]:
		for n in Match.get_tree().get_nodes_in_group(g):
			var d2: float = n.global_position.distance_to(pos)
			if d2 < radius + 1.5 and n.has_method(&"take_damage"): n.take_damage(dmg * (1.0 - d2 / (radius + 1.6)), &"torso", pos, owner_soldier if is_instance_valid(owner_soldier) else null)
