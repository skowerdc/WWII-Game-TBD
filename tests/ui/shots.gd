extends Node
## Builds a small battle and takes pictures of every UI screen.
## godot --path . res://tests/ui/shots.tscn --fixed-fps 60 --windowed --resolution 1600x900 -- out=/tmp/x only=cmd,hq map=1
var opt := {"out": "/tmp/ui_shots", "only": "", "map": "0"}
var world: Node3D
var cv: CommandView
var hud: Hud
var menu: MainMenu
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a: opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(opt.out)
	Settings.v[&"quality"] = int(opt.get("quality", "1"))
	Match.reset(int(opt.get("side", "0")))
	world = Node3D.new(); add_child(world); Match.world = world
	if opt.map == "1":
		var m: Node3D = load("res://world/map.gd").new(); world.add_child(m); m.call(&"build")
	else:
		var g := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(500, 500); g.mesh = p
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("6d7a45"); g.material_override = mat; world.add_child(g)
		var l := DirectionalLight3D.new(); l.rotation = Vector3(-0.9, 0.6, 0); world.add_child(l)
		var b := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = WorldBoundaryShape3D.new(); b.add_child(c); world.add_child(b)
	if Match.points.is_empty():
		for i in 5: world.add_child(CapturePoint.create(i))
	for i in 5: Match.points[i].owner_side = [0, 1, -1, 0, 1][i]; Match.points[i].progress = [-1.0, 1.0, -0.45, -1.0, 0.7][i]
	Match.running = false
	hud = Hud.new(); add_child(hud); cv = CommandView.new(); add_child(cv); hud.bind_command(cv)
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for i in 24:
		var side := i % 2; var s: Node3D = Soldier.create(side, Defs.ROLES[(i / 2) % 5]); s.set("lane", (i / 2) % 3)
		var mine: bool = side == Match.player_side
		var at := Vector3(rng.randf_range(-14, 12), 0, rng.randf_range(2, 14) if mine else rng.randf_range(-16, -8))
		at.y = cv.height(at) + 0.1; s.position = at; s.set_process(false); world.add_child(s); s.set("spotted", true); s.set("hp", rng.randf_range(25, 100))
		if s.get("brain"): s.get("brain").process_mode = Node.PROCESS_MODE_DISABLED
	var st: Match.SideState = Match.sides[Match.player_side]
	st.supply = 412; st.upgrade_target = &"vests"; st.upgrade_progress = 0.62; st.upgrades = [&"rifles"]; st.produce_left = 11.0; st.next_role = &"medic"
	st.kills = 47; st.losses = 31; Match.time_left = 1284.0
	cv.focus_on(Vector3(-2, 0, 0), true); cv.set_active(true); hud.show_mode(&"command")
	_run.call_deferred()
func want(n: String) -> bool: return opt.only == "" or n in opt.only.split(",")
func wait(t: float) -> void: await get_tree().create_timer(t, true).timeout
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_jpg("%s/%s.jpg" % [opt.out, n], 0.92); print("shot ", n, " ", im.get_size()); RenderingServer.render_loop_enabled = false
func _run() -> void:
	for i in 3: await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps 60; remove if the game gets GPU particles
	var own := cv.own_units()
	if want("cmd"): await wait(0.4); await shot("cmd")
	if want("army"):
		cv.select(own.slice(0, 7)); cv.order(&"move", Vector3(6, 0, -2)); hud.sidebar.show_tab(1)
		Events.radio_question.emit(3, "River Bridge is getting hit hard. Shift two men over from the North?", "Shift them", "Stay put"); await wait(2.0); hud.alert("Mill under attack"); await wait(0.2); await shot("army")
		hud.radio.answer(true); hud.sidebar.show_tab(0); await wait(0.2)
	if want("build"): hud.sidebar.show_tab(2); cv.select([]); await wait(0.4); await shot("build"); hud.sidebar.show_tab(0)
	if want("hq"): hud.hq.open(); await wait(0.7); await shot("hq"); hud.hq.close(); await wait(0.3)
	if want("pause"): hud.set_paused(true); await wait(0.3); await shot("pause"); hud.set_paused(false)
	if want("end"): Match.running = true; Match.finish(Match.player_side, "You captured the enemy base."); await wait(0.3); await shot("end"); hud.end.visible = false
	var pc := PlayerControl.new(); add_child(pc)
	var foes := Match.living(Match.enemy(Match.player_side))
	# name: [role index in own, ads, aim target: foe, friend or nothing, hp]
	var views := {"hip": [0, false, null, 100.0], "soldier": [1, false, null, 34.0], "ads": [0, true, null, 100.0], "ads_foe": [0, true, foes[2], 100.0], "ads_friend": [0, true, own[3], 100.0], "scope": [4, true, null, 62.0]}
	for k: String in views:
		if not want(k): continue
		var v: Array = views[k]; var s: Soldier = own[v[0]]
		Match.issue(Match.player_side, &"possess", {"unit": s}); cv.set_active(false); hud.show_mode(&"soldier")
		s.global_position = Vector3(-3, 0, 20); s.global_position.y = cv.height(s.global_position) + 0.1; pc.take(s); pc.cam.make_current()
		s.hp = v[3]
		var at: Vector3 = v[2].chest_pos() if v[2] else Vector3(9, 11 if k in ["hip", "ads"] else 1.4, -30)
		if k == "ads_friend": own[3].global_position = s.global_position + Vector3(0.6, 0, -7)
		if v[1]: Input.action_press(&"ads")
		for i in 60:
			await get_tree().process_frame
			at = v[2].chest_pos() if v[2] else at
			var d: Vector3 = at - pc.cam.global_position; pc.yaw = atan2(-d.x, -d.z); pc.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		if k == "soldier":
			s.cooldown = [7.0, 0.0]; s.ammo = 3; Events.soldier_hit.emit(s, foes[0], &"torso", 20.0)
			var g := Node3D.new(); g.add_to_group(&"grenades"); world.add_child(g); g.global_position = s.global_position + Vector3(3, 0, 2)
			hud.hint("Press Space to climb", 9); Events.radio.emit("They found the HQ. I've got men on it."); await wait(1.2)
		if k == "scope": s.active_left = 5.0
		if k == "ads": s.cooldown = [0.0, 22.0]
		await shot(k); Input.action_release(&"ads"); pc.release(); Match.issue(Match.player_side, &"release"); get_tree().call_group(&"grenades", &"queue_free"); hud.radio.clear()
	hud.show_mode(&"menu")
	menu = load("res://ui/main_menu.tscn").instantiate(); add_child(menu)
	if opt.get("menus", "1") == "0": get_tree().quit(); return
	if want("menu"): await wait(0.3); await shot("menu")
	if want("play"): menu._show(&"play"); await wait(0.3); await shot("play")
	if want("settings"):
		menu._show(&"settings")
		for i in 4: menu._settings.show_page(i); await wait(0.2); await shot("settings%d" % i)
	get_tree().quit()
