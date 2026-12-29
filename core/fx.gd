extends Node
## All short-lived visuals: tracers, flashes, impacts, blood, gibs, explosions, smoke. Pooled. Silent no-op when headless.
var off := false
var _root: Node3D
var _pools := {}
var _tracers: Array = []
var _flashes: Array = []
var _splats: MultiMeshInstance3D
var _splat_n := 0
var _splat_tot := 0
const SPLATS := 420
var _spurts: Array = []
var _gibs: Array = []
var _pools_growing: Array = []
var _tex := {}
var _guns: Array = []
var _blasts: Array = []
func _ready() -> void:
	off = DisplayServer.get_name() == "headless"
	if off: set_process(false); return
	_tex.soft = _blob(64, 1.0, 0.0); _tex.smoke = _blob(128, 1.0, .55); _tex.splat = _splat_tex(); _tex.flash = _flash_tex()
	_root = Node3D.new(); _root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(_root)
	_def(&"spark", 10, 14, .35, "soft", Color(1,.75,.35), .035, 7.0, -12.0, true)
	_def(&"dust", 14, 9, .8, "smoke", Color(.52,.45,.34,.55), .5, 1.9, -1.0)
	_def(&"dirt", 12, 12, .7, "soft", Color(.2,.15,.1), .06, 5.0, -13.0)
	_def(&"chip", 10, 10, .6, "soft", Color(.62,.58,.5), .045, 5.0, -13.0)
	_def(&"mist", 14, 9, .5, "smoke", Color(.72,.012,.010,.85), .26, 1.6, -1.5)
	_def(&"drops", 16, 30, .8, "soft", Color(.74,.010,.008), .026, 4.2, -11.0)
	_def(&"gore", 8, 46, 1.0, "soft", Color(.70,.012,.010), .042, 6.5, -11.0)
	_def(&"puff", 10, 5, .6, "smoke", Color(.75,.73,.68,.28), .3, .8, .4)
	_def(&"ember", 6, 34, 1.5, "soft", Color(1,.45,.08), .05, 13.0, -9.0, true)
	for i in 8:
		var bm := MeshInstance3D.new(); var bq := QuadMesh.new(); bq.size = Vector2(2, 2); bm.mesh = bq; var bmat := ShaderMaterial.new(); bmat.shader = load("res://world/blast.gdshader"); bmat.set_shader_parameter(&"tex", load("res://assets/textures/fireball.png")); bmat.render_priority = 5; bm.material_override = bmat; bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bm.visible = false; _root.add_child(bm)
		var bl := OmniLight3D.new(); bl.light_color = Color(1,.50,.12); bl.visible = false; _root.add_child(bl); _blasts.append({"n": bm, "m": bmat, "l": bl, "t": 9.0, "len": 1.0, "e": 0.0, "k": 1.0, "p": Vector3.ZERO})
	_def(&"fire", 6, 22, .45, "smoke", Color(1,.52,.16,.95), 1.5, 7.5, 1.0, true)
	_def(&"boom_smoke", 6, 26, 2.6, "smoke", Color(.16,.15,.14,.8), 2.6, 4.2, .7)
	_def(&"boom_dirt", 6, 44, 1.3, "soft", Color(.17,.13,.085), .14, 12.0, -14.0)
	for i in 48:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.022,.022,1); m.mesh = b
		var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(1,.86,.52,.75); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.material_override = mt; m.visible = false; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _root.add_child(m); _tracers.append({"n": m, "t": 9.0, "a": Vector3.ZERO, "b": Vector3.ZERO, "l": 0.0})
	for i in 14:
		var n := Node3D.new(); var fm := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.8,.8); fm.mesh = q
		var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_texture = _tex.flash; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.albedo_color = Color(1, .74, .40); mt.disable_fog = true; mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; mt.billboard_keep_scale = true; fm.material_override = mt; fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(fm)
		var l := OmniLight3D.new(); l.light_color = Color(1,.72,.38); l.light_energy = 2.2; l.omni_range = 6.0; n.add_child(l); n.visible = false; _root.add_child(n); _flashes.append({"n": n, "m": fm, "l": l, "t": 9.0, "len": .05})
	_splats = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE; mm.mesh = pm; mm.instance_count = SPLATS; mm.visible_instance_count = 0; _splats.multimesh = mm
	var sm := StandardMaterial3D.new(); sm.albedo_texture = _tex.splat; sm.vertex_color_use_as_albedo = true; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.roughness = .5; sm.metallic_specular = .12; sm.emission_enabled = true; sm.emission = Color(.30, 0, 0); sm.emission_texture = _tex.splat; sm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; sm.emission_energy_multiplier = .5; sm.render_priority = 1; sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_splats.material_override = sm; _splats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _splats.custom_aabb = AABB(Vector3(-300,-50,-300), Vector3(600,150,600)); _root.add_child(_splats)
