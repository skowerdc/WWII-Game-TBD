extends Node
## Close-up inspection pictures of houses, props and the aim pose. /tmp/look
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/look/%s.jpg" % n, .93); RenderingServer.render_loop_enabled = false
func wait(s: float) -> void: for i in int(s * 60): await get_tree().physics_frame
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/look"); Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 4
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); RenderingServer.render_loop_enabled = false; m.hud.visible = false
	var map = Match.world.get_node("Map")
	await wait(1.0)
	for s in Match.soldiers: s.brain.process_mode = Node.PROCESS_MODE_DISABLED
	var c := Camera3D.new(); m.world.add_child(c); c.fov = 60
	Match.player_soldier = Match.soldiers[0]; m.command.set_active(false); m.command.visible = false; m.set_process(false); Events.view_changed.emit(&"soldier"); Match.player_soldier = null
	var at := func(x: float, z: float, h: float, tx: float, tz: float, th: float): c.look_at_from_position(Vector3(x, map.height_at(x, z) + h, z), Vector3(tx, map.height_at(tx, tz) + th, tz)); c.make_current()
	var spots := {"v1": [-16,18,1.7, -8,4,3], "v2": [-18,2,1.7, -30,-8,2.5], "v3": [6,16,1.7, 22,10,3], "v4": [4,-14,1.7, 16,-22,3], "v5": [18,2,1.7, 34,-6,3], "v6": [-4,22,1.7, -16,34,3], "farm": [-150,-46,1.7, -168,-66,3], "mill": [-40,206,2.2, -62,196,4], "fuel": [52,-172,2.2, 40,-192,2], "bridge": [134,96,1.7, 152,84,1], "back": [-34,26,1.7, -20,14,3], "church": [-24,-14,1.7, -12,-4,5], "lane": [-96,92,1.7, -70,68,1]}
	for k in spots: var a: Array = spots[k]; at.call(a[0], a[1], a[2], a[3], a[4], a[5]); await wait(.1); await shot(k)
	get_tree().quit()
