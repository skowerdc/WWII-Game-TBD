class_name Base extends Node3D
## One side's HQ: bunker with the commander, the flag that wins the match, one machine gun nest plus one per
## defense_level, and two standing guards. Faces the middle of the map (local -Z).
const CAPTURE_TIME := 12.0
const RADIUS := 14.0
const HQ_AT := Vector3(0, 0, 13)
const MAST := Vector3(-9, 0, 19)
const NEST_AT := [[0.47, 15.0], [-0.47, 15.0], [1.45, 13.0], [-1.45, 13.0]]   ## angle from forward, distance
const GUARD_BACK := 75.0
var side := 0
var capture_progress := 0.0                      ## 0..1, by the enemy
var contested := false
var commander: Commander = null
var nests: Array = []                            ## living and empty nests; check .alive
var guards := [null, null]
var _guard_t := [0.0, 0.0]
var _tick := 0.0
var _att := 0
var _def := 0
var _cloth: Node3D
var _level := -1

static func create(p_side: int) -> Base:
	var b := Base.new(); b.side = p_side; b.name = "Base%d" % p_side
	b.position = Defs.BASE_POS[p_side]; var f := -b.position.normalized(); b.rotation.y = atan2(-f.x, -f.z)
	return b

func _ready() -> void:
	add_to_group(&"bases"); Match.sides[side].base = self
	_command_post()
	for i in NEST_AT.size():
		var n := Nest.new(); n.side = side; n.index = i; var a: float = NEST_AT[i][0]
		_prop("sandbag_arc", Vector3(sin(a), 0, -cos(a)) * NEST_AT[i][1], -a)     # not a child of the nest, so bags stop bullets
		n.position = Vector3(sin(a), 0, -cos(a)) * NEST_AT[i][1]; n.rotation.y = -a; n.position.y = _h(n.position); add_child(n); nests.append(n)
	commander = Commander.create(side); commander.position = HQ_AT + Vector3(2.2, _h(HQ_AT) + 0.02, 0.2); add_child(commander)
	AiField.block(global_transform * HQ_AT, 6.3, [global_transform * (HQ_AT + Vector3(0, 0, 7.2)), global_transform * (HQ_AT + Vector3(0, 0, 2.4))])
	for n in nests: AiField.block(n.global_position, 2.3)
	if DisplayServer.get_name() != "headless":
		_cloth = CapturePoint.flag(side, Vector2(3.4, 2.1)); add_child(_cloth)

## Ground height below a local point, in local space.
func _h(local: Vector3) -> float:
	var g := global_transform * local; var n := get_parent()
	while n:
		if n.has_method(&"height_at"): return n.height_at(g.x, g.z) - global_position.y
		for c in n.get_children(): if c.has_method(&"height_at"): return c.height_at(g.x, g.z) - global_position.y
		n = n.get_parent()
	return 0.0

func flag_pos() -> Vector3: return global_position + Vector3.UP * _h(Vector3.ZERO)

func spawn_point() -> Vector3:
	var best := Vector3.ZERO; var room := -1.0
	for i in 5:
		var l := Vector3(randf_range(6.8, 9.0) * (1.0 if randf() < 0.5 else -1.0), 0, randf_range(4.0, 12.0)); l.y = _h(l) + 0.05
		var g := global_transform * l; var d := 99.0
		for s in Match.soldiers: d = minf(d, s.global_position.distance_to(g))
		if d > room: room = d; best = g
	return best

func _physics_process(dt: float) -> void:
	if not Match.running: return
	_tick -= dt
	if _tick <= 0.0: _tick = 0.25; _count(); _guards(0.25); _defenses()
	contested = _att > 0 and _def > 0
	if _att > 0 and _def == 0: capture_progress = minf(1.0, capture_progress + dt / CAPTURE_TIME)
	elif _att == 0: capture_progress = maxf(0.0, capture_progress - dt / CAPTURE_TIME * 0.7)
	if _cloth: _cloth.position.y = lerpf(6.8, 1.6, capture_progress) + _h(Vector3.ZERO)
	if capture_progress >= 1.0: Match.finish(1 - side, "%s headquarters captured" % ["US", "German"][side])

func _count() -> void:
	_att = 0; _def = 0; var c := flag_pos()
	for s in Match.soldiers:
		if s.alive and Vector2(s.global_position.x - c.x, s.global_position.z - c.z).length_squared() < RADIUS * RADIUS:
			if s.side == side: _def += 1
			else: _att += 1

