extends Node
## Settings screen picture: /tmp/set.jpg
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.v[&"fullscreen"] = false
	var m = load("res://core/main.tscn").instantiate(); add_child(m); for i in 10: await get_tree().process_frame
	m.menu._show(&"settings"); for i in 25: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/set.jpg", .92); 
	m.menu.emit_signal(&"start", 0, 1); var t := 0
	while (m.hud == null or not m.hud.brief.visible) and t < 400: await get_tree().process_frame; t += 1
	for i in 15: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/brief.jpg", .92); print("OK opens and pauses " if get_tree().paused and m.hud.brief.visible else "FAIL opens")
	var tap := func() -> void:
		for on in [true, false]: var e := InputEventKey.new(); e.physical_keycode = KEY_F1; e.keycode = KEY_F1; e.pressed = on; Input.parse_input_event(e)
	tap.call(); for i in 3: await get_tree().process_frame
	print("OK F1 closes " if not get_tree().paused and not m.hud.brief.visible else "FAIL F1 closes"); tap.call(); for i in 3: await get_tree().process_frame
	print("OK F1 opens " if get_tree().paused and m.hud.brief.visible else "FAIL F1 opens"); m.hud.brief._go.pressed.emit(); for i in 3: await get_tree().process_frame
	print("OK button " if not get_tree().paused else "FAIL button"); get_tree().quit()
