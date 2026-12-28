extends Node
## Base with some buildings done, from both cameras. /tmp/base
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/base/%s.jpg" % n, .92); RenderingServer.render_loop_enabled = false
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/base"); Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 3
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); RenderingServer.render_loop_enabled = false
	for s in 2:
		Match.sides[s].upgrades.assign([&"drill", &"rifles", &"trucks", &"optics", &"fortify"]); Match.sides[s].upgrade_target = &"vests"; Match.sides[s].upgrade_progress = .55
	for i in 40: await get_tree().physics_frame
	for s in 2:
		m.command.focus_on(Defs.BASE_POS[s] * 1.05, true)
		for i in 20: await get_tree().physics_frame
		await shot("base%d" % s)
	Match.issue(0, &"possess", {"unit": Match.living(0)[0]}); for i in 60: await get_tree().physics_frame
	var me = Match.player_soldier; me.global_position = Match.sides[0].base.global_transform * Vector3(0, 1, -12); m.pc.yaw = Match.sides[0].base.rotation.y + PI
	for i in 40: await get_tree().physics_frame
	await shot("ground"); get_tree().quit()
