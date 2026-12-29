extends Node3D
## Jump and vault as a strip of pictures, plus the numbers.
func _ready() -> void:
	Match.reset(0); Match.world = self
	var g := StaticBody3D.new(); var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(80, 1, 80); c.shape = b; c.position.y = -.5; g.add_child(c); add_child(g)
	var m := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(80, 80); m.mesh = p; add_child(m); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.5, .5, .42); m.material_override = mt
	var w := StaticBody3D.new(); var wc := CollisionShape3D.new(); var wb := BoxShape3D.new(); wb.size = Vector3(6, .95, .5); wc.shape = wb; w.add_child(wc); var wm := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = wb.size; wm.mesh = bm; w.add_child(wm); w.position = Vector3(0, .475, -20.0); add_child(w)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-.9, .8, 0); sun.shadow_enabled = true; add_child(sun); var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.7, .75, .8); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = .5; add_child(e)
	var cam := Camera3D.new(); cam.fov = 34; add_child(cam); cam.make_current()
	for t in [["run", 0.0, true, 36], ["still", 0.0, false, 36], ["vault", -14.0, true, 60]]:
		var s := Soldier.create(0, &"rifleman"); s.position = Vector3(0, .05, t[1]); add_child(s); s.brain.free(); s.brain = null
		await get_tree().physics_frame
		s.cmd.aim = Vector3(0, 1.4, -200); s.cmd.move = Vector3(0, 0, -1) if t[2] else Vector3.ZERO
		if t[0] == "vault": while s.global_position.z > -18.95: await get_tree().physics_frame
		else: for i in 40: await get_tree().physics_frame
		print(t[0], " start ", s.global_position, " vel ", s.velocity, " floor ", s.is_on_floor(), " move ", s.cmd.move, " phys ", s.is_physics_processing(), " alive ", s.alive)
		var strip := []; var top := 0.0; var y0 := s.global_position.y; var n := 0; var air := 0; s.cmd.jump = true
		for i in t[3]:
			await get_tree().physics_frame; if i == 12: s.cmd.jump = false
			top = maxf(top, s.global_position.y - y0); air += int(not s.is_on_floor())
			if i % (t[3] / 6) == 3:
				cam.global_position = s.global_position * Vector3(1, 0, 1) + Vector3(5.2, 1.25, .2); cam.look_at(s.global_position * Vector3(1, 0, 1) + Vector3(0, .95, 0))
				await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.crop(im.get_width(), im.get_height()); strip.append(im.get_region(Rect2i(im.get_width() / 2 - 200, 0, 400, im.get_height())))
		var out := Image.create(400 * strip.size(), strip[0].get_height(), false, strip[0].get_format()); for i in strip.size(): out.blit_rect(strip[i], Rect2i(0, 0, 400, strip[0].get_height()), Vector2i(400 * i, 0))
		out.save_jpg("/tmp/jump_%s.jpg" % t[0]); print("%s: %.2f m high, %.2f s in the air, ends at z %.1f" % [t[0], top, air / 60.0, s.global_position.z]); s.queue_free()
	print("done"); get_tree().quit()