func clear() -> void:
	if off: return
	for g in _gibs + _guns: if is_instance_valid(g): g.queue_free()
	_gibs.clear(); _guns.clear(); _spurts.clear(); _pools_growing.clear(); _splat_n = 0; _splat_tot = 0; _splats.multimesh.visible_instance_count = 0
	for b in _blasts: b.n.visible = false; b.l.visible = false
	for id in _pools: for c in _pools[id].a: c.emitting = false; c.visible = false
	for f in _flashes: f.n.visible = false
	Ballistics.smokes.clear()
## Shows every effect once behind the loading screen, so the graphics card has all shaders ready before the first explosion.
func warm(at: Vector3) -> void:
	if off: return
	for id in _pools: burst(id, at, Vector3.UP, .3)
	_blast(at, .3); splat(at, Vector3.UP, .3); var f: Dictionary = _flashes[0]; f.t = 0.0; f.len = .2; f.n.visible = true; f.n.global_position = at
func leak(at: Vector3) -> void:
	burst(&"spark", at, Vector3.UP, 1.2); burst(&"fire", at, Vector3.UP, .18)
func gore() -> bool: return Settings.g(&"gore")

func _blob(n: int, power: float, rough: float) -> ImageTexture:
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8); var f := FastNoiseLite.new(); f.seed = 3; f.frequency = 3.2 / n; f.fractal_octaves = 4
	for y in n: for x in n:
		var d := Vector2(x + .5 - n * .5, y + .5 - n * .5).length() / (n * .5)
		var a := pow(clampf(1.0 - d, 0, 1), power) * 1.6; a = clampf(a * (1.0 + f.get_noise_2d(x, y) * rough * 2.4) - rough * .25, 0, 1)
		var c := 1.0 - rough * .35 * (f.get_noise_2d(x + 90, y) * .5 + .5); im.set_pixel(x, y, Color(c, c, c, a))
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)
func _splat_tex() -> ImageTexture:
	var n := 256; var im := Image.create(n, n, false, Image.FORMAT_RGBA8); var f := FastNoiseLite.new(); f.seed = 11; f.frequency = .021; f.fractal_octaves = 4
	var dots := []; seed(4)
	for i in 34: var a := randf() * TAU; var r := randf_range(56, 118); dots.append(Vector3(128 + cos(a) * r, 128 + sin(a) * r, randf_range(1.5, 7.0) * (1.4 - r / 130.0)))
	for y in n: for x in n:
		var v := Vector2(x - 128, y - 128); var edge := 66.0 + f.get_noise_2d(x, y) * 62.0; var a := clampf((edge - v.length()) / 3.0, 0, 1)
		for d in dots: a = maxf(a, clampf((d.z - Vector2(x - d.x, y - d.y).length()) / 1.4, 0, 1))
		var k := .72 + .28 * f.get_noise_2d(x * 2.0, y * 2.0); im.set_pixel(x, y, Color(k, k, k, a * .95))
	randomize(); im.generate_mipmaps(); return ImageTexture.create_from_image(im)
