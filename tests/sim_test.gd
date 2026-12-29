extends Node
## Headless AI against AI, as fast as the machine allows:
##   godot --headless --fixed-fps 30 res://tests/sim_test.tscn -- runs=6 seed=1 verbose=1 limit=1800
## --fixed-fps 30 with 30 physics ticks gives one step per frame without waiting for the clock.
var runs := 1
var first_seed := 1
var verbose := true
var limit := 1800.0
var tps := 30
var root: Node3D
var results: Array = []
var ev := {}
var _t0 := 0
var _log := 0.0
var _peak := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"runs": runs = int(kv[1])
			"seed": first_seed = int(kv[1])
			"verbose": verbose = kv[1] != "0"
			"limit": limit = float(kv[1])
			"difficulty": Match.set_meta(&"level", int(kv[1]))
			"tps": tps = int(kv[1])
	Engine.physics_ticks_per_second = tps; Engine.max_physics_steps_per_frame = 1
	Events.point_captured.connect(func(id, s): ev.caps[s] += 1; _say("%s takes %s" % ["US" if s == 0 else "DE", Defs.POINTS[id].name]))
	Events.supply_delivered.connect(func(s, a): ev.supply[s] += a; ev.trucks[s] += 1)
	Events.truck_destroyed.connect(func(s, _p): ev.lost[s] += 1)
	Events.upgrade_done.connect(func(s, u): ev.ups[s] += 1; _say("%s upgrade %s" % ["US" if s == 0 else "DE", u]))
	Events.soldier_died.connect(func(s, k, _z): 
		if is_instance_valid(k) and k.get("side") == s.side: ev.tk[s.side] += 1)
	Events.match_over.connect(_over)
	_start(0)

func _say(t: String) -> void:
	if verbose: print("  [%5.1f] %s" % [(Defs.MATCH_TIME - Match.time_left) / 60.0, t])

func _start(i: int) -> void:
	seed(first_seed + i); AiField.reset(); AiField.profile = true; AiField.usec = 0
	Match.reset(Defs.US); Match.sides[0].is_ai = true; Match.sides[1].is_ai = true
	Match.time_left = limit
	if Match.has_meta(&"level"): Match.difficulty = Match.get_meta(&"level"); Match.sides[0].is_ai = false      # side 0 stands in for the player's army
	ev = {"caps": [0, 0], "supply": [0.0, 0.0], "trucks": [0, 0], "lost": [0, 0], "ups": [0, 0], "tk": [0, 0], "steps": 0}
	root = Node3D.new(); add_child(root); Match.world = root
	var map := GameMap.new(); root.add_child(map); map.build()
	for s in 2: root.add_child(Base.create(s))
	for p in Defs.POINTS: var c := CapturePoint.create(p.id); c.position.y = map.height_at(p.pos.x, p.pos.z); root.add_child(c)
	for s in 2: var d := SideDirector.new(); d.setup(s); root.add_child(d)
	if Match.has_meta(&"level"): EnemyCommander.attach(Match.director[0])
	var k := []
	for s in 2: for c in Match.director[s].get_children(): if c is EnemyCommander: k.append(c.kind)
	print("run %d seed %d  US %s  DE %s" % [i + 1, first_seed + i, k[0], k[1]])
	_t0 = Time.get_ticks_msec(); _log = 0.0
	for f in 3: await get_tree().physics_frame
	Match.running = true; Events.match_started.emit()

func _physics_process(dt: float) -> void:
	if not Match.running: return
	ev.steps += 1; _log -= dt; _peak = maxi(_peak, Match.soldiers.size())
	if _log > 0.0: return
	_log = 120.0
	if not verbose: return
	var own := ""
	for p in Match.points: own += ["-", "U", "D"][p.owner_side + 1]
	var a = Match.sides[0]; var b = Match.sides[1]
	_say("points %s men %d:%d kills %d:%d supply %d:%d stance %.2f:%.2f stuck %d" % [own, Match.living(0).size(), Match.living(1).size(), a.kills, b.kills, a.supply, b.supply, a.stance, b.stance, AiField.stuck_events])

func _over(w: int, why: String) -> void:
	var mins := (limit - Match.time_left) / 60.0; var wall := (Time.get_ticks_msec() - _t0) / 1000.0
	var a = Match.sides[0]; var b = Match.sides[1]
	print("RESULT %s (%s) %.1f min | captures %s kills %d:%d losses %d:%d friendly fire %s trucks %s lost %s supply %s upgrades %s defense %d:%d stuck %d | skills %s tactics %s | %.0f s, brains %.2f ms/tick" % [["draw", "US", "DE"][w + 1], why, mins, ev.caps, a.kills, b.kills, a.losses, b.losses, ev.tk, ev.trucks, ev.lost, ev.supply, ev.ups, a.defense_level, b.defense_level, AiField.stuck_events, AiField.skills, Squad.total, wall, AiField.usec / 1000.0 / maxf(ev.steps, 1)])
	var spots := {}
	for x in AiField.stuck_at: var k := Vector2i(roundi(x[0].x / 4.0) * 4, roundi(x[0].z / 4.0) * 4); spots[k] = spots.get(k, 0) + 1
	for k in spots: if spots[k] >= 3: print("  stuck %d times near %s" % [spots[k], k])
	results.append([w, mins]); _next.call_deferred()

func _next() -> void:
	root.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	if results.size() < runs: _start(results.size()); return
	var n := [0, 0, 0]; var t := 0.0
	for r in results: n[r[0] + 1] += 1; t += r[1]
	print("SUMMARY %d runs: US %d DE %d draw %d, mean %.1f min, most men alive %d" % [results.size(), n[1], n[2], n[0], t / results.size(), _peak])
	get_tree().quit()
