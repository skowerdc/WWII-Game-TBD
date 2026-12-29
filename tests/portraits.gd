extends Node
## Renders the ten soldier portraits for the interface into ui/art/portraits.
const SIZE := 208
func _ready() -> void:
	Match.reset(0); Settings.v[&"fullscreen"] = false
	var vp := SubViewport.new(); vp.size = Vector2i(SIZE, SIZE); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.42, .48, .60); e.ambient_light_energy = 1.0; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = e; vp.add_child(we)
	var s0 := DirectionalLight3D.new(); s0.rotation_degrees = Vector3(-30, 142, 0); s0.light_color = Color(1, .84, .62); s0.light_energy = 1.9; s0.shadow_enabled = true; s0.directional_shadow_max_distance = 6.0; vp.add_child(s0)
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-20, -40, 0); rim.light_color = Color(.6, .75, 1); rim.light_energy = .9; vp.add_child(rim)
	var c := Camera3D.new(); c.fov = 16.5; vp.add_child(c); c.look_at_from_position(Vector3(.10, 1.68, -1.55), Vector3(.0, 1.655, 0)); c.make_current()
	for side in 2: for role in Defs.ROLES:
		var s: Soldier = Soldier.create(side, role); vp.add_child(s); s.brain.process_mode = Node.PROCESS_MODE_DISABLED; s.set_physics_process(false); s.body_yaw = -.35; s.aim_point = Vector3(8, 1.6, -20); s.since_shot = 99.0; s.rig.on_show = true; s.rig.set_process(false); s.rig._yaw = -.35
		for t in 60: s.rig._pose(1.0 / 60.0)
		s.rig._apply(); s.rig.gun.visible = false; for i in 5: await get_tree().process_frame
		vp.get_texture().get_image().save_png("res://ui/art/portraits/%s_%s.png" % [["us", "de"][side], role]); s.queue_free(); await get_tree().process_frame
	print("portraits done"); get_tree().quit()
