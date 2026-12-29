extends Node
## Cut-out soldiers for the start poster: /tmp/pm_{name}.png
func _ready() -> void:
	Match.reset(0); Settings.v[&"fullscreen"] = false
	var vp := SubViewport.new(); vp.size = Vector2i(1500, 1500); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.25, .28, .36); e.ambient_light_energy = 1.0; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = e; vp.add_child(we)
	var k := DirectionalLight3D.new(); k.light_energy = 2.4; k.light_color = Color(1, .9, .72); k.shadow_enabled = true; k.directional_shadow_max_distance = 8.0; vp.add_child(k)
	var c := Camera3D.new(); vp.add_child(c); c.make_current()
	for a in [["gi1", 0, &"rifleman", 4.4, .10, -.95, "run"], ["gi2", 0, &"lmg", 4.4, .62, -.95, "aim"], ["gi3", 0, &"grenadier", 6.0, .35, -.95, "sprint"], ["de1", 1, &"rifleman", 0.0, 0.0, 2.2, "face"], ["de2", 1, &"rifleman", 3.0, .2, 2.0, "aim"], ["de3", 1, &"lmg", 3.0, .7, 2.0, "run"]]:
		var s: Soldier = Soldier.create(a[1], a[2]); vp.add_child(s); s.brain.process_mode = Node.PROCESS_MODE_DISABLED; s.set_physics_process(false); s.rig.on_show = true; s.rig.set_process(false)
		var yaw: float = a[5]; var f := Vector3(-sin(yaw), 0, -cos(yaw)); s.body_yaw = yaw; s.rig._yaw = yaw; s.velocity = f * a[3]; s.sprinting = a[6] == "sprint"; s.aim_point = Vector3(0, 1.62, 0) + f * 30.0; s.since_shot = 0.0 if a[6] == "aim" else 99.0
		for t in 90: s.rig._pose(1.0 / 60.0)
		s.rig._phase = a[4]; for t in 40: s.rig._pose(.0005)
		s.rig._apply(); k.rotation_degrees = Vector3(-38, 60 if a[1] == 0 else -150, 0)
		if a[6] == "face": c.fov = 13; c.look_at_from_position(Vector3(.55, 1.42, 2.6) if false else Vector3(0, 1.45, -3.0).rotated(Vector3.UP, yaw + .30), Vector3(0, 1.63, 0)); s.rig.gun.visible = false
		else: c.fov = 32; c.look_at_from_position(Vector3(0, .55, -4.0).rotated(Vector3.UP, 0.0 if a[1] == 0 else PI), Vector3(0, .98, 0))
		for i in 5: await get_tree().process_frame
		vp.get_texture().get_image().save_png("/tmp/pm_%s.png" % a[0]); s.queue_free(); await get_tree().process_frame
	print("done"); get_tree().quit()
