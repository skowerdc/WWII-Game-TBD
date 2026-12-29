extends Node
## Player commands without graphics: a right-click push, the Lt.'s orders, and men joining the player's advance.
var root: Node3D
func ok(c: bool, t: String) -> void: print(("OK   " if c else "FAIL ") + t)
func secs(t: float) -> void: for i in int(t * 30): await get_tree().physics_frame
func _ready() -> void:
	Engine.physics_ticks_per_second = 30; Engine.max_physics_steps_per_frame = 1; seed(4); AiField.reset(); Match.reset(0); Match.difficulty = 1
	Events.radio.connect(func(t): print("  radio [%d s]: %s" % [Defs.MATCH_TIME - Match.time_left, t]))
	root = Node3D.new(); add_child(root); Match.world = root; var map := GameMap.new(); root.add_child(map); map.build()
	for s in 2: root.add_child(Base.create(s))
	for p in Defs.POINTS: var c := CapturePoint.create(p.id); c.position.y = map.height_at(p.pos.x, p.pos.z); root.add_child(c)
	for s in 2: var d := SideDirector.new(); d.setup(s); root.add_child(d)
	for i in 3: await get_tree().physics_frame
	Match.running = true; Events.match_started.emit(); await secs(3.0)
	var d = Match.director[0]; print("men at start ", Match.living(0).size(), " cap ", Defs.MEN_CAP)
	Match.issue(0, &"push", {"pos": Defs.POINTS[3].pos + Vector3(8, 0, 5)}); await secs(1.5)
	ok(d.calls.size() == 1 and d.calls[0].id == 3 and d.calls[0].men.size() >= 4, "right click on the Mill sends men: %d" % (d.calls[0].men.size() if d.calls else 0))
	var t := 0.0
	while t < 110.0 and d._point(3).owner_side != 0: await secs(1.0); t += 1.0
	ok(d._point(3).owner_side == 0, "they took it after %d s" % t); await secs(18.0); ok(d.calls.is_empty(), "push is over, men back on their lanes")
	# the player walks up the middle road
	var me = null; for s in Match.living(0): if s.role == &"rifleman" and (me == null or s.global_position.distance_to(Vector3.ZERO) < me.global_position.distance_to(Vector3.ZERO)): me = s
	Match.issue(0, &"possess", {"unit": me}); me.max_hp = 9999.0; me.hp = 9999.0; await secs(5.0)
	ok(d.lt.goal != -9, "the Lt. gave an objective: %s" % d.objective_name(d.lt.goal))
	var near := []; var joined := 0; var anchored := false; var seen := {}; var ahead := 0
	for i in 90:
		var g: Vector3 = d.objective_pos(d.lt.goal if d.lt.goal != -9 else 2); var path := AiField.nav_path(root.get_world_3d(), me.global_position, g)
		var to: Vector3 = (path[1] if path.size() > 1 else g) - me.global_position; to.y = 0
		me.cmd.move = to.normalized() * (1.0 if me.global_position.distance_to(g) > 6.0 else 0.0); me.cmd.aim = me.global_position + to.normalized() * 30 + Vector3.UP * 1.4
		for c in d.calls:
			if not c.mine: continue
			joined = maxi(joined, c.men.size()); anchored = anchored or c.squad.anchor != null; seen[["march", "fix", "assault", "withdraw"][c.squad.state]] = true
			for m in c.men: near.append(m.global_position.distance_to(me.global_position)); ahead += int((m.global_position - me.global_position).dot((g - me.global_position).normalized()) > 0.0)
		await secs(1.0)
	near.sort(); ok(joined >= 3 and anchored, "men fight beside the player: up to %d, middle distance %.0f m, %d%% of the time level or ahead, phases %s" % [joined, near[near.size() / 2] if near else -1.0, 100 * ahead / maxi(1, near.size()), seen.keys()])
	Match.issue(0, &"release"); await secs(2.0); ok(true, "released"); print("points held ", Match.points_held(0), ":", Match.points_held(1)); get_tree().quit()