func _flash_tex() -> ImageTexture:
	var n := 96; var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n: for x in n:
		var v := Vector2(x - 47.5, y - 47.5) / 47.5; var r := v.length(); var an := v.angle()
		var ray := pow(absf(cos(an * 2.5)), 9.0) * .8 + .2; var a := clampf(ray - r, 0, 1) * 1.5 + clampf(.34 - r, 0, 1) * 3.0
		im.set_pixel(x, y, Color(1, lerpf(.6, .97, clampf(a, 0, 1)), lerpf(.2, .8, clampf(a - .3, 0, 1)), clampf(a, 0, 1)))
	return ImageTexture.create_from_image(im)
func _def(id: StringName, pool: int, amount: int, life: float, tex: String, col: Color, size: float, speed: float, grav: float, add := false) -> void:
	var arr := []
	for i in pool:
		var c := CPUParticles3D.new(); c.emitting = false; c.one_shot = true; c.explosiveness = .96; c.amount = amount; c.lifetime = life; c.local_coords = false; c.fixed_fps = 0
		var q := QuadMesh.new(); q.size = Vector2.ONE * size; c.mesh = q; var m := StandardMaterial3D.new(); m.albedo_texture = _tex[tex]; m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = m; c.direction = Vector3.FORWARD; c.spread = 38.0; c.initial_velocity_min = speed * .35; c.initial_velocity_max = speed; c.gravity = Vector3(0, grav, 0); c.angle_min = -180; c.angle_max = 180; c.scale_amount_min = .6; c.scale_amount_max = 1.5
		var cv := Curve.new(); cv.max_value = 3.0
		if tex == "smoke": cv.add_point(Vector2(0,.45)); cv.add_point(Vector2(1,1.9)); c.damping_min = speed * .9; c.damping_max = speed * 1.6
		else: cv.add_point(Vector2(0,1)); cv.add_point(Vector2(1,.35))
		c.scale_amount_curve = cv; var g := Gradient.new(); g.set_color(0, col); g.set_color(1, Color(col, 0)); g.add_point(.55, Color(col, col.a * .75)); c.color_ramp = g
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _root.add_child(c); arr.append(c)
	_pools[id] = {"a": arr, "i": 0}
func burst(id: StringName, pos: Vector3, dir := Vector3.UP, scale := 1.0) -> void:
	if off: return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(pos) > 32000.0: return
	var pl: Dictionary = _pools[id]; var c: CPUParticles3D = pl.a[pl.i]; pl.i = (pl.i + 1) % pl.a.size()
	c.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.normalized().y) < .95 else Vector3.RIGHT).scaled(Vector3.ONE * scale), pos); c.visible = true; c.restart(); c.emitting = true

func shot(s: Soldier, muzzle: Vector3, end: Vector3) -> void:
	if off: return
	var id: StringName = {"rifle":&"shot_rifle","lmg":&"shot_lmg","smg":&"shot_smg","sniper":&"shot_sniper","pistol":&"shot_pistol"}[s.wpn.model]
	var cam := get_viewport().get_camera_3d(); var d := cam.global_position.distance_to(muzzle) if cam else 0.0
	Sfx.play(id if d < 110.0 else &"shot_far", muzzle, 1.0 if s.side == 0 else 1.1, 3.0 if s.is_player else 0.0)
	var t: Dictionary = _tracers.pop_front(); _tracers.append(t); t.a = muzzle; t.b = end; t.t = 0.0; t.l = muzzle.distance_to(end)
	var f: Dictionary = _flashes.pop_front(); _flashes.append(f); f.t = 0.0; f.n.visible = true; f.n.global_position = muzzle; f.m.scale = Vector3.ONE * randf_range(.7, 1.2) * (1.0 if not s.is_player else .7) * (2.0 if cam and cam.fov < 40 and d > 40 else 1.0); f.l.visible = Settings.g(&"quality") >= 2; f.l.light_energy = 2.2; f.l.omni_range = 6.0; f.len = .05
	if d < 45.0: burst(&"puff", muzzle, (end - muzzle).normalized(), .7)
