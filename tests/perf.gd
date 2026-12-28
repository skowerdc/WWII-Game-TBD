extends Node
## Script cost per frame with a full battle, no rendering cost: godot --headless-like measuring with rigs on.
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 0
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1)
	for s in 2: while Match.living(s).size() < 20: Match.director[s].spawn(Defs.ROLES[randi() % 5], randi() % 3)
	RenderingServer.render_loop_enabled = false
	for i in 60 * 50: await get_tree().physics_frame
	print("men ", Match.soldiers.size())
	for pass_name in ["command", "soldier"]:
		if pass_name == "soldier": Match.issue(0, &"possess", {"unit": Match.living(0)[0]})
		for i in 60: await get_tree().physics_frame
		var t0 := Time.get_ticks_usec(); var n := 600
		for i in n: await get_tree().process_frame
		var all := (Time.get_ticks_usec() - t0) / 1000.0 / n
		for s in Match.soldiers: if s.rig: s.rig.set_process(false)
		t0 = Time.get_ticks_usec(); for i in n: await get_tree().process_frame
		var norig := (Time.get_ticks_usec() - t0) / 1000.0 / n
		for s in Match.soldiers: if s.brain: s.brain.set_physics_process(false)
		t0 = Time.get_ticks_usec(); for i in n: await get_tree().process_frame
		var nobrain := (Time.get_ticks_usec() - t0) / 1000.0 / n
		for s in Match.soldiers: s.set_physics_process(false)
		t0 = Time.get_ticks_usec(); for i in n: await get_tree().process_frame
		var nosol := (Time.get_ticks_usec() - t0) / 1000.0 / n
		print("%s: frame %.2f ms | rigs %.2f | brains %.2f | soldiers %.2f | rest %.2f" % [pass_name, all, all - norig, norig - nobrain, nobrain - nosol, nosol])
		for s in Match.soldiers: s.set_physics_process(true); if s.rig: s.rig.set_process(true); if s.brain: s.brain.set_physics_process(true)
	get_tree().quit()
