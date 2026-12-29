extends Node
## Start sequence pictures: /tmp/intro_{logo,poster}.jpg
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; var i := Intro.new(); add_child(i); var st := {"d": false}; i.done.connect(func() -> void: st.d = true)
	for t in 20: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/intro_logo.jpg", .92); i._next()
	for t in 90: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/intro_poster.jpg", .92); var e := InputEventKey.new(); e.keycode = KEY_SPACE; e.physical_keycode = KEY_SPACE; e.pressed = true; Input.parse_input_event(e)
	for t in 4: await get_tree().process_frame
	print("OK   a key skips to the menu" if st.d else "FAIL key"); get_tree().quit()
