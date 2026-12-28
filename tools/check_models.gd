extends SceneTree
## Checks every model against docs/MODELS.md. Run: godot --headless --script res://tools/check_models.gd
const Defs_ := preload("res://core/defs.gd")
const JOINTS := {"Hips": [0, .95, 0], "Spine": [0, 1.08, 0], "Chest": [0, 1.25, 0], "Neck": [0, 1.5, 0], "Head": [0, 1.58, 0],
	"UpperArm": [.19, 1.44, 0], "LowerArm": [.34, 1.21, 0], "Hand": [.49, .99, 0], "UpperLeg": [.1, .92, 0], "LowerLeg": [.11, .5, -.01], "Foot": [.11, .09, .02]}
const PARENT := {"Spine": "Hips", "Chest": "Spine", "Neck": "Chest", "Head": "Neck", "UpperArm": "Chest", "LowerArm": "UpperArm", "Hand": "LowerArm", "UpperLeg": "Hips", "LowerLeg": "UpperLeg", "Foot": "LowerLeg"}
const BOX_MAG := [&"g43", &"bar", &"mg42", &"m1_carbine", &"m3_grease", &"mp40"]
## overall length in metres of the real weapon as modelled
const LENGTH := {&"m1_garand": 1.107, &"g43": 1.13, &"bar": 1.214, &"mg42": 1.22, &"m1_carbine": .904, &"kar98k": 1.11, &"m3_grease": .745, &"mp40": .79, &"m1903a4": 1.097, &"kar98k_zf": 1.11, &"m1911a1": .222, &"p38": .232}
const PISTOLS := [&"m1911a1", &"p38"]
var fails := 0
var checks := 0

func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c: fails += 1; printerr("FAIL ", msg)

## True if Godot's import cache was made from the file on disk (a half-finished import scrambles the textures)
func fresh(path: String) -> bool:
	var c := ConfigFile.new()
	if c.load(path + ".import") != OK: return false
	var d: PackedStringArray = c.get_value("deps", "dest_files", PackedStringArray())
	if d.is_empty(): return false
	var stem := "res://.godot/imported/%s-%s.md5" % [path.get_file(), path.md5_text()]
	return FileAccess.get_file_as_string(stem).contains(FileAccess.get_md5(path))

func open(path: String) -> Node3D:
	ok(ResourceLoader.exists(path), path + " exists")
	if not ResourceLoader.exists(path): return null
	ok(fresh(path), path + " import is stale, run godot --headless --import")
	var n: Node3D = (load(path) as PackedScene).instantiate(); root.add_child(n); return n

func meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for m in n.find_children("*", "MeshInstance3D", true, false): out.append(m)
	return out

func tris(n: Node) -> int:
	var t := 0
	for m in meshes(n):
		for s in m.mesh.get_surface_count(): t += (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return t

func bounds(n: Node3D) -> AABB:
	var b := AABB(); var first := true
	for m in meshes(n):
		for s in m.mesh.get_surface_count():
			for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := v if m.skin else m.global_transform * v
				if first: b = AABB(p, Vector3.ZERO); first = false
				else: b = b.expand(p)
	return b

func textured(n: Node, path: String) -> void:
	for m in meshes(n):
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			ok(mat != null and mat.albedo_texture != null and mat.normal_texture != null, path + " textures")
			if mat and mat.albedo_texture: ok(fresh(mat.albedo_texture.resource_path), path + " texture import is stale"); ok(mat.albedo_texture.get_width() <= 1024, path + " texture size")

## The skirt of the jacket follows the thighs partly, so it does not cut through them when running or kneeling
func _hem(a: Array, i: int) -> bool:
	var y := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i].y; return y > .8 and y < .97

