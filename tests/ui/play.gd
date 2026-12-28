extends Node
## Starts the real game, plays a little with fake keys and saves pictures. Run with --fixed-fps 60.
var out := "/tmp/ui_play"
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92); print("shot ", n); RenderingServer.render_loop_enabled = false
func tap(k: int) -> void:
	for d in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = d; Input.parse_input_event(e)
func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps 60; remove if the game gets GPU particles
	DirAccess.make_dir_recursive_absolute(out)
	for a in OS.get_cmdline_user_args(): if a.begins_with("speed="): Engine.time_scale = float(a.substr(6))
	var g: Node = load("res://core/main.tscn").instantiate(); add_child(g); await wait(0.5); await shot("0_menu")
	g.call(&"start", 0, 1)
	while not Match.running: await get_tree().process_frame
	await wait(3.0); await shot("1_base"); await wait(50.0)
	var cv: CommandView = g.get("command"); var hud: Hud = g.get("hud")
	cv.select(cv.own_units()); var c := cv.own_units()
	if c: cv.focus_on(c[0].global_position)
	await wait(1.5); await shot("2_field")
	tap(KEY_F); await wait(0.25); await shot("3_swoop"); await wait(2.0); await shot("4_soldier"); print("mode ", g.get("mode"), " mouse ", Input.mouse_mode)
	tap(KEY_TAB); await wait(0.8); await shot("5_hq"); print("mouse ", Input.mouse_mode); tap(KEY_TAB); await wait(0.5)
	tap(KEY_F); await wait(1.5); await shot("6_back"); print("mode ", g.get("mode"))
	hud.quit_to_menu.emit(); await wait(1.0); await shot("7_menu"); get_tree().quit()
