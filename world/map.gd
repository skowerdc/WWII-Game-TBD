class_name GameMap extends Node3D
## The battlefield: terrain, roads, village, hedges, cover, trees, navigation, sky.
## Call build() once. height_at(x, z) gives the ground (or bridge deck) height.
## Colliders are on layer 1 and carry meta "surface": earth, stone, wood, metal, sand, leaf.
const DATA := "res://world/map_data.res"
const NAV := "res://world/map_nav.res"
const N := 501
const HALF := Defs.MAP_SIZE * 0.5
const WALL := 233.0
const CHUNK := 32.0
const ASSETS := "res://assets/props/%s.glb"
## props drawn one by one (big, many surfaces); all others go into chunked MultiMeshes
const SINGLE: Array[StringName] = [&"house_a", &"house_b", &"house_c", &"ruin_a", &"ruin_b", &"church", &"barn", &"mill", &"farmhouse", &"bridge", &"truck_wreck", &"well"]
const FOLIAGE: Array[StringName] = [&"tree_a", &"tree_b", &"tree_c", &"bush_a", &"bush_b", &"hedge_a"]
const SURFACE := {&"barn": &"wood", &"crates": &"wood", &"crate": &"wood", &"hay_bale": &"sand", &"sandbag_wall": &"sand", &"sandbag_arc": &"sand",
	&"fence": &"wood", &"fuel_stack": &"metal", &"fuel_drum": &"metal", &"barrel": &"wood", &"hedgehog": &"metal", &"truck_wreck": &"metal", &"pole": &"wood", &"hedge_a": &"earth",
	&"tree_a": &"wood", &"tree_b": &"wood", &"tree_c": &"wood"}
## x, y, z size of stand-in boxes, used when a prop file is missing
const BOX := {&"house_a": Vector3(10, 8, 7.6), &"house_b": Vector3(8.6, 7, 7), &"house_c": Vector3(13, 7, 7), &"ruin_a": Vector3(9.4, 3, 7.4), &"ruin_b": Vector3(8.2, 3, 6.6),
	&"church": Vector3(26, 11, 9.4), &"barn": Vector3(14, 7, 8.6), &"mill": Vector3(7, 13, 7), &"bridge": Vector3(6, 0.3, 16), &"tree_a": Vector3(0.6, 9, 0.6), &"tree_b": Vector3(0.6, 8, 0.6),
	&"tree_c": Vector3(0.4, 5, 0.4), &"hedge_a": Vector3(2.6, 2.4, 1.2), &"truck_wreck": Vector3(2.3, 2.2, 6), &"pole": Vector3(0.25, 7, 0.25), &"wall_seg": Vector3(3, 1.05, 0.5),
	&"wall_broken": Vector3(3, 0.8, 0.5), &"sandbag_wall": Vector3(3, 1.05, 0.7), &"sandbag_arc": Vector3(3.2, 1.05, 0.7)}
var data: MapData
var atmosphere: Atmosphere
var nav_region: NavigationRegion3D
var _ranged: Array = []        ## [node, base distance, kind]; distances follow the quality slider
var _grass: Array = []         ## [node, layer]
var _mats: Dictionary = {}
var _high := false             ## command view: tufts are hidden, the ground texture does the work
var _cache: Dictionary = {}

