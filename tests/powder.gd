extends Node
## Pictures and checks for 0.4: intro card, soldier map, fog fields, gun smoke, night sky, fuel tanks, staying put. /tmp/v04
func ok(n: String, c: bool, extra = "") -> void: print("OK   " if c else "FAIL ", n, " ", extra)
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/v04/%s.jpg" % n, .92); RenderingServer.render_loop_enabled = false
func wait(s: float) -> void: for i in int(s * 60): await get_tree().physics_frame
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; DirAccess.make_dir_recursive_absolute("/tmp/v04"); Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 4; Settings.v[&"weather"] = 1; Settings.v[&"daytime"] = 1
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); m.hud.show_brief(true); for i in 20: await get_tree().process_frame
	await shot("card"); m.hud.show_brief(false)
	await wait(2.0); var me: Soldier = Match.living(0)[2]; Match.issue(0, &"possess", {"unit": me}); await wait(1.0)
	Input.action_press(&"move_forward"); await wait(1.2); await shot("run"); Input.action_release(&"move_forward"); await wait(.5)
	# leave him: he must stay
	var p := me.global_position; Match.issue(0, &"release"); await wait(20.0); ok("stays where you left him", me.alive and me.global_position.distance_to(p) < 2.6, "%.1f m" % me.global_position.distance_to(p)); ok("goes back to work later", me.order.has("until") and me.order.until - Ballistics.now() > 120.0)
	# fuel tank
	for q in Match.living(0): if q != me: q.brain.process_mode = Node.PROCESS_MODE_DISABLED
	Match.issue(0, &"possess", {"unit": me}); await wait(1.0); var f0: Vector3 = -m.pc.cam.global_basis.z; f0.y = 0; f0 = f0.normalized()
	var t := SupplyTruck.create(1, 1, Vector3(20, 0, -14)); Match.world.add_child(t); await wait(.1); t.set_physics_process(false); t.global_position = me.global_position + f0 * 8.0 + f0.cross(Vector3.UP) * 1.5; t.rotation.y = atan2(-f0.z, f0.x); await wait(.1); var tank: Node3D = null
	for c in t.get_children(): if c is SupplyTruck.FuelTank and (tank == null or c.global_position.distance_to(me.global_position) < tank.global_position.distance_to(me.global_position)): tank = c
	ok("truck has fuel tanks", tank != null); await wait(.3); await shot("truck")
	for i in 2: tank.take_damage(50.0, &"torso", me.global_position, me)
	ok("two rifle hits blow up the truck", not t.alive); await wait(.28); await shot("boom"); await wait(3.0); t.visible = false
	# gun smoke
	m.pc.yaw = -PI * .25; m.pc.pitch = 0.0; await wait(.2)
	Weather.powder.clear(); await wait(1.0); var f: Vector3 = -m.pc.cam.global_basis.z; f.y = 0; var clear_before := not Weather.hides(me.eye_pos(), me.eye_pos() + f * 40.0)
	for i in 60: Weather.add_powder(me.global_position + f * randf_range(8, 22) + f.cross(Vector3.UP) * randf_range(-9, 9) + Vector3.UP * 1.4, .085)
	await wait(3.0); await shot("powder"); ok("smoke from 60 shots builds up", Weather.powder.size() > 5); print("murk over 30 m of firefight: %.2f, clear before: %s" % [Weather.murk(me.eye_pos(), me.eye_pos() + f * 30.0), clear_before])
	for i in 60: Weather.add_powder(me.global_position + f * randf_range(8, 22) + f.cross(Vector3.UP) * randf_range(-9, 9) + Vector3.UP * 1.4, .085)
	ok("a long firefight blinds both sides", Weather.hides(me.eye_pos(), me.eye_pos() + f * 40.0), Weather.murk(me.eye_pos(), me.eye_pos() + f * 40.0)); await wait(3.0); await shot("powder2")
	get_tree().quit()
