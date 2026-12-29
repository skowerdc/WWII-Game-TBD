extends Node
## Pictures of one staged fight at different hours and in different weather: /tmp/sky/{name}_{eye,cmd}.jpg. Pick sets with -- shots=a,b q=2
var m; var map
const SETS := {"gold": [18.7, &"clear"], "gold_haze": [19.3, &"haze"], "dusk": [20.9, &"clear"], "night": [0.5, &"clear"], "fog": [17.6, &"fog"], "nightfog": [23.5, &"fog"], "rain": [16.0, &"rain"], "storm": [21.2, &"storm"], "dawn": [6.3, &"haze"], "noon": [13.0, &"clear"], "over": [12.0, &"overcast"]}
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/sky/%s.jpg" % n, .93); RenderingServer.render_loop_enabled = false
func _ready() -> void:
	var want := ["gold", "night", "fog"]; var q := 4; var views := ["eye", "cmd"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): want = Array(a.substr(6).split(","))
		if a.begins_with("q="): q = int(a.substr(2))
		if a.begins_with("views="): views = Array(a.substr(6).split(","))
	DirAccess.make_dir_recursive_absolute("/tmp/sky"); Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = q; Settings.v[&"show_fps"] = false
	m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); RenderingServer.render_loop_enabled = false; m.hud.visible = false; map = Match.world.get_node("Map")
	for s in Match.soldiers.duplicate(): s.queue_free()
	await get_tree().physics_frame
	var put := func(side: int, role: StringName, x: float, z: float, aim: Vector3, st: String) -> Soldier:
		var s: Soldier = Soldier.create(side, role); s.position = Vector3(x, map.height_at(x, z) + .05, z); Match.world.add_child(s); s.brain.process_mode = Node.PROCESS_MODE_DISABLED
		aim.y = s.position.y + 1.45; s.cmd.aim = aim; s.cmd.crouch = st == "crouch"; s.cmd.ads = st != "run"; s.cmd.move = Vector3.ZERO if st != "run" else (aim - s.position).normalized(); s.cmd.sprint = st == "run"; return s
	var o0 := Vector3(-11.0, 0, 11.6); var ff := (Vector3(-1, 0, 0) - o0).normalized(); var rr := ff.cross(Vector3.UP)
	var at := func(f1: float, r1: float) -> Vector3: var p := o0 + ff * f1 + rr * r1; p.y = map.height_at(p.x, p.z); return p
	var prop := func(id: StringName, f1: float, r1: float, yaw := 0.0, sc := 1.0) -> void:
		var p: Vector3 = at.call(f1, r1)
		for e in map.prop(id).meshes:
			if e[2] == 1: continue
			var mi := MeshInstance3D.new(); mi.mesh = e[0]; mi.transform = Transform3D(Basis(Vector3.UP, atan2(-ff.x, -ff.z) + yaw).scaled(Vector3.ONE * sc), p) * e[1]; Match.world.add_child(mi)
	prop.call(&"sandbag_wall", 2.9, 2.6, 0.12); prop.call(&"sandbag_wall", 3.5, 5.5, -.25); prop.call(&"truck_wreck", 13.5, -5.4, 1.1); prop.call(&"ruin_a", 21.0, 10.5, .5); prop.call(&"hedgehog", 8.2, -3.6, .4); prop.call(&"hedgehog", 11.0, 5.6, 1.0)
	prop.call(&"crates", 9.0, 7.4, .5); prop.call(&"barrel", 6.4, -4.4, .2); prop.call(&"fuel_drum", 12.2, 3.4, .2); prop.call(&"wall_broken", 6.6, -6.6, 1.3); prop.call(&"crate", 5.4, 1.9, .6, .8); prop.call(&"wall_broken", 15.5, 3.0, .2)
	var mk := func(side: int, role: StringName, f1: float, r1: float, af: float, ar: float, st: String) -> Soldier: var p: Vector3 = at.call(f1, r1); return put.call(side, role, p.x, p.z, at.call(af, ar), st)
	var foe: Vector3 = at.call(14.0, 1.0)
	var hero: Soldier = mk.call(0, &"rifleman", 0.0, 0.0, 14.0, 1.0, "ads")
	mk.call(0, &"lmg", 2.0, 2.7, 13.0, 1.5, "crouch"); mk.call(0, &"grenadier", 2.2, -3.2, 12.0, -2.0, "run"); mk.call(0, &"medic", 5.6, -2.7, 5.0, -1.9, "crouch"); mk.call(0, &"rifleman", 2.6, 4.7, 14.0, 4.0, "crouch")
	mk.call(1, &"rifleman", 10.6, 2.0, 0, 1.0, "ads"); mk.call(1, &"lmg", 12.6, -2.2, 1, 0, "crouch"); mk.call(1, &"grenadier", 13.6, 4.4, 2, 2.6, "run"); mk.call(1, &"rifleman", 11.4, -1.0, 0, -1.0, "run"); mk.call(1, &"rifleman", 16.5, .2, 2, 1.0, "run")
	var dead1: Soldier = mk.call(1, &"rifleman", 5.6, .1, 0, 0, "ads"); var dead2: Soldier = mk.call(0, &"rifleman", 5.0, -1.9, 14.0, -1.5, "ads")
	var hit: Soldier = mk.call(1, &"rifleman", 8.0, .55, 0, .3, "ads")
	for i in 20: await get_tree().physics_frame
	dead1.take_damage(500, &"torso", hero.global_position, hero); dead2.take_damage(500, &"torso", foe, hit)
	var mv := {}
	for s in Match.soldiers: mv[s] = s.cmd.move
	for i in 170:
		for s in Match.soldiers: if s.alive: s.cmd.move = mv.get(s, Vector3.ZERO) if i > 146 else Vector3.ZERO
		await get_tree().physics_frame
	m.set_process(false); m.command.set_process(false); m.command.set_active(false); m.command.visible = false; m.pc.set_process(false)
	Match.player_soldier = hero; Events.view_changed.emit(&"soldier"); Match.running = false
	for s in Match.soldiers: if s.rig: s.rig.visible = true
	var cam := Camera3D.new(); cam.near = .05; cam.far = 600; m.world.add_child(cam); cam.make_current()
	var f: Vector3 = (at.call(14.0, 1.0) - hero.global_position); f.y = 0; f = f.normalized(); var r := f.cross(Vector3.UP); var o := hero.global_position
	hit.take_damage(500, &"torso", hero.global_position + Vector3(0, 1.4, 0), hero)
	for i in 11: await get_tree().process_frame
	for n in [m.world, m.pc]: n.process_mode = Node.PROCESS_MODE_DISABLED
	var air = map.atmosphere; air.process_mode = Node.PROCESS_MODE_ALWAYS
	for k in want:
		Weather.hour = SETS[k][0]; Weather.change(SETS[k][1]); Weather._k = 1.0; Weather.now = Weather.KINDS[SETS[k][1]].duplicate(); Weather._light(); Weather.drift = Vector2(60, 25) if not "fog" in k else Vector2(118, 70)
		for v in views:
			var eye: bool = v == "eye"
			cam.look_at_from_position(o - f * 1.75 + r * .82 + Vector3.UP * 1.52, o + f * 9 + r * 1.25 + Vector3.UP * 1.15) if eye else cam.look_at_from_position(at.call(8.0, 1.0) + Vector3(0, 34, 28.5), at.call(8.0, 1.0)); cam.fov = 58.0 if eye else 30.0
			Events.view_changed.emit(&"soldier" if eye else &"command"); Fx.clear()
			for j in 3: Fx.splat(dead1.rig.world_joint("Chest") * Vector3(1, 0, 1) + Vector3(randf() * .6 - .3, map.height_at(dead1.global_position.x, dead1.global_position.z), randf() * .6 - .3), Vector3.UP, 1.3); Fx.splat(dead2.rig.world_joint("Chest") * Vector3(1, 0, 1) + Vector3(0, map.height_at(dead2.global_position.x, dead2.global_position.z), 0), Vector3.UP, 1.4)
			var bp: Vector3 = at.call(18.5, 2.6); Fx.explosion(bp, 6.0)
			for i in 19: await get_tree().process_frame
			Fx.blood(hit.rig.world_joint("Chest"), (r * .7 + f * .5 + Vector3.UP * .2).normalized(), 90.0, null)
			for s in Match.soldiers: if s.side == 1 or s != hero: Fx.shot(s, s.rig.muzzle_pos(), s.rig.muzzle_pos() + (s.cmd.aim - s.rig.muzzle_pos()).normalized() * 40.0)
			for i in 2: await get_tree().process_frame
			await shot("%s_%s" % [k, v])
	print("done"); get_tree().quit()
