extends Node
## Stride strips (walk, run, sprint, strafe) and close-ups of both faces: /tmp/gait.jpg, /tmp/faces.jpg. Prints how far planted feet slide.
func grab(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg(n, .93); RenderingServer.render_loop_enabled = false
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 4; Settings.v[&"weather"] = 1; Settings.v[&"daytime"] = 1
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); RenderingServer.render_loop_enabled = false; m.hud.visible = false; Match.running = false; var map = Match.world.get_node("Map")
	for s in Match.soldiers.duplicate(): s.queue_free()
	await get_tree().physics_frame
	m.set_process(false); m.command.set_process(false); m.command.set_active(false); m.command.visible = false; Events.view_changed.emit(&"soldier")
	var o: Vector3 = Defs.BASE_POS[0] * .93 + Vector3(-4, 0, -6); var rows := [["walk", Vector3(1, 0, 0), 2.2], ["run", Vector3(1, 0, 0), 4.4], ["sprint", Vector3(1, 0, 0), 6.4], ["strafe", Vector3(.7, 0, .7), 3.0]]; var men := []
	for r in 4:
		for i in 8:
			var s: Soldier = Soldier.create(r % 2, &"rifleman"); s.position = o + Vector3(i * 1.25, 0, r * 3.2); s.position.y = map.height_at(s.position.x, s.position.z); s.rotation.y = -PI / 2; Match.world.add_child(s); s.brain.process_mode = Node.PROCESS_MODE_DISABLED; s.set_physics_process(false); s.set_process(false); men.append([s, r, i])
	await get_tree().physics_frame
	for a in men:
		var s: Soldier = a[0]; var row: Array = rows[a[1]]; s.rig.set_process(false); s.rig.visible = true; s.rig.on_show = true; s.velocity = row[1] * row[2]; s.body_yaw = -PI / 2; s.sprinting = a[1] == 2; s.since_shot = 99.0; s.aim_point = s.global_position + Vector3(20, 1.5, 0); s.cmd.aim = s.aim_point; if a[1] == 3: s.cmd.ads = true; s.ads_amount = 1.0
		var worst := 0.0; var prev := {}
		for t in 160: s.rig._pose(1.0 / 60.0)
		s.rig._phase = a[2] / 8.0
		if a[2] == 0:
			for t in 120:
				s.rig._pose(1.0 / 60.0)
				for f in ["Foot.L", "Foot.R"]:
					var w: Vector3 = Basis(Vector3.UP, s.rig._yaw) * s.rig.p[f] + s.velocity * (t / 60.0)
					if prev.has(f) and w.y < .098 and prev[f].y < .098: worst = maxf(worst, Vector2(w.x - prev[f].x, w.z - prev[f].z).length() * 60.0)
					prev[f] = w
			print("%s: planted foot slides at most %.2f m/s" % [row[0], worst]); s.rig._phase = 0.0
		s.rig._pose(.0001); s.rig._gun_x = s.rig._gun_x; for t in 3: s.rig._pose(.0001)
		s.rig._apply()
	var c := Camera3D.new(); m.world.add_child(c); c.fov = 40; c.make_current(); c.look_at_from_position(o + Vector3(4.4, map.height_at(o.x, o.z) + 5.4, 19.5), o + Vector3(4.4, map.height_at(o.x, o.z) + .3, 4.4)); await grab("/tmp/gait.jpg")
	for a in men: if a[2] > 0 or a[1] > 1: a[0].visible = false
	for a in men: if a[2] == 0 and a[1] < 2: a[0].visible = true
	for r in 2:
		var s: Soldier = men[r * 8][0]; s.velocity = Vector3.ZERO; s.body_yaw = PI + (.35 if r == 0 else -.35); s.global_position = o + Vector3(r * .85, map.height_at(o.x, o.z), 0); s.aim_point = s.global_position + Vector3(0, 1.6, 20); s.reset_physics_interpolation(); for t in 90: s.rig._pose(1.0 / 60.0)
		s.rig._apply()
	var hy: float = map.height_at(o.x, o.z); c.fov = 24; c.look_at_from_position(o + Vector3(.42, hy + 1.70, 2.6), o + Vector3(.42, hy + 1.58, 0)); await grab("/tmp/faces.jpg"); get_tree().quit()
