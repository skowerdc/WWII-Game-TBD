class_name Grenade
extends Node3D
## Hand grenades, smoke and rifle grenades. Own integrator, so AI can predict the arc.
var vel := Vector3.ZERO
var fuse := 3.2
var kind: StringName = &"frag"
var thrower = null
var contact := false
var _spin := Vector3.ZERO
const G := 9.8
static func throw_hand(s: Soldier, k: StringName) -> void:
	var from := s.eye_pos() + s.aim_dir() * 0.4 + Vector3.UP * 0.1
	var to := s.aim_point; var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var d := clampf(flat.length(), 3.0, 34.0)
	var v := sqrt(d * G) * lerpf(.8, .945, clampf(d / 30.0, 0, 1))
	var g := Grenade.new(); g.kind = k; g.thrower = s
	var dir := flat.normalized() if flat.length() > 0.1 else s.facing()
	g.vel = (dir + Vector3.UP * (0.9 + clampf((to.y - from.y) / d, -0.3, 0.8))).normalized() * v + s.velocity * 0.3
	g.fuse = 3.4 if k == &"frag" else 2.0
	g._launch(from)
	if s.rig: s.rig.on_throw()
	Sfx.play(&"throw", from)
static func launch_rifle(s: Soldier, wobble: float) -> void:
	var g := Grenade.new(); g.kind = &"rifle_grenade"; g.thrower = s; g.contact = true; g.fuse = 6.0
	var from := s.eye_pos() + s.aim_dir() * 0.8
	var v := 46.0; var to := s.aim_point - from; var x := Vector2(to.x, to.z).length()
	var a := s.aim_dir()
	var disc := pow(v, 4) - G * (G * x * x + 2 * to.y * v * v)
	if disc > 0 and x > 1.0:
		var ang := atan((v * v - sqrt(disc)) / (G * x))
		a = (Vector3(to.x, 0, to.z).normalized() * cos(ang) + Vector3.UP * sin(ang))
	a = a.rotated(Vector3.UP, deg_to_rad(randf_range(-wobble, wobble)))
	g.vel = a * v; g._launch(from)
	if s.rig: s.rig.on_fire()
	Sfx.play(&"launcher", from)
func _launch(from: Vector3) -> void:
	(Match.world if Match.world else Match.get_tree().current_scene).add_child(self)
	global_position = from; add_to_group(&"grenades")
	reset_physics_interpolation()
	_spin = Vector3(randf_range(-12, -6), randf_range(-3, 3), 0) if not contact else Vector3.ZERO
	if DisplayServer.get_name() == "headless": return
	var id := "rifle_grenade" if contact else ("smoke" if kind == &"smoke" else ("frag_us" if thrower.side == 0 else "frag_de"))
	var path := "res://assets/weapons/%s.glb" % id
	if ResourceLoader.exists(path): add_child(load(path).instantiate())
	else:
		var m := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.05; sp.height = 0.1; m.mesh = sp; add_child(m)
func _physics_process(dt: float) -> void:
	fuse -= dt
	vel.y -= G * dt
	var a := global_position; var b := a + vel * dt
	var hit := Ballistics.ray(a, b, Defs.L_WORLD)
	if contact and hit.is_empty():
		for s in Match.soldiers:
			if s != thrower and s.alive and Geometry3D.get_closest_point_to_segment(s.chest_pos(), a, b).distance_to(s.chest_pos()) < 0.5: hit = {"position": s.chest_pos(), "normal": Vector3.UP}; break
	if hit:
		global_position = hit.position + hit.normal * 0.05
		if contact: _go(); return
		vel = vel.bounce(hit.normal) * (0.24 if absf(hit.normal.y) > 0.6 else 0.45)
		if vel.length() > 1.5: Sfx.play(&"clink", global_position)
		_spin *= 0.5
		if vel.length() < 0.6: vel = Vector3.ZERO; _spin = Vector3.ZERO
	else: global_position = b
	if contact and vel.length() > 1: look_at(global_position + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
	else: rotate_object_local(Vector3.RIGHT, _spin.x * dt)
	if fuse <= 0.0: _go()
func _go() -> void:
	if kind == &"smoke": Ballistics.add_smoke(global_position + Vector3.UP, 5.5, 16.0); Fx.smoke_cloud(global_position, 5.5, 16.0)
	elif contact: Ballistics.explode(global_position, 5.0, 125.0, thrower)
	else: Ballistics.explode(global_position, 6.5, 160.0, thrower)
	queue_free()