func build() -> void:
	if data: return
	data = load(DATA)
	_terrain()
	_edges()
	_water()
	for k: StringName in data.instances: _place(k, data.instances[k])
	_ground_cover()
	if ResourceLoader.exists(NAV):
		nav_region = NavigationRegion3D.new(); nav_region.name = "Navigation"
		nav_region.navigation_mesh = load(NAV); NavigationServer3D.region_set_use_async_iterations(nav_region.get_rid(), false); add_child(nav_region)
		if is_inside_tree(): NavigationServer3D.map_set_use_async_iterations(get_world_3d().navigation_map, false)
	atmosphere = Atmosphere.new(); atmosphere.name = "Atmosphere"; add_child(atmosphere)
	atmosphere.high_changed.connect(func(h: bool) -> void: _high = h; _show_grass())
	for id: StringName in [&"truck_wreck", &"ruin_a", &"ruin_b"]:    # every village ruin burns, elsewhere only some
		var a: PackedFloat32Array = data.instances.get(id, PackedFloat32Array())
		for i in range(0, a.size(), 5):
			var at := Vector3(a[i], a[i + 1] + 0.8, a[i + 2]); var near: bool = Vector2(at.x, at.z).distance_to(Vector2(Defs.POINTS[2].pos.x, Defs.POINTS[2].pos.z)) < 75.0
			if near or id == &"truck_wreck" or i % 15 == 0: atmosphere.add_smoke(at, 1.25 if near else 1.0)
	Settings.changed.connect(_on_setting); _apply_quality()

## For tools/bake_map.gd: data and prop colliders without visuals.
func build_collision_only() -> void:
	data = load(DATA)
	for k: StringName in data.instances: _place(k, data.instances[k])

func height_at(x: float, z: float) -> float:
	if data == null: data = load(DATA)
	var b := data.bridge
	var rx: float = x - b.x; var rz: float = z - b.z
	if absf(rx * b.dx + rz * b.dz) < b.half_len and absf(rz * b.dx - rx * b.dz) < b.half_w: return b.deck
	return ground_at(x, z)

## Terrain only, ignores the bridge.
func ground_at(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, N - 1.001); var fz := clampf(z + HALF, 0.0, N - 1.001)
	var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz
	var i := iz * N + ix; var h := data.heights
	return lerpf(lerpf(h[i], h[i + 1], fx), lerpf(h[i + N], h[i + N + 1], fx), fz)

func normal_at(x: float, z: float) -> Vector3:
	return Vector3(height_at(x - 0.5, z) - height_at(x + 0.5, z), 1.0, height_at(x, z - 0.5) - height_at(x, z + 0.5)).normalized()

func _body(surface: StringName) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = Defs.L_WORLD; b.collision_mask = 0
	b.set_meta(&"surface", surface); b.name = "Col_%s_%d" % [surface, get_child_count()]; add_child(b); return b

func _add_shape(b: StaticBody3D, s: Shape3D, t: Transform3D) -> void:
	var o := b.create_shape_owner(b); b.shape_owner_add_shape(o, s); b.shape_owner_set_transform(o, t)

func material(file: String) -> Material:
	if not _mats.has(file): _mats[file] = load("res://world/%s.tres" % file) if ResourceLoader.exists("res://world/%s.tres" % file) else null
	return _mats[file]

func _terrain() -> void:
	var b := _body(&"earth"); var hs := HeightMapShape3D.new()
	hs.map_width = N; hs.map_depth = N; hs.map_data = data.heights
	_add_shape(b, hs, Transform3D.IDENTITY)
	var m: Material = material("terrain_mat")
	for me in data.terrain:
		var mi := MeshInstance3D.new(); mi.mesh = me; mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _edges() -> void:
	var b := _body(&"earth")
	for i in 4:
		var s := BoxShape3D.new(); s.size = Vector3(Defs.MAP_SIZE + 20.0, 60, 4)
		var t := Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3.ZERO); _add_shape(b, s, t * Transform3D(Basis(), Vector3(0, 20, WALL + 2.0)))
	b.set_meta(&"invisible", true)

func _water() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var p := data.stream; var l := 0.0
	for i in p.size():
		var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized(); var s := Vector2(-d.y, d.x) * 7.0
		if i > 0: l += p[i].distance_to(p[i - 1])
		for k in 2:
			var q := p[i] + s * (k * 2 - 1); st.set_uv(Vector2(k, l * 0.1)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(q.x, data.water, q.y))
		if i > 0:
			for k: int in [0, 2, 1, 1, 2, 3]: st.add_index(i * 2 - 2 + k)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = material("water_mat")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = "Water"; add_child(mi)

