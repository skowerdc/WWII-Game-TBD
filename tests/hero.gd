extends Node
## Renders the menu picture from the real game: tests/hero.tscn, output /tmp/hero.jpg
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 4; Settings.v[&"show_fps"] = false
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); RenderingServer.render_loop_enabled = false; m.hud.visible = false
	var map = Match.world.get_node("Map")
	for s in Match.soldiers.duplicate(): s.queue_free()
	var put := func(side: int, role: StringName, x: float, z: float, aim: Vector3, st: String) -> Soldier:
		var s: Soldier = Soldier.create(side, role); s.position = Vector3(x, map.height_at(x, z) + .05, z); Match.world.add_child(s); s.brain.process_mode = Node.PROCESS_MODE_DISABLED
		aim.y = s.position.y + 1.4; s.cmd.aim = aim; s.cmd.crouch = st == "crouch"; s.cmd.ads = st == "ads" or st == "crouch"; s.cmd.move = Vector3.ZERO if st != "run" else (aim - s.position).normalized(); s.cmd.sprint = st == "run"; return s
	var far := Vector3(30, 0, -26)
	put.call(0, &"rifleman", -11.9, 13.4, far, "ads"); put.call(0, &"lmg", -12.6, 10.2, far, "crouch"); put.call(0, &"medic", -15.2, 9.6, far, "run"); put.call(0, &"rifleman", -9.4, 7.4, far, "crouch"); put.call(0, &"grenadier", -11.4, 15.4, far, "run")
	put.call(1, &"rifleman", 9, -8, Vector3(-13, 0, 13), "ads"); put.call(1, &"lmg", 11, -5, Vector3(-13, 0, 13), "crouch"); put.call(1, &"rifleman", 14, -11, Vector3(-13, 0, 13), "run")
	for i in 40: await get_tree().physics_frame
	var c := Camera3D.new(); m.world.add_child(c); c.fov = 52; var p := Vector3(-16.4, 0, 14.6); p.y = map.height_at(p.x, p.z) + 1.55; c.look_at_from_position(p, Vector3(-3.5, p.y + .3, 1.0)); c.make_current(); m.set_process(false); m.command.set_process(false)
	for s in Match.soldiers: if s.rig: s.rig.visible = true
	Match.player_soldier = Match.soldiers[0]; m.command.set_active(false); m.command.visible = false; Events.view_changed.emit(&"soldier")
	for i in 4: await get_tree().process_frame
	c.make_current(); Weather.hour = 19.4; Weather.kind = &"haze"; Weather.now = Weather.KINDS[&"haze"].duplicate(); Weather._light(); Match.running = false; Fx.explosion(Vector3(4, map.height_at(4, -6), -6), 8.0)
	RenderingServer.render_loop_enabled = true
	for i in 22: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/hero.jpg", .93); get_tree().quit()
