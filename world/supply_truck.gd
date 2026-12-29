class_name SupplyTruck extends AnimatableBody3D
## Brings supply from a held point to its HQ along the lane road. Can be shot up on the way.
const SPEED := 7.5
const HP := 250.0
var side := 0
var lane := 1
var hp := HP
var max_hp := HP
var alive := true
var load_amount := 40.0
var velocity := Vector3.ZERO
var _d := 0.0                                    ## metres along the lane
var _speed := 0.0
var _blocked_t := 0.0
var _look := 0.0
var _hold := false
var _wheels: Array = []
var _y := 0.0
var _own: Array[RID] = []
var _motor: AudioStreamPlayer3D = null

static func create(p_side: int, p_lane: int, from: Vector3) -> SupplyTruck:
	var t := SupplyTruck.new(); t.side = p_side; t.lane = p_lane; t._d = AiField.lane_at(p_lane, from)
	if Match.has_upgrade(p_side, &"trucks"): t.load_amount *= 1.25
	t.position = AiField.lane_point(p_lane, t._d) + Vector3.UP * from.y; t._y = from.y
	return t

func _ready() -> void:
	name = "Truck%d_%d" % [side, get_index()]
	add_to_group(&"trucks"); sync_to_physics = false
	collision_layer = Defs.L_WORLD; collision_mask = 0; set_meta(&"aim_y", 1.4)
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(2.1, 1.9, 5.8); c.shape = b; c.position.y = 1.45; add_child(c)
	var dir := _dir(); rotation.y = atan2(-dir.x, -dir.z)
	Match.trucks.append(self)
	if DisplayServer.get_name() != "headless": _visuals(); _motor = Sfx.engine(self)
	_tanks(); reset_physics_interpolation.call_deferred()

func _exit_tree() -> void: Match.trucks.erase(self)

func _dir() -> Vector3:
	var s := -1.0 if side == 0 else 1.0
	var v := AiField.lane_point(lane, _d + s * 5.0) - AiField.lane_point(lane, _d)
	return v.normalized() if v.length() > 0.1 else Vector3(-1, 0, 1).normalized() * (1.0 if side == 0 else -1.0)

func _physics_process(dt: float) -> void:
	if not alive: return
	var s := -1.0 if side == 0 else 1.0
	var remain := _d if side == 0 else AiField.lane_len(lane) - _d
	if remain < 11.0: _deliver(); return
	if _own.is_empty(): _own.append(get_rid()); for c in get_children(): if c is FuelTank: _own.append(c.get_rid())
	var dir := _dir()
	_look -= dt
	if _look <= 0.0:                                 # wait a moment for men on the road
		_look = 0.25; _hold = false
		for m in Match.soldiers:
			var v: Vector3 = m.global_position - global_position; v.y = 0.0
			var a := v.dot(dir)
			if a > 1.0 and a < 8.0 and absf(v.dot(Vector3(-dir.z, 0, dir.x))) < 1.6: _hold = true; break
	_blocked_t = _blocked_t + dt if _hold else maxf(_blocked_t - dt * 0.5, 0.0)
	var top := SPEED * (1.5 if Match.has_upgrade(side, &"trucks") else 1.0)
	if _hold: top = 0.0 if _blocked_t < 2.5 else 1.5
	_speed = move_toward(_speed, top, (3.0 if top > _speed else 9.0) * dt)
	_d += s * _speed * dt
	var p := AiField.lane_point(lane, _d)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, _y + 3.0, p.z), Vector3(p.x, _y - 6.0, p.z), Defs.L_WORLD, _own)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h: _y = lerpf(_y, h.position.y, minf(1.0, dt * 8.0))
	p.y = _y; velocity = dir * _speed
	global_position = global_position.lerp(p, minf(1.0, dt * 6.0)) if global_position.distance_to(p) < 6.0 else p
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 3.0))
	if _motor: _motor.pitch_scale = lerpf(.8, 1.25, clampf(_speed / SPEED, 0.0, 1.4)); if not alive: _motor.stop()
	for w in _wheels: w.rotate_object_local(Vector3.LEFT, _speed * dt / 0.48)

## Red fuel tank on each side behind the cab. Three rifle hits and the whole truck goes up.
class FuelTank extends AnimatableBody3D:
	var truck: SupplyTruck
	var hp := 90.0
	func take_damage(amount: float, zone: StringName, from: Vector3, attacker, blast := false) -> void:
		hp -= amount; Fx.leak(global_position)
		if hp <= 0.0 and is_instance_valid(truck): truck.boom = 7.5; truck.take_damage(9999.0, zone, from, attacker, blast)
var boom := 5.0
func _tanks() -> void:
	for x in [-1.0, 1.0]:
		var t := FuelTank.new(); t.truck = self; t.sync_to_physics = false; t.collision_layer = Defs.L_WORLD; t.collision_mask = 0; t.position = Vector3(1.10 * x, 1.0, -.55); add_child(t)
		var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(.72, .72, 1.35); c.shape = b; t.add_child(c)
		if DisplayServer.get_name() == "headless": continue
		var red := StandardMaterial3D.new(); red.albedo_color = Color(.86, .035, .02); red.roughness = .35; red.metallic = .1; red.emission_enabled = true; red.emission = Color(.45, .01, .0); red.emission_energy_multiplier = .55
		var dark := StandardMaterial3D.new(); dark.albedo_color = Color(.05, .05, .05); dark.roughness = .6
		var m := MeshInstance3D.new(); var y := CylinderMesh.new(); y.top_radius = .29; y.bottom_radius = .29; y.height = 1.2; y.radial_segments = 14; y.rings = 1; m.mesh = y; m.material_override = red; m.rotation.x = PI / 2; t.add_child(m)
		for z in [-.36, .36]: var r := MeshInstance3D.new(); var q := CylinderMesh.new(); q.top_radius = .305; q.bottom_radius = .305; q.height = .07; q.radial_segments = 14; q.rings = 1; r.mesh = q; r.material_override = dark; r.rotation.x = PI / 2; r.position.z = z; t.add_child(r)
		var cap := MeshInstance3D.new(); var k := CylinderMesh.new(); k.top_radius = .06; k.bottom_radius = .06; k.height = .1; k.radial_segments = 8; cap.mesh = k; cap.material_override = dark; cap.position = Vector3(0, .32, -.18); t.add_child(cap)

func _deliver() -> void:
	alive = false; Events.supply_delivered.emit(side, load_amount); queue_free()

func take_damage(amount: float, _zone: StringName, _from: Vector3, attacker, _blast := false) -> void:
	if not alive: return
	hp -= amount
	if hp > 0.0: return
	alive = false; Match.trucks.erase(self); if _motor: _motor.stop()
	collision_layer = 0; for c in get_children(): if c is FuelTank: c.collision_layer = 0
	Events.truck_destroyed.emit(side, global_position)
	Ballistics.explode.call_deferred(global_position + Vector3.UP * 0.8, boom, 110.0, attacker if is_instance_valid(attacker) else null)
	for m in find_children("*", "MeshInstance3D", true, false):
		var burnt := StandardMaterial3D.new(); burnt.albedo_color = Color(0.06, 0.055, 0.05); burnt.roughness = 1.0; m.material_override = burnt
	get_tree().create_timer(40.0).timeout.connect(queue_free)

func _visuals() -> void:
	var n: Node3D = load("res://assets/props/truck_%s.glb" % ["us", "de"][side]).instantiate(); add_child(n)
	for b in n.find_children("*", "StaticBody3D", true, false): b.free()
	_wheels = n.find_children("Wheel*", "Node3D", true, false)
