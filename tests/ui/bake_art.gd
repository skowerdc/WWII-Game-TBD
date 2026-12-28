extends Node
## Renders the real soldiers, weapons and base buildings to small pictures for the UI. Run after models change:
## xvfb-run -a godot --path . --rendering-method gl_compatibility --fixed-fps 60 res://tests/ui/bake_art.tscn -- all
const OUT := "res://ui/art/"
var vp: SubViewport
var cam: Camera3D
var stage: Node3D
func light(rot: Vector3, c: Color, e: float) -> void:
	var l := DirectionalLight3D.new(); l.rotation_degrees = rot; l.light_color = c; l.light_energy = e; vp.add_child(l)
func _ready() -> void:
	vp = SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_8X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	cam = Camera3D.new(); vp.add_child(cam); stage = Node3D.new(); vp.add_child(stage)
	var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("a9b0ac"); env.ambient_light_energy = 0.6; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	cam.environment = env
	light(Vector3(-34, 122, 0), Color("fff0d8"), 1.7); light(Vector3(-25, -60, 0), Color("9fb6c8"), 0.8)
	for side in 2:
		for r: StringName in Defs.ROLES: await soldier(side, r)
	for w: String in DirAccess.get_files_at("res://assets/weapons"): if w.ends_with(".glb"): await weapon(w.get_basename())
	for side in 2:
		for id: StringName in BaseWorks.SITES: await building(side, id)
	print("done"); get_tree().quit()
func snap(path: String, px: Vector2i, bcs := Vector3(0.95, 1.08, 0.5), ss := 2) -> void:
	vp.size = px * ss
	for i in 3: await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS); im.adjust_bcs(bcs.x, bcs.y, bcs.z); im.save_png(ProjectSettings.globalize_path(OUT + path))
	for c in stage.get_children(): c.free()
func soldier(side: int, role: StringName) -> void:
	var m: Node3D = load("res://assets/soldiers/%s_%s.glb" % [["us", "de"][side], role]).instantiate(); stage.add_child(m)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 13; cam.position = Vector3(-0.8, 1.66, -1.85); cam.look_at(Vector3(0.0, 1.615, 0))
	await snap("portraits/%s_%s.png" % [["us", "de"][side], role], Vector2i(208, 208), Vector3(1.12, 1.1, 0.42))
func bounds(n: Node3D) -> AABB:
	var b := AABB(); var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var a := m.global_transform * m.get_aabb(); b = a if first else b.merge(a); first = false
	return b
func weapon(id: String) -> void:
	var m: Node3D = load("res://assets/weapons/%s.glb" % id).instantiate(); stage.add_child(m); var b := bounds(m)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; var c := b.get_center()
	var px := Vector2i(480, 128); cam.size = maxf(b.size.y * 1.08, b.size.z * 1.03 * px.y / px.x); cam.position = c + Vector3(3, 0, 0); cam.look_at(c)
	await snap("weapons/%s.png" % id, px)
func building(side: int, id: StringName) -> void:
	for part in BaseWorks.SITES[id].parts:
		var nm: String = part[0]; if nm in ["tent", "truck"]: nm += ["_us", "_de"][side]
		var m: Node3D = load("res://assets/props/%s.glb" % nm).instantiate(); m.position = part[1]; m.rotation.y = part[2]; m.scale = Vector3.ONE * float(part[3]); stage.add_child(m)
	var b := bounds(stage); if id == &"optics": b.size.y = minf(b.size.y, 5.5); b.position.x = -3.5; b.size.x = 6.0; b.size.z = 6.0; b.position.z = -3.5
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 20; var c := b.get_center(); var r := b.size.length() * 0.5
	var d := Vector3(-0.55, 0.5, -0.85 if id != &"trucks" else 0.85).normalized(); cam.position = c + d * r / sin(deg_to_rad(cam.fov * 0.5)) * 0.72; cam.look_at(c)
	await snap("buildings/%s_%s.png" % [["us", "de"][side], id], Vector2i(264, 176), Vector3(1.0, 1.0, 0.45) if id == &"optics" else Vector3(0.95, 1.05, 0.5))
