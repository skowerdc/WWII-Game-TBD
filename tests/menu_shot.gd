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
	prop.call(&"sandbag_wall", 5.6, 4.4, 0.3); prop.call(&"truck_wreck", 13.5, -5.4, 1.1); prop.call(&"ruin_a", 21.0, 10.5, .5); prop.call(&"hedgehog", 8.2, -3.6, .4); prop.call(&"hedgehog", 11.0, 5.6, 1.0)
	prop.call(&"crates", 9.0, 7.4, .5); prop.call(&"barrel", 6.4, -4.4, .2); prop.call(&"fuel_drum", 12.2, 3.4, .2); prop.call(&"wall_broken", 6.6, -6.6, 1.3); prop.call(&"crate", 5.4, 1.9, .6, .8); prop.call(&"wall_broken", 15.5, 3.0, .2)
	var mk := func(side: int, role: StringName, f1: float, r1: float, af: float, ar: float, st: String) -> Soldier: var p: Vector3 = at.call(f1, r1); return put.call(side, role, p.x, p.z, at.call(af, ar), st)
	Settings.v[&"ink"] = 1.2
	for a in [[&"rifleman", 1.1, 2.05, "ads"], [&"lmg", 3.4, 3.7, "ads"], [&"rifleman", 4.6, .75, "run"], [&"medic", 6.6, 2.6, "run"], [&"grenadier", 8.8, .2, "ads"], [&"rifleman", 9.6, 3.9, "run"]]: mk.call(0, a[0], a[1], a[2], 40.0, a[2] * .4 - 1.0, a[3])
	for i in 14: await get_tree().physics_frame
	m.set_process(false); m.command.set_process(false); m.command.set_active(false); m.command.visible = false; m.pc.set_process(false); Match.running = false
	for s in Match.soldiers: if s.rig: s.rig.visible = true
	var cam := Camera3D.new(); cam.near = .05; cam.far = 600; m.world.add_child(cam); cam.make_current()
	for n in m.world.find_children("*", "MeshInstance3D", true, false): if n.mesh is TorusMesh: n.visible = false
	for p in Match.points: for n in p.find_children("*", "GeometryInstance3D", true, false): n.visible = false
	cam.look_at_from_position(at.call(-1.5, .9) + Vector3.UP * 1.05, at.call(10.0, -.6) + Vector3.UP * 2.35); cam.fov = 58.0
	var i := 0
	for hr in [20.75, 5.7]:
		Weather.hour = hr; Weather.now = Weather.KINDS[&"haze"].duplicate(); Weather._light()
		Fx.explosion(at.call(24.0, -2.5), 11.0); Fx.explosion(at.call(31.0, 6.5), 9.0)
		for k in 11: await get_tree().process_frame
		await shot("menu%d" % i); i += 1
		for k in 120: await get_tree().process_frame
	print("done"); get_tree().quit()