## For guns that are not carried by a Soldier (nests, the commander's pistol).
func tracer(from: Vector3, to: Vector3) -> void:
	if off: return
	var t: Dictionary = _tracers.pop_front(); _tracers.append(t); t.a = from; t.b = to; t.t = 0.0; t.l = from.distance_to(to)
	var f: Dictionary = _flashes.pop_front(); _flashes.append(f); f.t = 0.0; f.n.visible = true; f.n.global_position = from; f.m.scale = Vector3.ONE; f.l.visible = false; f.len = .05
func impact(pos: Vector3, normal: Vector3, col) -> void:
	if off: return
	var n := str(col.name).to_lower() if col else ""
	if col is Node and col.has_meta(&"surface"): n = str(col.get_meta(&"surface"))
	if n.contains("terrain") or n.contains("ground") or n.contains("dirt") or n.contains("hedge"): burst(&"dirt", pos, normal); burst(&"dust", pos, normal, .5); Sfx.play(&"hit_dirt", pos)
	elif n.contains("wood") or n.contains("crate") or n.contains("fence"): burst(&"chip", pos, normal, .8); Sfx.play(&"hit_wood", pos)
	else: burst(&"chip", pos, normal); burst(&"spark", pos, normal, .6); burst(&"dust", pos, normal, .45); Sfx.play(&"hit_stone", pos)

func blood(pos: Vector3, dir: Vector3, dmg: float, _who) -> void:
	if off: return
	Sfx.play(&"flesh", pos)
	if not gore(): burst(&"mist", pos, dir, .45); return
	burst(&"mist", pos, dir, clampf(dmg / 60.0, .6, 1.4)); burst(&"drops", pos, dir, 1.0)
	if dmg >= 45.0: burst(&"drops", pos, -dir, .8)
	for i in 2 + int(dmg / 40.0):
		var v := (dir + Vector3(randf_range(-.45,.45), randf_range(-.8,.1), randf_range(-.45,.45))).normalized()
		var h := Ballistics.ray(pos, pos + v * 4.5, Defs.L_WORLD)
		if h: splat(h.position, h.normal, randf_range(.25, .75) * clampf(dmg / 50.0, .7, 1.5))
func splat(pos: Vector3, n: Vector3, size: float) -> int:
	var i := _splat_n; _splat_n = (_splat_n + 1) % SPLATS; _splat_tot = mini(_splat_tot + 1, SPLATS)
	_splats.multimesh.visible_instance_count = _splat_tot
	_set_splat(i, pos, n, size, randf() * TAU); var c := randf_range(.75, 1.1); _splats.multimesh.set_instance_color(i, Color(.95 * c, .010, .008, 1)); return i
func _set_splat(i: int, pos: Vector3, n: Vector3, size: float, ang: float) -> void:
	var b := Basis(Quaternion(Vector3.UP, n) if n.dot(Vector3.UP) > -.99 else Quaternion(Vector3.RIGHT, PI)) * Basis(Vector3.UP, ang)
	_splats.multimesh.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(size, 1, size)), pos + n * (.012 + .00004 * i)))
func pool_of_blood(rig: SoldierRig) -> void:
	if off or not gore(): return
	await get_tree().create_timer(1.3).timeout
	if not is_instance_valid(rig): return
	var p := rig.world_joint("Chest"); var h := Ballistics.ray(p + Vector3.UP * .4, p + Vector3.DOWN * 2.0, Defs.L_WORLD)
	if h: var a := randf() * TAU; _pools_growing.append({"i": splat(h.position, h.normal, .2), "p": h.position, "n": h.normal, "a": a, "t": 0.0, "s": randf_range(1.1, 1.9) * (1.35 if not rig.cut.is_empty() else 1.0)})
func spurt(rig: SoldierRig, joint: String, secs: float) -> void:
	if off or not gore(): return
	_spurts.append({"r": rig, "j": joint, "t": secs, "w": 0.0}); burst(&"gore", rig.world_joint(joint), Vector3.UP, 1.0); Sfx.play(&"gore", rig.world_joint(joint))
