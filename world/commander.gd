class_name Commander extends StaticBody3D
## The general in his HQ. He does not leave it, he has a pistol, and losing him loses the match.
const HP := 200.0
var side := 0
var hp := HP
var max_hp := HP
var alive := true
var velocity := Vector3.ZERO
var suppression := 0.0
var since_hit := 99.0
var _gun := Gun.new()

static func create(p_side: int) -> Commander:
	var c := Commander.new(); c.side = p_side; return c

func _ready() -> void:
	name = "Commander%d" % side; add_to_group(&"commanders")
	collision_layer = Defs.L_WORLD; collision_mask = 0; set_meta(&"aim_y", 1.4)
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = 0.28; s.height = 1.8; c.shape = s; c.position.y = 0.9; add_child(c)
	Match.sides[side].commander = self
	_gun.setup(self, 1.5, {"dmg": 34.0, "spread": 1.8, "reach": 45.0, "burst": 1, "gap": 0.7, "react": 0.9, "sound": "smg"})
	if DisplayServer.get_name() != "headless": Gun.figure(self, side, true)

func eye_pos() -> Vector3: return global_position + Vector3.UP * 1.62
func chest_pos() -> Vector3: return global_position + Vector3.UP * 1.25

func _physics_process(dt: float) -> void:
	since_hit += dt
	if not alive or not Match.running: return
	if since_hit > 12.0: hp = minf(max_hp, hp + 4.0 * dt)
	_gun.step(dt)

func take_damage(amount: float, _zone: StringName, _from: Vector3, attacker, blast := false) -> void:
	if not alive: return
	if blast: amount *= 0.5                          # concrete all round
	if Match.has_upgrade(side, &"fortify"): amount *= 0.7
	hp -= amount; since_hit = 0.0
	if hp > 0.0: return
	alive = false; collision_layer = 0
	if is_instance_valid(attacker) and attacker.get("side") == 1 - side: Match.sides[1 - side].kills += 1
	var t := create_tween(); t.tween_property(self, "rotation:x", PI / 2, 0.45).set_ease(Tween.EASE_IN)
	Match.finish(1 - side, "%s commander killed" % ["US", "German"][side])

## A fixed gun with an eye: used by the commander and by the machine gun nests.
class Gun extends RefCounted:
	var o: Node3D
	var h := 1.5
	var k := {}
	var target = null
	var _t := 0.0
	var _react := 0.0
	var _left := 0
	var _wait := 0.0
	func setup(owner_: Node3D, eye: float, spec: Dictionary) -> void: o = owner_; h = eye; k = spec
	func step(dt: float) -> void:
		_t -= dt; _react -= dt; _wait -= dt
		if _t <= 0.0: _t = 0.3; _find()
		if target == null or not is_instance_valid(target) or not target.alive: _left = 0; return
		var v: Vector3 = target.global_position - o.global_position
		if o.has_method(&"turn_to"): o.turn_to(atan2(-v.x, -v.z), dt)
		elif o.is_inside_tree(): o.global_rotation.y = lerp_angle(o.global_rotation.y, atan2(-v.x, -v.z), minf(1.0, dt * 6.0))
		if _react > 0.0 or _wait > 0.0: return
		if _left <= 0: _left = int(k.burst)
		_left -= 1; _wait = 60.0 / float(k.get("rpm", 500.0)) if _left > 0 else float(k.gap) * randf_range(0.8, 1.4)
		_shoot()
	func eye() -> Vector3: return o.global_position + Vector3.UP * h
	func _rids() -> Array[RID]:
		var r: Array[RID] = []
		if o is CollisionObject3D: r.append(o.get_rid())
		elif o.has_method(&"gun_rid"): r.append(o.gun_rid())
		return r
	func _find() -> void:
		var old = target; target = null; var best: float = k.reach
		for s in Match.soldiers:
			if s.side == o.side or not s.alive: continue
			var d: float = s.global_position.distance_to(o.global_position)
			if d < best and Ballistics.ray(eye(), s.chest_pos(), Defs.L_WORLD, _rids()).is_empty() and not Ballistics.in_smoke(eye(), s.chest_pos()): best = d; target = s
		if target != null and target != old: _react = float(k.react) * randf_range(0.7, 1.4)
	func _shoot() -> void:
		var from := eye(); var dir: Vector3 = (target.chest_pos() - from).normalized()
		var sp := deg_to_rad(k.spread); dir = (dir + Vector3(randfn(0, sp), randfn(0, sp * 0.7), randfn(0, sp)) * 0.6).normalized()
		from += dir * 0.5
		var hit := Ballistics.ray(from, from + dir * float(k.reach) * 1.3, Defs.L_WORLD, _rids())
		var stop: float = from.distance_to(hit.position) if hit else float(k.reach) * 1.3
		var who: Soldier = null; var z := {}
		for s in Match.soldiers:
			if not s.alive: continue
			var x := Ballistics.hit_soldier(s, from, dir, stop)
			if x and x.t < stop: stop = x.t; who = s; z = x
		if who and who.side == o.side: _wait = 0.5; return       # never through our own men
		var end := from + dir * stop
		if Fx.has_method(&"tracer"): Fx.call(&"tracer", from, end)
		Sfx.shot(self, [&"bar", &"mg42"][o.side] if k.sound == "lmg" else [&"m1911a1", &"p38"][o.side], from)
		target.suppression = minf(1.0, target.suppression + 0.06)
		if who == null: return
		Fx.blood(z.pos, dir, k.dmg, who)
		who.take_damage(float(k.dmg) * (3.0 if z.zone == &"head" else (1.0 if z.zone == &"torso" else 0.65)), z.zone, from, o)
		if not who.alive: Match.sides[o.side].kills += 1

	## A still figure, posed by turning the arm bones of the soldier model.
	static func figure(parent: Node3D, side: int, pistol: bool) -> Node3D:
		var path := "res://assets/soldiers/%s_%s.glb" % [["us", "de"][side], "rifleman" if pistol else "lmg"]
		var n: Node3D = load(path).instantiate(); parent.add_child(n)
		for sk in n.find_children("*", "Skeleton3D", true, false):
			aim_arm(sk, "R", Vector3(-0.05, -0.12, -1.0)); aim_arm(sk, "L", Vector3(0.45, -0.25, -0.85) if not pistol else Vector3(-0.25, -1.0, -0.1))
			var gp := "res://assets/weapons/%s.glb" % Defs.SIDEARM[side]
			if pistol and ResourceLoader.exists(gp):
				var b: int = sk.find_bone("Hand.R"); if b < 0: b = sk.find_bone("Hand_R")
				var g: Node3D = load(gp).instantiate(); sk.add_child(g); g.position = sk.get_bone_global_pose(b).origin + Vector3(-0.005, -0.01, -0.09)
		return n
	static func aim_arm(sk: Skeleton3D, s: String, dir: Vector3) -> void:
		var up := sk.find_bone("UpperArm." + s); if up < 0: up = sk.find_bone("UpperArm_" + s)
		var lo := sk.find_bone("LowerArm." + s); if lo < 0: lo = sk.find_bone("LowerArm_" + s)
		if up < 0 or lo < 0: return
		var a := sk.get_bone_global_rest(up); var b := sk.get_bone_global_rest(lo)
		var turn := Quaternion((b.origin - a.origin).normalized(), dir.normalized())
		var par := sk.get_bone_parent(up); var pb := sk.get_bone_global_rest(par).basis if par >= 0 else Basis.IDENTITY
		sk.set_bone_pose_rotation(up, (pb.inverse() * Basis(turn) * a.basis).get_rotation_quaternion())
