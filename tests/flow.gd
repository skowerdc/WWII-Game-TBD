extends Node
## Checks the player flow: look, move, fire, swoop time, death, restart, menu. Prints OK or FAIL.
func ok(n: String, c: bool, extra = "") -> void: print("OK   " if c else "FAIL ", n, " ", extra)
func wait(s: float) -> void: for i in int(s * 60): await get_tree().physics_frame
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 0
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(1, 1); RenderingServer.render_loop_enabled = false; await wait(.5)
	var me: Soldier = Match.living(1)[0]; Match.issue(1, &"possess", {"unit": me}); var t := 0
	while m._swoop < 1.0 and t < 200: await get_tree().process_frame; t += 1
	ok("swoop time", absf(t / 60.0 - .5) < .06, "%.2fs" % (t / 60.0)); ok("mouse captured", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var pc: PlayerControl = m.pc; var y := pc.yaw; var e := InputEventMouseMotion.new(); e.relative = Vector2(100, 0); e.screen_relative = Vector2(100, 0); pc.get_viewport().push_input(e); 
	ok("look is immediate", absf(wrapf(pc.yaw - y, -PI, PI)) > .1, pc.yaw - y)
	Settings.v[&"sens_hip"] = 2.0; y = pc.yaw; pc.get_viewport().push_input(e); ok("sensitivity scales", absf(absf(pc.yaw - y) - .44) < .02, pc.yaw - y); Settings.v[&"sens_hip"] = 1.0
	Input.action_press(&"move_forward"); var f := 0
	while Vector2(me.velocity.x, me.velocity.z).length() < 4.0 and f < 60: await get_tree().physics_frame; f += 1
	ok("reaches run speed fast", f < 14, "%d ticks" % f); Input.action_release(&"move_forward"); f = 0
	while Vector2(me.velocity.x, me.velocity.z).length() > .2 and f < 60: await get_tree().physics_frame; f += 1
	ok("stops fast", f < 12, "%d ticks" % f)
	Input.action_press(&"ads"); await wait(.5); ok("ads", me.ads_amount > .99); var a := me.ammo; Input.action_press(&"fire"); await wait(.05); Input.action_release(&"fire"); await wait(.05); ok("fires", me.ammo < a); Input.action_release(&"ads"); await wait(.4)
	me.cooldown[0] = 0; Input.action_press(&"skill_1"); await wait(.05); Input.action_release(&"skill_1"); ok("skill 1", me.cooldown[0] > 0 or me.deployed)
	var k := InputEventAction.new(); k.action = &"sidearm"; k.pressed = true; Input.parse_input_event(k); await wait(.7); ok("pistol drawn", me.slot == 1 and me.weapon == Defs.SIDEARM[me.side], me.weapon)
	a = me.ammo; Input.action_press(&"fire"); await wait(.05); Input.action_release(&"fire"); await wait(.05); ok("pistol fires", me.ammo == a - 1, me.ammo)
	k = InputEventAction.new(); k.action = &"primary"; k.pressed = true; Input.parse_input_event(k); await wait(.8); ok("back to main weapon", me.slot == 0 and me.ammo < me.wpn.mag + 1, me.weapon)
	Input.action_press(&"skill_2"); await wait(.05); Input.action_release(&"skill_2"); ok("skill 2", me.cooldown[1] > 0)
	me.hp = 20; me.since_hit = 0; await wait(12.0); ok("small regen", is_instance_valid(me) and me.hp >= 39.0 and me.hp <= me.max_hp * .4 + 1, me.hp if is_instance_valid(me) else "dead")
	me.take_damage(500, &"torso", me.global_position + Vector3(3, 1, 0), null); await wait(2.6); ok("death returns to command", m.mode == &"command" and Match.player_soldier == null)
	ok("command camera active", m.command.camera.current)
	Match.finish(1, "test"); await wait(.5); var n0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)); await m.start(0, 2); await wait(1.0); ok("restart", Match.running and Match.living(0).size() > 5, "nodes %d then %d" % [n0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	Match.issue(0, &"possess", {"unit": Match.living(0)[0]}); await wait(.7); ok("possess after restart", m.mode == &"soldier" and m.pc.cam.current)
	m.stop_match(); m.show_menu(); await wait(.3); ok("back to menu", is_instance_valid(m.menu), "nodes %d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT)); get_tree().quit()