func gib(side: int, zone: StringName, pos: Vector3, vel: Vector3) -> void:
	if off or not gore(): return
	var nm := "us" if side == 0 else "de"
	var list := [{&"head":"helmet",&"arm_l":"arm",&"arm_r":"arm",&"leg_l":"shin",&"leg_r":"shin"}[zone]]
	list = ["%s_%s" % [nm, list[0]], "chunk1", "chunk2"]
	if zone == &"head": list.append("chunk3")
	for n in list:
		var path := "res://assets/gibs/%s.glb" % n
		if not ResourceLoader.exists(path): continue
		var b := RigidBody3D.new(); b.collision_layer = 0; b.collision_mask = Defs.L_WORLD; b.mass = 3.0; b.add_child(load(path).instantiate())
		var c := CollisionShape3D.new(); var sh := CapsuleShape3D.new() if n.contains("_") and not n.contains("helmet") else SphereShape3D.new()
		if sh is CapsuleShape3D: sh.radius = .06; sh.height = .4; c.position.y = -.2
		else: sh.radius = .07 if n.begins_with("chunk") else .12
		c.shape = sh; b.add_child(c); _root.add_child(b); b.global_position = pos; b.linear_velocity = vel * randf_range(.7, 1.3) + Vector3(randf_range(-1.5,1.5), randf_range(0,1.5), randf_range(-1.5,1.5)); b.angular_velocity = Vector3(randf_range(-9,9), randf_range(-9,9), randf_range(-9,9)); b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON; b.reset_physics_interpolation()
		_gibs.append(b)
	while _gibs.size() > 60: var o = _gibs.pop_front(); if is_instance_valid(o): o.queue_free()
func drop_gun(gun: Node3D, x: Transform3D, vel: Vector3) -> void:
	if off or gun == null: return
	gun.get_parent().remove_child(gun)
	var b := RigidBody3D.new(); b.collision_layer = 0; b.collision_mask = Defs.L_WORLD; b.mass = 4.0; b.add_child(gun); gun.transform = Transform3D.IDENTITY; gun.visible = true
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(.06,.12,.9); c.shape = s; c.position.z = -.2; b.add_child(c); _root.add_child(b); b.global_transform = x.orthonormalized(); b.linear_velocity = vel + Vector3.UP; b.angular_velocity = Vector3(randf_range(-3,3), randf_range(-3,3), randf_range(-3,3)); b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON; b.reset_physics_interpolation()
	_guns.append(b)
	if _guns.size() > 24: var o = _guns.pop_front(); if is_instance_valid(o): o.queue_free()
func explosion(pos: Vector3, radius: float) -> void:
	if off: return
	Sfx.play(&"explosion", pos); var k := radius / 6.0
	_blast(pos, k); burst(&"ember", pos + Vector3.UP * .5, Vector3.UP, k); burst(&"boom_smoke", pos + Vector3.UP * .6, Vector3.UP, k); burst(&"boom_dirt", pos, Vector3.UP, k); burst(&"dust", pos, Vector3.UP, 3.0 * k)
	var f: Dictionary = _flashes.pop_front(); _flashes.append(f); f.t = 0.0; f.len = .16; f.n.visible = true; f.n.global_position = pos + Vector3.UP; f.m.scale = Vector3.ONE * 1.7 * k; f.l.visible = true; f.l.light_energy = 9.0; f.l.omni_range = 18.0
	var pc = Match.world.get_node_or_null(^"../PlayerControl") if Match.world else null
	if pc and is_instance_valid(Match.player_soldier): pc.shake(clampf(1.3 - Match.player_soldier.global_position.distance_to(pos) / 28.0, 0, 1))
func _blast(pos: Vector3, k: float) -> void:
	var b: Dictionary = _blasts.pop_front(); _blasts.append(b); b.t = 0.0; b.k = k; b.len = 1.5 + .35 * k; b.p = pos; b.n.visible = true; b.m.set_shader_parameter(&"flip", 1.0 if randf() < .5 else -1.0)
	var q: int = Settings.g(&"quality"); b.l.visible = true; b.l.shadow_enabled = q >= 3; b.l.omni_range = 24.0 * sqrt(k); b.l.global_position = pos + Vector3.UP * 2.2 * k; b.e = 7.5; _step_blast(b, 0.0)
