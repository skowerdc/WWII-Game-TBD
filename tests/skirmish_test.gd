extends Node3D
## Weapons and brains only: equal squads of 8 meet on a mirrored field, no map, no economy. Shows whether one side is stronger.
##   godot --headless --fixed-fps 30 res://tests/skirmish_test.tscn -- rounds=20 seed=1
var rounds := 20
var first_seed := 9
var n := 0
var t := 0.0
var wins := [0, 0, 0]
var kills := [0, 0]
var boxes: Node3D
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): 
		if a.begins_with("rounds="): rounds = int(a.split("=")[1])
		elif a.begins_with("seed="): first_seed = int(a.split("=")[1])
	Engine.physics_ticks_per_second = 30; seed(first_seed); AiField.reset(); Match.reset(0); Match.world = self
	_box(self, Vector3(400, 2, 400), Vector3(0, -1, 0))
	_round()
func _box(p: Node, size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.position = at; b.add_child(c); p.add_child(b)
func _round() -> void:
	for s in Match.soldiers.duplicate(): s.queue_free()
	for g in get_tree().get_nodes_in_group(&"grenades"): g.queue_free()
	Match.soldiers.clear(); if boxes: boxes.queue_free()
	await get_tree().physics_frame
	boxes = Node3D.new(); add_child(boxes)
	for i in 9: var p := Vector3(randf_range(-35, 35), 0.5, randf_range(3, 50)); _box(boxes, Vector3(3, 1.05, 0.6), p); _box(boxes, Vector3(3, 1.05, 0.6), Vector3(-p.x, 0.5, -p.z))
	var first := n % 2; t = 0.0                       # take turns in who is created first
	for k in 2: for i in 8:
		var side := (first + k) % 2; var z := 60.0 if side == 0 else -60.0; if n % 4 > 1: z = -z
		var s := Soldier.create(side, SideDirector.START_SQUAD[i]); s.position = Vector3(i * 4.0 - 14.0, 0.05, z); s.rotation.y = 0.0 if z > 0 else PI
		add_child(s); s.brain.goal = Vector3(0, 0, 0); s.brain.goal_radius = 12.0; s.brain.pushing = true; s.brain.face_dir = Vector3(0, 0, -signf(z))
	Match.running = true
func _physics_process(dt: float) -> void:
	if not Match.running: return
	t += dt; var a := Match.living(0).size(); var b := Match.living(1).size()
	if a > 0 and b > 0 and t < 150.0: return
	Match.running = false; wins[2 if a == b else (0 if a > b else 1)] += 1; kills[0] += 8 - b; kills[1] += 8 - a; n += 1
	if n < rounds: _round(); return
	print("%d skirmishes: US won %d, Germany %d, even %d; losses US %d Germany %d" % [n, wins[0], wins[1], wins[2], kills[1], kills[0]]); get_tree().quit()
