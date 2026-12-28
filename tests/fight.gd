extends Node
## Staged firefight in the village, screenshots in /tmp/fight.
var out := "/tmp/fight"
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], .92); RenderingServer.render_loop_enabled = false
func wait(s: float) -> void: for i in int(s * 60): await get_tree().physics_frame
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out); Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 3; Settings.v[&"gore"] = true
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); RenderingServer.render_loop_enabled = false
	var map = Match.world.get_node("Map"); var foes := []
	var put := func(s, x, z): s.global_position = Vector3(x, map.height_at(x, z) + .1, z); s.reset_physics_interpolation()
	var me: Soldier = Match.director[0].spawn(&"rifleman", 1); put.call(me, -19.0, 19.0)
	for i in 5: var f: Soldier = Match.director[1].spawn(Defs.ROLES[i], 1); put.call(f, -7.0 + i * 1.6, 6.0 - i * 1.5); foes.append(f); f.brain.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 3: var a: Soldier = Match.director[0].spawn(Defs.ROLES[i + 1], 1); put.call(a, -24.0 + i * 2, 15.0 - i * 4); a.brain.process_mode = Node.PROCESS_MODE_DISABLED
	Match.issue(0, &"possess", {"unit": me}); await wait(.8); var pc: PlayerControl = m.pc
	var look := func(p: Vector3): var d: Vector3 = (p - pc.cam.global_position).normalized(); pc.yaw = atan2(-d.x, -d.z); pc.pitch = asin(d.y)
	for i in 3: look.call(foes[1].chest_pos()); await wait(.1)
	await shot("hip"); Input.action_press(&"ads"); await wait(.5); look.call(foes[0].chest_pos()); await wait(.1); look.call(foes[0].chest_pos()); await wait(.1); await shot("ads")
	for f in foes.slice(0, 3):
		for k in 12:
			if not f.alive: break
			look.call(f.eye_pos() if f == foes[1] else f.chest_pos()); await wait(.05); look.call(f.eye_pos() if f == foes[1] else f.chest_pos()); await wait(.03); Input.action_press(&"fire"); await wait(.05)
			if k == 0 and f == foes[0]: await shot("fire")
			Input.action_release(&"fire"); await wait(.25)
		print(f.role, " alive ", f.alive, " ammo ", me.ammo)
	await wait(.2); await shot("down"); Input.action_release(&"ads")
	me.cmd.aim = foes[3].global_position; look.call(foes[3].global_position + Vector3.UP * .4); await wait(.1); Input.action_press(&"skill_1"); await wait(.1); Input.action_release(&"skill_1"); await wait(.7); await shot("throw"); await wait(2.65); await shot("boom"); await wait(3.0); await shot("after")
	Input.action_press(&"move_forward"); Input.action_press(&"sprint"); await wait(1.6); await shot("sprint"); Input.action_release(&"sprint"); Input.action_release(&"move_forward"); pc.pitch = -.35; await wait(3); await shot("bodies")
	pc.pitch = -.02; Input.action_press(&"ads"); await wait(.1); var k := InputEventAction.new(); k.action = &"sidearm"; k.pressed = true; Input.parse_input_event(k); await wait(1.0); await shot("pistol_ads"); Input.action_release(&"ads"); await wait(.5); await shot("pistol_hip")
	Match.issue(0, &"release"); await wait(1.5); await shot("cmd"); m.command.focus_on(Vector3.ZERO, true); await wait(.2); await shot("village")
	m.command.focus_on(Defs.BASE_POS[0], true); await wait(.2); await shot("base")
	get_tree().quit()