## {meshes: [[Mesh, Transform3D, lod]], shapes: [[Shape3D, Transform3D]]} of a prop file
func prop(id: StringName) -> Dictionary:
	if _cache.has(id): return _cache[id]
	var r := {"meshes": [], "shapes": []}
	if ResourceLoader.exists(ASSETS % id):
		var root: Node = (load(ASSETS % id) as PackedScene).instantiate(); _collect(root, Transform3D.IDENTITY, r); root.free()
	else:
		var s: Vector3 = BOX.get(id, Vector3(1.4, 1.0, 1.0)); var m := BoxMesh.new(); m.size = s; var b := BoxShape3D.new(); b.size = s
		var t := Transform3D(Basis(), Vector3(0, s.y * 0.5 if id != &"bridge" else -0.15, 0)); r.meshes.append([m, t, 0]); r.shapes.append([b, t])
	_cache[id] = r; return r

func _collect(n: Node, t: Transform3D, r: Dictionary) -> void:
	if n is Node3D: t = t * n.transform
	if n is MeshInstance3D: r.meshes.append([n.mesh, t, 1 if "LOD1" in n.name else 0])
	elif n is CollisionShape3D: r.shapes.append([n.shape, t])
	for c in n.get_children(): _collect(c, t, r)

func _place(id: StringName, a: PackedFloat32Array) -> void:
	var p := prop(id); var body: StaticBody3D = null; var chunks := {}
	if not p.shapes.is_empty(): body = _body(SURFACE.get(id, &"stone"))
	var soft := id in FOLIAGE; var size := CHUNK if soft else CHUNK * 2.0
	for i in range(0, a.size(), 5):
		var rot := Basis(Vector3.UP, a[i + 3]); var at := Vector3(a[i], a[i + 1], a[i + 2])
		var t := Transform3D(rot.scaled(Vector3.ONE * a[i + 4]), at)
		if body and maxf(absf(a[i]), absf(a[i + 2])) < WALL + 5.0:
			for s: Array in p.shapes: _add_shape(body, s[0], Transform3D(rot, at) * s[1])
		if id in SINGLE:
			for m: Array in p.meshes:
				var mi := MeshInstance3D.new(); mi.mesh = m[0]; mi.transform = t * m[1]; mi.name = "%s_%d" % [id, i / 5]; add_child(mi)
				_ranged.append([mi, 260.0, &"big"])
		else:
			var c := Vector2i(floori(a[i] / size), floori(a[i + 2] / size))
			if not chunks.has(c): chunks[c] = []
			chunks[c].append(t)
	for c: Vector2i in chunks:
		var o := Vector3((c.x + 0.5) * size, 0, (c.y + 0.5) * size)
		for m: Array in p.meshes:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m[0]; mm.instance_count = chunks[c].size()
			for i in mm.instance_count:
				var t: Transform3D = chunks[c][i]; t.origin -= o; mm.set_instance_transform(i, t * m[1])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = o; add_child(mi)
			_ranged.append([mi, 70.0, (&"tree1" if m[2] == 1 else &"tree0") if soft else &"small"])

