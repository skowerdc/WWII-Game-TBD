extends Node
## Captures drawing layers of a staged fight for style studies: /tmp/lay2/{eye,cmd}_{beauty,flat,lit,id,depth}.png
var m; var map; var env: Environment; var sun: DirectionalLight3D; var saved := {}; var quad: MeshInstance3D; var cam: Camera3D
func grab(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_png("/tmp/lay2/%s.png" % n); RenderingServer.render_loop_enabled = false
func geo() -> Array: return Match.world.find_children("*", "GeometryInstance3D", true, false)
func leafy(g) -> bool:
	if g is MultiMeshInstance3D: return true
	var ms: Mesh = g.mesh if g is MeshInstance3D else null
	if ms == null: return true
	for i in ms.get_surface_count():
		var mt: Material = g.get_active_material(i) if g is MeshInstance3D else null
		if mt is ShaderMaterial: return false
		if mt is BaseMaterial3D and mt.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return true
	return false
func plain(c: Color, lit: bool) -> StandardMaterial3D:
	var a := StandardMaterial3D.new(); a.albedo_color = c; a.roughness = 1.0; a.metallic_specular = 0.0
	if not lit: a.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return a
func neutral(on: bool) -> void:
	if on:
		for k in ["tonemap_mode","tonemap_exposure","adjustment_enabled","fog_enabled","glow_enabled","ambient_light_energy"]: saved[k] = env.get(k)
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; env.tonemap_exposure = 1.0; env.adjustment_enabled = false; env.fog_enabled = false; env.glow_enabled = false
	else: for k in saved: env.set(k, saved[k])
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/lay2"); Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 4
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
	Match.player_soldier = hero; Events.view_changed.emit(&"soldier")
	for s in Match.soldiers: if s.rig: s.rig.visible = true
	cam = Camera3D.new(); cam.near = .05; cam.far = 600; m.world.add_child(cam); env = null
	for w in get_tree().root.find_children("*", "WorldEnvironment", true, false): env = w.environment
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false): sun = l
	hit.rig._pose(.016); hit.take_damage(500, &"torso", hero.global_position + Vector3(0, 1.4, 0), hero)
	for i in 11: await get_tree().process_frame
	for n in [m.world, m.pc]: n.process_mode = Node.PROCESS_MODE_DISABLED
	Fx._splats.visible = false
	for n in m.world.find_children("*", "", true, false):
		if n is Node3D and (n is CPUParticles3D or n is GPUParticles3D or str(n.name).to_lower().contains("smoke") or (n is MeshInstance3D and n.mesh is TorusMesh) or (n is MultiMeshInstance3D and n.material_override and n.material_override.resource_path.contains("smoke"))): n.visible = false
	for n in get_tree().get_nodes_in_group(&"soldiers"): if n.rig and n.alive: pass
	var f: Vector3 = (at.call(14.0, 1.0) - hero.global_position); f.y = 0; f = f.normalized(); var r := f.cross(Vector3.UP); var o := hero.global_position
	var views := {"eye": [o - f * 1.75 + r * .82 + Vector3.UP * 1.52, o + f * 9 + r * 1.25 + Vector3.UP * 1.15, 45.0], "cmd": [at.call(8.0, 1.0) + Vector3(0, 27, 23), at.call(8.0, 1.0), 30.0]}
	var ld := (-f * .35 - r * .85 + Vector3.DOWN * .42).normalized()
	var sh := Shader.new(); sh.code = "shader_type spatial; render_mode unshaded, depth_test_disabled, fog_disabled, cull_disabled, shadows_disabled; uniform sampler2D d : hint_depth_texture, filter_nearest; vec3 lin(vec3 c){return mix(pow((c+vec3(.055))/1.055,vec3(2.4)),c/12.92,lessThan(c,vec3(.04045)));} void vertex(){POSITION=vec4(VERTEX.xy*2.0,1.0,1.0);} void fragment(){ float z=texture(d,SCREEN_UV).r; vec4 v=INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,z)*2.0-1.0,1.0); float q=clamp(log(max(-v.z/v.w,.1)*10.0)/log(6000.0),0.0,.9999)*255.0; ALBEDO=vec3(floor(q)/255.0,fract(q),0.0); }"
	quad = MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE; quad.mesh = qm; var smt := ShaderMaterial.new(); smt.shader = sh; quad.material_override = smt; quad.extra_cull_margin = 16384; quad.visible = false; cam.add_child(quad); quad.position.z = -1
	var vp := get_tree().root
	for k in views:
		sun.look_at_from_position(Vector3.ZERO, ld if k == "eye" else Vector3(-.72, -.55, .30), Vector3.UP); sun.shadow_blur = 0.4
		for sn in get_tree().get_nodes_in_group(&"soldiers"): if sn.rig and sn.rig._rag_t < 0.0 and k == "cmd": sn.rig.scale = Vector3.ONE * 1.35
		cam.look_at_from_position(views[k][0], views[k][1]); cam.fov = views[k][2]; cam.make_current(); Events.view_changed.emit(&"soldier" if k == "eye" else &"command")
		for i in 3: await get_tree().process_frame
		await grab(k + "_beauty")
		var js := {}
		for q in {"boom": Vector3(7, 0, 1), "boom2": Vector3(-3, 0, -13)}: pass
		var pts := {"boom": at.call(18.5, 2.6) + Vector3.UP, "truck": at.call(13.5, -5.4) + Vector3.UP * 1.2, "hit": hit.rig.world_joint("Chest"), "d1": dead1.rig.world_joint("Chest"), "d2": dead2.rig.world_joint("Chest"), "smoke": at.call(30.0, -9.0), "hero_m": hero.rig.muzzle_pos()}
		var n := 0
		for s in Match.soldiers: pts["m%d_%d" % [s.side, n]] = s.rig.muzzle_pos(); pts["h%d_%d" % [s.side, n]] = s.eye_pos(); n += 1
		for q in pts: var u := cam.unproject_position(pts[q]); js[q] = [u.x / vp.get_visible_rect().size.x, u.y / vp.get_visible_rect().size.y, -(cam.global_transform.affine_inverse() * pts[q]).z]
		var ct := cam.global_transform; js["cam"] = [ct.origin.x, ct.origin.y, ct.origin.z, ct.basis.x.x, ct.basis.x.y, ct.basis.x.z, ct.basis.y.x, ct.basis.y.y, ct.basis.y.z, ct.basis.z.x, ct.basis.z.y, ct.basis.z.z, cam.fov]
		for q in pts: js[q].append_array([pts[q].x, pts[q].y, pts[q].z])
		var fl := FileAccess.open("/tmp/lay2/%s.json" % k, FileAccess.WRITE); fl.store_string(JSON.stringify(js)); fl.close()
		neutral(true); vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED; await grab(k + "_flat"); vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED
		var se := sun.light_energy; sun.light_energy = 1.0; sun.visible = false; await grab(k + "_amb"); sun.visible = true
		var s0 := env.ambient_light_source; var c0 := env.ambient_light_color; var e0 := env.ambient_light_energy; var r0 := env.reflected_light_source; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.BLACK; env.ambient_light_energy = 0.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		var sc := sun.light_color; sun.light_color = Color.WHITE; await grab(k + "_sun"); sun.visible = false
		var om := OmniLight3D.new(); om.omni_range = 34; om.omni_attenuation = .75; om.light_energy = 3.2; om.shadow_enabled = true; om.position = pts["boom"] + Vector3.UP * 1.6 - f * 2.2; m.world.add_child(om)
		var o3 := OmniLight3D.new(); o3.omni_range = 12; o3.light_energy = 1.6; o3.shadow_enabled = true; o3.position = pts["truck"] + Vector3.UP * .5; m.world.add_child(o3); await grab(k + "_fire"); om.queue_free(); o3.queue_free(); sun.visible = true
		sun.light_color = sc; sun.light_energy = se; env.ambient_light_source = s0; env.ambient_light_color = c0; env.ambient_light_energy = e0; env.reflected_light_source = r0
		vp.msaa_3d = Viewport.MSAA_DISABLED; quad.visible = true; await grab(k + "_depth"); quad.visible = false; vp.msaa_3d = Viewport.MSAA_4X
		var white := plain(Color.WHITE, true); var old := []
		var src := env.ambient_light_source; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; var ac := env.ambient_light_color; env.ambient_light_color = Color.BLACK; env.ambient_light_energy = 0.0
		for g in geo():
			if not leafy(g): old.append([g, g.material_override]); g.material_override = white
		await grab(k + "_lit"); env.ambient_light_source = src; env.ambient_light_color = ac
		var i := 0
		for o2 in old:
			i += 1; var sol := false; var p: Node = o2[0]
			while p and p != m.world: if p is Soldier or p is SoldierRig: sol = true; break
			else: p = p.get_parent()
			var side := 0; if sol: side = p.side if p is Soldier else p.soldier.side
			o2[0].material_override = plain(Color8(255 if sol else 0, (40 if side == 0 else 200) if sol else 30 + (i * 53) % 200, 40 + (i * 97) % 200), false)
		vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED; await grab(k + "_id"); vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED
		for o2 in old: o2[0].material_override = o2[1]
		neutral(false)
	print("done"); get_tree().quit()