func _step_blast(b: Dictionary, dt: float) -> void:
	b.t += dt; var a: float = b.t / b.len
	if a >= 1.0: b.n.visible = false; b.l.visible = false; return
	var s: float = b.k * (3.3 + 1.5 * (1.0 - pow(1.0 - a, 3.0))); b.n.scale = Vector3.ONE * s; b.n.global_position = b.p + Vector3.UP * (s * .62 + a * a * 1.6 * b.k); b.m.set_shader_parameter(&"age", pow(a, .72))
	b.l.light_energy = b.e * pow(1.0 - a, 2.4) * (.85 + .15 * sin(b.t * 60.0))
func smoke_cloud(pos: Vector3, radius: float, secs: float) -> void:
	if off: return
	var c := CPUParticles3D.new(); c.amount = 34; c.lifetime = 5.0; c.explosiveness = 0.0; c.preprocess = 0.6; c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; c.emission_sphere_radius = radius * .55; c.direction = Vector3.UP; c.spread = 80; c.initial_velocity_max = .5; c.gravity = Vector3(.12,.05,0)
	var q := QuadMesh.new(); q.size = Vector2.ONE * radius * .85; var m := StandardMaterial3D.new(); m.albedo_texture = _tex.smoke; m.albedo_color = Color(.8,.79,.75,.85); m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.material = m; c.mesh = q
	var g := Gradient.new(); g.set_color(0, Color(1,1,1,0)); g.set_color(1, Color(1,1,1,0)); g.add_point(.2, Color.WHITE); g.add_point(.7, Color.WHITE); c.color_ramp = g; c.angle_max = 360; c.scale_amount_min = .7; c.scale_amount_max = 1.2
	_root.add_child(c); c.global_position = pos + Vector3.UP * radius * .3; Sfx.play(&"launcher", pos, 1.6, -8.0)
	await get_tree().create_timer(maxf(1.0, secs - 4.0)).timeout
	if is_instance_valid(c): c.emitting = false; await get_tree().create_timer(5.5).timeout; if is_instance_valid(c): c.queue_free()

func _process(dt: float) -> void:
	for b in _blasts: if b.n.visible: _step_blast(b, dt)
	for t in _tracers:
		if t.t > 1.0: t.n.visible = false; continue
		t.t += dt * 420.0 / maxf(t.l, 8.0); var len := minf(9.0, t.l * .5); var head := minf(t.t * t.l, t.l); var tail := maxf(0.0, head - len)
		if head - tail < .3 or t.t >= 1.0: t.n.visible = false; t.t = 2.0; continue
		var d: Vector3 = (t.b - t.a).normalized(); t.n.visible = true
		t.n.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < .98 else Vector3.RIGHT).scaled_local(Vector3(1, 1, head - tail)), t.a + d * (head + tail) * .5)
	for f in _flashes:
		if not f.n.visible: continue
		f.t += dt; f.l.light_energy *= exp(-dt * 24.0)
		if f.t > f.len: f.n.visible = false
	for i in range(_spurts.size() - 1, -1, -1):
		var s: Dictionary = _spurts[i]; s.t -= dt; s.w -= dt
		if s.t <= 0.0 or not is_instance_valid(s.r): _spurts.remove_at(i); continue
		if s.w <= 0.0:
			s.w = .19; var p: Vector3 = s.r.world_joint(s.j); burst(&"drops", p, Vector3(randf_range(-.6,.6), .9, randf_range(-.6,.6)).normalized(), clampf(s.t * .7, .4, 1.2))
			if randf() < .55: var h := Ballistics.ray(p, p + Vector3(randf_range(-.7,.7), -2, randf_range(-.7,.7)), Defs.L_WORLD); if h: splat(h.position, h.normal, randf_range(.2, .55))
	for i in range(_pools_growing.size() - 1, -1, -1):
		var g: Dictionary = _pools_growing[i]; g.t += dt / 9.0; _set_splat(g.i, g.p, g.n, lerpf(.2, g.s, 1.0 - pow(1.0 - minf(g.t, 1.0), 2.0)), g.a)
		if g.t >= 1.0: _pools_growing.remove_at(i)