func soldier(path: String) -> void:
	var n := open(path)
	if not n: return
	var sk := n.find_children("*", "Skeleton3D", true, false)
	ok(sk.size() == 1, path + " one skeleton"); ok(meshes(n).size() == 1, path + " one mesh")
	ok(n.find_children("*", "AnimationPlayer", true, false).is_empty(), path + " no animations")
	var s: Skeleton3D = sk[0]; ok(s.get_bone_count() == 17, path + " bone count")
	for j: String in JOINTS:
		var limb: bool = j in ["UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"]
		for side: String in (["L", "R"] if limb else [""]):
			var want := Vector3(JOINTS[j][0], JOINTS[j][1], JOINTS[j][2]); if side == "L": want.x *= -1
			var b := s.find_bone(j + "." + side if limb else j); if b < 0: b = s.find_bone(j + "_" + side)
			ok(b >= 0, path + " bone " + j + side)
			if b < 0: continue
			ok((s.global_transform * s.get_bone_global_rest(b).origin).distance_to(want) < .02, path + " joint " + j + side)
			if PARENT.has(j): ok(s.get_bone_name(s.get_bone_parent(b)).begins_with(PARENT[j]), path + " parent of " + j + side)
	var bb := bounds(n); ok(absf(bb.position.y) < .02, path + " feet at origin"); ok(absf(bb.end.y - 1.8) < .02, "%s height %.3f" % [path, bb.end.y])
	ok(tris(n) < 3000, "%s triangles %d" % [path, tris(n)])
	# the toes point along -Z, limb vertices only follow their own chain
	var m := meshes(n)[0]; var skin := m.skin; var toe := 0.0; var bad := 0
	for sf in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(sf); var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var k := bo.size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for i in bo.size() / k:
			var set_ := {}
			for q in k:
				if w[i * k + q] > .001:
					var nm := String(skin.get_bind_name(bo[i * k + q])); if nm == "": nm = s.get_bone_name(skin.get_bind_bone(bo[i * k + q]))
					var kind := "body"
					if nm.contains("Arm") or nm.contains("Hand"): kind = "arm" + nm.right(1)
					elif nm.contains("Leg") or nm.contains("Foot"): kind = "leg" + nm.right(1)
					set_[kind] = true
					if nm.contains("Foot"): toe = minf(toe, (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i].z)
			if set_.size() > (2 if set_.has("body") else 1) or (set_.has("body") and set_.size() > 1 and not _hem(a, i)): bad += 1
	ok(toe < -.14, path + " faces -Z"); ok(bad == 0, "%s limb weights leak on %d vertices" % [path, bad])
	textured(n, path); print("%s  %d tris  %.3f m" % [path.get_file(), tris(n), bb.end.y]); n.free()

func weapon(id: StringName) -> void:
	var path := "res://assets/weapons/%s.glb" % id; var n := open(path)
	if not n: return
	for e: String in ["Muzzle", "LeftHand", "Sight", "Mag"]: ok(n.find_child(e, true, false) is Node3D, path + " empty " + e)
	var bb := bounds(n); ok(tris(n) < (900 if id in PISTOLS else 1200), "%s triangles %d" % [path, tris(n)]); ok(absf(bb.size.z - LENGTH[id]) < .03, "%s length %.3f" % [path, bb.size.z])
	ok((n.find_child("MagMesh", true, false) != null) == (id in BOX_MAG or id in PISTOLS), path + " MagMesh")
	ok(n.find_child("BoltMesh", true, false) != null, path + " BoltMesh")
	var mz: Vector3 = (n.find_child("Muzzle", true, false) as Node3D).global_position; var si: Vector3 = (n.find_child("Sight", true, false) as Node3D).global_position
	ok(absf(mz.z - bb.position.z) < .02 and absf(mz.x) < .001, path + " muzzle at the front, barrel along -Z")
	ok(si.y > mz.y + .015 and si.z > -.05, path + " sight above and behind"); ok((n.find_child("LeftHand", true, false) as Node3D).global_position.z < (0.0 if id in PISTOLS else -.1), path + " left hand forward")
	textured(n, path); print("%s  %d tris  %.3f m" % [id, tris(n), bb.size.z]); n.free()

func _initialize() -> void:
	await process_frame  # the tree must run before transforms are valid
	for side: String in ["us", "de"]:
		for r: StringName in Defs_.ROLES: soldier("res://assets/soldiers/%s_%s.glb" % [side, r])
		for g: String in ["arm", "forearm", "leg", "shin", "head", "helmet"]:
			var p := "res://assets/gibs/%s_%s.glb" % [side, g]; var n := open(p)
			if n: ok(tris(n) < 600 and bounds(n).size.length() < 1.2, p + " size"); textured(n, p); n.free()
	for id: StringName in LENGTH: weapon(id)
	for id: StringName in Defs_.WEAPONS: ok(LENGTH.has(id), "%s has a model check" % id)
	for x: String in ["weapons/frag_us", "weapons/frag_de", "weapons/rifle_grenade", "weapons/smoke", "gibs/chunk1", "gibs/chunk2", "gibs/chunk3"]:
		var p := "res://assets/%s.glb" % x; var n := open(p)
		if n: ok(bounds(n).size.length() < .45 and tris(n) < 400, p + " size"); textured(n, p); n.free()
	print("check_models: %d checks, %d failed" % [checks, fails]); quit(1 if fails else 0)