## One shared MultiMesh tile of tufts for grass and one for wheat; the shader reads height and density maps.
func _ground_cover() -> void:
	var gm: ShaderMaterial = material("grass_mat"); var wm: ShaderMaterial = material("wheat_mat")
	if gm == null or not ResourceLoader.exists("res://assets/textures/splat1.png"): return
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_RF, data.heights.to_byte_array()); hi.convert(Image.FORMAT_RH)
	var ht := ImageTexture.create_from_image(hi); gm.set_shader_parameter(&"heights", ht); wm.set_shader_parameter(&"heights", ht)
	var im: Image = (load("res://assets/textures/splat1.png") as Texture2D).get_image()
	if im == null: return    # headless
	if im.is_compressed(): im.decompress()
	const T := 16.0; var tuft := _tuft(); var layers := [[gm, 2, _tile(tuft, 2300, 5)], [wm, 1, _tile(tuft, 1400, 6)]]
	for iz in 32: for ix in 32:
		var o := Vector3((ix - 16) * T, 0, (iz - 16) * T); var use := [false, false]
		for k in 64:
			var px := Vector2i(((Vector2(o.x, o.z) + Vector2(k % 8, k / 8) * 2.0 + Vector2(HALF, HALF)) * im.get_width() / Defs.MAP_SIZE).clamp(Vector2.ZERO, Vector2.ONE * (im.get_width() - 1)))
			var c := im.get_pixelv(px); use[0] = use[0] or c.b > 0.15; use[1] = use[1] or c.g > 0.3
		for l in 2:
			if not use[l] or maxf(absf(o.x + 8.0), absf(o.z + 8.0)) > HALF: continue
			var mi := MultiMeshInstance3D.new(); mi.multimesh = layers[l][2]; mi.material_override = layers[l][0]; mi.position = o
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var y := ground_at(o.x + 8.0, o.z + 8.0)
			mi.custom_aabb = AABB(Vector3(0, y - 4.0, 0), Vector3(T, 9.0, T)); add_child(mi); _grass.append([mi, l])

func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var d := Vector3(cos(i * PI / 3.0), 0, sin(i * PI / 3.0)) * 0.5; var off := Vector3(-d.z, 0, d.x) * 0.3
		for k: int in [0, 1, 2, 0, 2, 3]:
			var u := Vector2(0 if k in [0, 3] else 1, 1 if k < 2 else 0); st.set_uv(u); st.set_normal(Vector3.UP); st.add_vertex(d * (u.x * 2.0 - 1.0) + off + Vector3.UP * (1.0 - u.y))
	return st.commit()

func _tile(mesh: Mesh, count: int, sd: int) -> MultiMesh:
	var r := RandomNumberGenerator.new(); r.seed = sd; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = count
	for i in count: mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(r.randf() * 16.0, 0, r.randf() * 16.0)))
	return mm

func _on_setting(k: StringName) -> void:
	if k == &"quality": _apply_quality()

func _show_grass() -> void:
	var on: bool = not _high and GRASS_N[clampi(Settings.g(&"quality"), 0, 4)] > 0
	for g: Array in _grass: g[0].visible = on

const GRASS_N := [0, 380, 850, 1500, 2300]          ## tufts per 16 m tile
const GRASS_R := [0.0, 30.0, 42.0, 62.0, 80.0]
const WHEAT_N := [0, 260, 520, 900, 1300]
const TREE_NEAR := [16.0, 28.0, 45.0, 65.0, 80.0]  ## detailed trees up to here, simple ones beyond
const TREE_FAR := [190.0, 240.0, 320.0, 400.0, 460.0]
const SMALL_R := [62.0, 100.0, 140.0, 160.0, 175.0]
func _apply_quality() -> void:
	var q: int = clampi(Settings.g(&"quality"), 0, 4)
	for g: Array in _grass:
		var mi: MultiMeshInstance3D = g[0]; mi.multimesh.visible_instance_count = maxi((GRASS_N if g[1] == 0 else WHEAT_N)[q], 1)
		mi.visibility_range_end = GRASS_R[q] + 12.0
	_show_grass()
	for m: String in ["grass_mat", "wheat_mat"]: if material(m): material(m).set_shader_parameter(&"reach", GRASS_R[q])
	if material("terrain_mat"): material("terrain_mat").set_shader_parameter(&"detail", mini(q, 2))
	for r: Array in _ranged:
		var mi: GeometryInstance3D = r[0]
		match r[2]:
			&"tree0": mi.visibility_range_end = TREE_NEAR[q]
			&"tree1": mi.visibility_range_begin = TREE_NEAR[q]; mi.visibility_range_end = TREE_FAR[q]
			&"small": mi.visibility_range_end = SMALL_R[q]
			&"big": mi.visibility_range_end = 220.0 if q == 0 else 0.0
