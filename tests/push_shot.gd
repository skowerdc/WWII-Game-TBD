extends Node
## A right-click push seen from command view: /tmp/push.jpg
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 1; var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame; await m.start(0, 2); Weather.now = Weather.KINDS[&"clear"].duplicate()
	RenderingServer.render_loop_enabled = false; var c = m.command      # needs --fixed-fps
	for i in 120: await get_tree().physics_frame
	c.push(Defs.POINTS[3].pos); for i in 60 * 11: await get_tree().physics_frame
	c.focus_on(Defs.POINTS[3].pos + Vector3(-14, 0, -4), true); c._dist = 80.0; c._dist_goal = 80.0; c.pushed.emit("7 men pushing to the mill"); RenderingServer.render_loop_enabled = true
	for i in 6: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/push.jpg", .92); get_tree().quit()
