extends Node
## Shooting range: godot tests/range.tscn. Scripted poses, shots, deaths, screenshots in /tmp/range.
var pc: PlayerControl
var me: Soldier
var out := "/tmp/range"
func _ready() -> void:
	_run.call_deferred()
func shot(n: String) -> void:
	await get_tree().process_frame; await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], .9); print("shot ", n)
func wait(s: float) -> void:
	for i in int(s * 60): await get_tree().physics_frame
func box(p: Vector3, s: Vector3, c := Color(.45,.42,.36)) -> void:
	var b := StaticBody3D.new(); b.name = "wall"; var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; m.mesh = bm; var mt := StandardMaterial3D.new(); mt.albedo_color = c; m.material_override = mt; b.add_child(m)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = s; cs.shape = sh; b.add_child(cs); Match.world.add_child(b); b.global_position = p
func spawn(side: int, role: StringName, p: Vector3, yaw := 0.0) -> Soldier:
	var s := Soldier.create(side, role); s.position = p; s.rotation.y = yaw; Match.world.add_child(s)
	if s.brain: s.brain.free(); s.brain = null
	return s
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	Settings.v[&"fullscreen"] = false; Settings.v[&"gore"] = true
	Match.reset(0); var w := Node3D.new(); add_child(w); Match.world = w
	box(Vector3(0,-.5,0), Vector3(120,1,120), Color(.36,.4,.22)); box(Vector3(-1.2,.5,-6), Vector3(3,1,.4)); box(Vector3(6,1.5,-30), Vector3(8,3,1))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42,-35,0); l.shadow_enabled = true; l.light_energy = 1.2; w.add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.68,.72,.7); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.6,.65,.7); e.environment.ambient_light_energy = .7; e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; w.add_child(e)
	me = spawn(0, &"rifleman", Vector3(0,0,0)); var foes := []
	for i in 5: foes.append(spawn(1, Defs.ROLES[i], Vector3(-4 + i * 2.0, 0, -11 - i % 2), PI))
	pc = PlayerControl.new(); pc.name = "PlayerControl"; add_child(pc); pc.cam.current = true
	me.set_player(true); Match.player_soldier = me; pc.take(me); pc.pitch = -.05
	await wait(.6); await shot("idle")
	Input.action_press(&"ads"); await wait(.6); await shot("ads"); 
	for f in foes: print(f.role, " hp ", f.hp)
	Input.action_press(&"fire"); await get_tree().physics_frame; await get_tree().physics_frame; await shot("fire"); Input.action_release(&"fire"); await wait(.4)
	Input.action_release(&"ads"); Input.action_press(&"move_forward"); Input.action_press(&"sprint"); await wait(.55); await shot("sprint"); print("sprint speed ", me.velocity.length())
	Input.action_release(&"sprint"); Input.action_release(&"move_forward"); await wait(.3); me.ammo = 2; Input.action_press(&"reload"); await wait(.6); Input.action_release(&"reload"); await shot("reload")
	await wait(2.0); me.global_position = Vector3(-.6,0,-5); me.reset_physics_interpolation(); pc._crouch = true; await wait(.6); await shot("crouch")
	# side cameras
	pc.active = false; var c := Camera3D.new(); w.add_child(c); c.fov = 45; c.current = true
	pc._crouch = false; me.cmd.crouch = false; me.cmd.aim = Vector3(-.6,1.5,-60); me.global_position = Vector3(20,0,0); me.reset_physics_interpolation(); me.cmd.aim = Vector3(20,1.4,-60)
	c.look_at_from_position(Vector3(23,1.4,-1.5), Vector3(20,1,0)); await wait(.6); await shot("side_aim")
	me.cmd.ads = true; await wait(.5); c.look_at_from_position(Vector3(21.2,1.75,-1.2), Vector3(20,1.45,-.1)); await shot("side_ads"); me.cmd.ads = false
	me.cmd.move = Vector3(0,0,-1)
	for k in 4: await wait(.16); c.look_at_from_position(me.global_position + Vector3(3.4,1.2,.3), me.global_position + Vector3(0,.95,0)); await shot("run%d" % k)
	me.cmd.sprint = true; await wait(.5); c.look_at_from_position(me.global_position + Vector3(3.0,1.2,-1.6), me.global_position + Vector3(0,.95,0)); await shot("side_sprint")
	me.cmd.move = Vector3.ZERO; me.cmd.sprint = false; me.cmd.crouch = true; await wait(.7); c.look_at_from_position(me.global_position + Vector3(2.6,1.0,-1.6), me.global_position + Vector3(0,.6,0)); await shot("side_crouch")
	# damage test: Garand 1 head / 2 body / 3 limb
	for z in [[&"head", 1], [&"torso", 2], [&"arm_l", 3]]:
		var t := spawn(1, &"rifleman", Vector3(30,0,0)); var n := 0; var wp: Dictionary = Defs.WEAPONS[&"m1_garand"]
		while t.alive: t.take_damage(wp.head if z[0] == &"head" else (wp.body if z[0] == &"torso" else wp.limb), z[0], Vector3.ZERO, null); n += 1
		print("zone ", z[0], " shots ", n, " expected ", z[1])
	# real shots by aiming at each foe
	c.look_at_from_position(Vector3(3,1.6,-7), Vector3(0,.8,-12)); me.global_position = Vector3(0,0,-4); me.cmd.crouch = false; await wait(.5)
	for f in foes:
		if not f.alive: continue
		me.cmd.aim = f.rig.zones()[0][1]; me.cmd.ads = true; await wait(.4); me.cmd.aim = f.rig.zones()[0][1]; me.fire_wait = 0; me.ammo = 8; me.cmd.fire = true; await get_tree().physics_frame; await get_tree().physics_frame; me.cmd.fire = false; print("headshot on ", f.role, " alive=", f.alive)
	await wait(.25); await shot("death1"); await wait(1.6); await shot("death2")
	for i in 3: foes.append(spawn(1, &"rifleman", Vector3(-1 + i, 0, -11), PI))
	await wait(.3); Ballistics.explode(Vector3(.2,.1,-10.6), 6.5, 160, me); await wait(.08); await shot("boom1"); await wait(.5); await shot("boom2"); await wait(3.0); await shot("boom3")
	get_tree().quit()
