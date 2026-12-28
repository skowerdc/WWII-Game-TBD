extends "res://tests/range.gd"
## Close views of the aim pose for every weapon. /tmp/ads
func _run() -> void:
	out = "/tmp/ads"; DirAccess.make_dir_recursive_absolute(out); Settings.v[&"fullscreen"] = false
	Match.reset(0); var w := Node3D.new(); add_child(w); Match.world = w; box(Vector3(0,-.5,0), Vector3(120,1,120), Color(.36,.4,.22))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42,-35,0); l.shadow_enabled = true; w.add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.68,.72,.7); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.75,.78,.8); w.add_child(e)
	var c := Camera3D.new(); w.add_child(c); c.fov = 32; c.current = true
	pc = PlayerControl.new(); add_child(pc)
	for side in 2:
		for r in ([&"rifleman", &"lmg", &"medic", &"pistol"] if side == 0 else [&"lmg", &"medic", &"sniper", &"pistol"]):
			me = spawn(side, r if r != &"pistol" else &"rifleman", Vector3.ZERO); me.is_player = true
			if r == &"pistol": me.switch_to(1)
			me.cmd.aim = Vector3(0, 1.62, -60); me.cmd.ads = true; c.make_current(); await wait(.9)
			var id := "%d_%s" % [side, r]
			c.look_at_from_position(Vector3(1.9,1.75,-.5), Vector3(0,1.45,-.3)); await shot(id + "_r")
			c.look_at_from_position(Vector3(.35,1.95,1.7), Vector3(.05,1.5,-.2)); await shot(id + "_b")
			c.fov = 14; c.look_at_from_position(Vector3(.5,1.72,1.5), Vector3(.08,1.55,-.1)); await shot(id + "_z"); c.fov = 32
			c.look_at_from_position(Vector3(-1.2,1.7,-1.5), Vector3(0,1.5,-.2)); await shot(id + "_f")
			me.cmd.ads = false; await wait(.6); c.look_at_from_position(Vector3(1.9,1.75,-.5), Vector3(0,1.4,-.3)); await shot(id + "_h")
			print(id, " rig ", me.rig.visible, " posed ", me.rig.posed, " at ", me.global_position, " alive ", me.alive); me.free()
	get_tree().quit()
