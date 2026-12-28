extends Node
## Plays the real game and takes screenshots in /tmp/play. Args after --: seconds to simulate before shots.
var out := "/tmp/play"
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 6: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], .9)
	print("%s fps_time=%.1fms draw=%d prim=%dk nodes=%d" % [n, Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	RenderingServer.render_loop_enabled = false
func wait(s: float) -> void: for i in int(s * 60): await get_tree().physics_frame
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out); Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 3
	var m = load("res://core/main.tscn").instantiate(); add_child(m)
	await get_tree().process_frame; await shot("menu")
	RenderingServer.render_loop_enabled = true
	await m.start(0, 1); await wait(1.0); await shot("cmd_start")
	await wait(70.0); await shot("cmd_70s")
	var mine := Match.living(0); print("men ", mine.size(), " vs ", Match.living(1).size(), " supply ", Match.sides[0].supply)
	var u: Soldier = mine[0]
	for s in mine: if s.global_position.length() < u.global_position.length(): u = s
	Match.issue(0, &"possess", {"unit": u}); await wait(.2); await shot("swoop"); await wait(1.2); await shot("sol_1")
	Input.action_press(&"move_forward"); await wait(2.0); await shot("sol_run"); Input.action_release(&"move_forward")
	Input.action_press(&"ads"); await wait(.6); await shot("sol_ads"); Input.action_release(&"ads")
	await wait(30.0); print("alive after 30s standing: ", is_instance_valid(u) and u.alive, " mode ", m.mode); await shot("later")
	for s in Match.living(0):
		if s.since_shot < 4.0: 
			Match.issue(0, &"possess", {"unit": s}); await wait(1.5); await shot("fight"); break
	var e := InputEventAction.new(); e.action = &"hq_menu"; e.pressed = true; Input.parse_input_event(e); await wait(.6); await shot("hq")
	get_tree().quit()
