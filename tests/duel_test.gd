extends Node3D
## How long does an AI soldier need to kill a man who just stands there? 24 pairs at once, on flat ground, no cover.
##   godot --headless --fixed-fps 60 res://tests/duel_test.tscn -- difficulty=1
var t := 0.0
var pairs := []
var plan := []
var diff := 1
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("difficulty="): diff = int(a.split("=")[1])
	Match.reset(0); Match.world = self; Match.difficulty = diff; seed(5)
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(1800, 2, 1200); c.shape = x; c.position.y = -1.0; b.add_child(c); add_child(b)
	for r in Defs.ROLES: for d in [20.0, 40.0, 70.0]: plan.append([r, d, 0]); plan.append([r, d, 1])
	print("difficulty %d: seconds from standing in plain sight to dead" % diff)
	_next()
func _next() -> void:
	if plan.is_empty(): get_tree().quit(); return
	for p in pairs: for s in [p[0], p[1]]: if is_instance_valid(s): s.queue_free()
	for g in get_tree().get_nodes_in_group(&"grenades"): g.queue_free()
	Match.soldiers.clear(); await get_tree().physics_frame; pairs.clear(); t = 0.0
	for i in 24:
		var o := Vector3((i % 6) * 300.0 - 750.0, 0.05, (i / 6) * 300.0 - 400.0)
		var a := Soldier.create(plan[0][2], plan[0][0]); var v := Soldier.create(1 - plan[0][2], &"rifleman")
		a.position = o; v.position = o + Vector3(0, 0, -plan[0][1]); add_child(a); add_child(v)
		v.brain.queue_free(); v.brain = null
		pairs.append([a, v, -1.0])
	for p in pairs: assert(p[0].alive and p[1].alive)
	Match.running = true
func _physics_process(dt: float) -> void:
	if not Match.running or pairs.is_empty(): return
	t += dt; var left := 0
	for p in pairs:
		if p[2] < 0.0:
			if not is_instance_valid(p[1]) or not p[1].alive:
				p[2] = t
				if is_instance_valid(p[1]) and (p[1].last_attacker != p[0] or p[1].global_position.y < -1.0): push_error("bad sample: not killed by his opponent")
			else: left += 1
	if left > 0 and t < 40.0: return
	var d := pairs.map(func(p): return p[2] if p[2] >= 0.0 else 40.0); d.sort(); var m := 0.0
	for x in d: m += x / d.size()
	print("%-10s %s %3.0f m  mean %5.1f  fastest %4.1f  median %4.1f  slowest %4.1f  alive after 40 s: %d" % [plan[0][0], ["US", "DE"][plan[0][2]], plan[0][1], m, d[0], d[d.size() / 2], d[-1], left])
	Match.running = false; plan.pop_front(); _next()