func _guards(dt: float) -> void:
	for i in 2:
		var g = guards[i]
		if is_instance_valid(g) and g.alive:
			if not g.is_player and g.order.kind == &"auto": g.order = {"kind": &"hold", "pos": _guard_pos(i), "target": null}
			continue
		_guard_t[i] -= dt
		if _guard_t[i] > 0.0 or Match.living(side).size() >= Defs.MEN_CAP or AiField.count_near(1 - side, global_position, 55.0) > 0: continue
		_guard_t[i] = GUARD_BACK
		var s := Soldier.create(side, &"rifleman"); s.set_meta(&"guard", true); s.lane = 1; s.position = _guard_pos(i) + Vector3.UP * 0.05; s.rotation.y = rotation.y
		Match.world.add_child(s); s.global_position = _guard_pos(i) + Vector3.UP * 0.05; guards[i] = s
func _guard_pos(i: int) -> Vector3:
	var l := HQ_AT + Vector3(6.4 if i == 0 else -6.4, 0, -4.2); l.y = _h(l)
	return global_transform * l

func _defenses() -> void:
	var fort := Match.has_upgrade(side, &"fortify"); var lv: int = Match.sides[side].defense_level + 1
	var safe := AiField.count_near(1 - side, global_position, 60.0) == 0
	for i in nests.size():
		nests[i].hp_cap = 260.0 if fort else 180.0
		if i < lv and not nests[i].alive and (safe or _level < lv) and AiField.now() - nests[i].died > 80.0: nests[i].man()
	_level = lv

# ---------------------------------------------------------------- building
const TENTS := [Vector3(14.5, 0, 9), Vector3(-14.5, 0, 9), Vector3(14.5, 0, 17)]
func _prop(id: String, at: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = load("res://assets/props/%s.glb" % id).instantiate()
	n.position = at + Vector3.UP * _h(at); n.rotation.y = yaw; add_child(n)
	return n

func _command_post() -> void:
	var post := _prop("bunker", HQ_AT)
	_prop("flagpole", Vector3.ZERO); _prop("radio_mast", MAST)
	for i in TENTS.size(): _prop("tent_%s" % ["us", "de"][side], TENTS[i], 0.12 * (i - 1)); AiField.block(global_transform * TENTS[i], 4.2)
	AiField.block(global_transform * MAST, 1.3)
	if DisplayServer.get_name() == "headless": return
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.78, 0.48); l.light_energy = 0.9; l.omni_range = 6.0; l.position = Vector3(0, 2.4, 0.5); post.add_child(l)

## Sandbag ring that is always there; the gun crew arrives with defense_level and can be shot.
class Nest extends Node3D:
	var side := 0
	var index := 0
	var hp := 180.0
	var hp_cap := 180.0
	var alive := false
	var died := -999.0
	var velocity := Vector3.ZERO
	var _gun := Commander.Gun.new()
	var _crew: StaticBody3D
	var _shape: CollisionShape3D
	func _ready() -> void:
		name = "Nest%d" % index; set_meta(&"aim_y", 1.22); add_to_group(&"destructible")
		_crew = StaticBody3D.new(); _crew.collision_layer = 0; _crew.collision_mask = 0; _crew.position = Vector3(0, 0, 0.1); add_child(_crew)
		_shape = CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(0.55, 1.6, 0.5); _shape.shape = s; _shape.position.y = 0.8; _crew.add_child(_shape)
		_gun.setup(self, 1.35, {"dmg": 24.0, "spread": 1.5, "reach": 85.0, "burst": 7, "rpm": 650.0, "gap": 1.3, "react": 0.8, "sound": "lmg"})
		_crew.visible = false
	func man() -> void:
		alive = true; hp = hp_cap; _crew.collision_layer = Defs.L_WORLD; _crew.visible = true
		if DisplayServer.get_name() == "headless" or _crew.get_child_count() > 1: return
		var fig := Commander.Gun.figure(_crew, side, false); fig.position.y -= 0.18
		var g := "res://assets/weapons/%s.glb" % ["bar", "mg42"][side]
		if ResourceLoader.exists(g): var w: Node3D = load(g).instantiate(); w.position = Vector3(0.08, 1.12, -0.45); _crew.add_child(w)
	func turn_to(yaw: float, dt: float) -> void: _crew.global_rotation.y = lerp_angle(_crew.global_rotation.y, yaw, minf(1.0, dt * 5.0))
	func gun_rid() -> RID: return _crew.get_rid()
	func _physics_process(dt: float) -> void: if alive and Match.running: _gun.step(dt)
	func take_damage(amount: float, _zone: StringName, _from: Vector3, attacker, _blast := false) -> void:
		if not alive: return
		hp -= amount
		if hp > 0.0: return
		alive = false; died = AiField.now(); _crew.collision_layer = 0; _crew.visible = false
		if is_instance_valid(attacker) and attacker.get("side") == 1 - side: Match.sides[1 - side].kills += 1
